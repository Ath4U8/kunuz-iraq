import 'dart:async';
import 'dart:convert';
import 'dart:math' as m;
import 'package:audioplayers/audioplayers.dart' as ap;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'cloud.dart';

const gold = Color(0xFFF6B93B);
const goldDeep = Color(0xFFC98A12);
const goldLight = Color(0xFFFFE08A);
const navy = Color(0xFF12254A);
const babyl = Color(0xFF1C3F7A);
const lapis = Color(0xFF1F4E9E);
final rnd = m.Random();

Color al(Color c, double o) => c.withAlpha((o * 255).round().clamp(0, 255));

const pColors = [Color(0xFFE53935), Color(0xFF2EBD59), Color(0xFF1E88E5), Color(0xFF8E44AD), Color(0xFFFFC107), Color(0xFFFF7A18)];
const pEmoji = ['🍎', '🌿', '🍵', '🍇', '🍪', '🍯'];
const pSides = [0, 4, 6, 8, 5, 0];
const provColors = [
  Color(0xFF8A5A3C), Color(0xFF7E8F3E), Color(0xFF2F8F57), Color(0xFF1F8A8A), Color(0xFF7B4FA3),
  Color(0xFFB5543A), Color(0xFF2D6CB3), Color(0xFFB04A72), Color(0xFFB89043), Color(0xFF4C9A3A),
  Color(0xFF4A55A8), Color(0xFFC8742A), Color(0xFF2A9D8F), Color(0xFF8E3B6E), Color(0xFF3E7C9B),
  Color(0xFF3B7A4A), Color(0xFF9C3B3B), Color(0xFF2878A8), Color(0xFF8C8A3A),
];
const cheers = ['عاش!', 'كلّش حلو!', 'يا بعد گلبي!', 'شهالحلاوة!', 'يا سلام!', 'ابداع!'];
const kSprites = ['idle', 'wave', 'wl1', 'wl2', 'wr1', 'wr2', 'clap1', 'clap2', 'jump', 'cheer', 'sad', 'tea', 'thumb', 'point', 'face'];
const double kAr = 432 / 688;

class Lv {
  final int types, moves;
  final Map<int, int> goals;
  final bool boss;
  Lv(this.types, this.moves, this.goals, this.boss);
}

class Prov {
  final String name;
  final List<Lv> levels;
  Prov(this.name, this.levels);
}

class Store {
  static late SharedPreferences sp;
  static List<Prov> provs = [];
  static List<int> stars = List.filled(285, 0);
  static int lives = 5;
  static int lifeTs = 0;
  static bool sfxOn = true;
  static bool musicOn = true;
  static const regenMs = 1800000;

  static Future<void> init() async {
    sp = await SharedPreferences.getInstance();
    final raw = json.decode(await rootBundle.loadString('assets/levels.json')) as List;
    provs = raw.map((p) {
      final lvs = (p['levels'] as List).map((l) {
        final goals = <int, int>{};
        (l['goals'] as Map).forEach((k, v) => goals[int.parse(k as String)] = v as int);
        return Lv(l['types'] as int, l['moves'] as int, goals, l['boss'] as bool);
      }).toList();
      return Prov(p['name'] as String, lvs);
    }).toList();
    final s = sp.getStringList('stars');
    if (s != null) {
      for (int i = 0; i < s.length && i < 285; i++) {
        stars[i] = int.tryParse(s[i]) ?? 0;
      }
    }
    lives = sp.getInt('lives') ?? 5;
    lifeTs = sp.getInt('lifeTs') ?? 0;
    sfxOn = sp.getBool('sfx') ?? true;
    musicOn = sp.getBool('music') ?? true;
    tick();
  }

  static void tick() {
    if (lives >= 5) {
      lives = 5;
      lifeTs = 0;
    } else {
      final now = DateTime.now().millisecondsSinceEpoch;
      if (lifeTs == 0) lifeTs = now;
      while (lives < 5 && now - lifeTs >= regenMs) {
        lives++;
        lifeTs += regenMs;
      }
      if (lives >= 5) lifeTs = 0;
    }
    save();
  }

  static void loseLife() {
    if (lives <= 0) return;
    if (lives == 5) lifeTs = DateTime.now().millisecondsSinceEpoch;
    lives--;
    save();
  }

  static void addLife() {
    if (lives < 5) lives++;
    if (lives >= 5) lifeTs = 0;
    save();
  }

  static void save() {
    sp.setStringList('stars', stars.map((e) => '$e').toList());
    sp.setInt('lives', lives);
    sp.setInt('lifeTs', lifeTs);
  }

  static int get done => stars.where((s) => s > 0).length;
  static int get total => stars.fold(0, (a, b) => a + b);
  static bool unlocked(int g) => g == 0 || stars[g - 1] > 0;
  // first level not yet finished (global index), 285 when everything is done
  static int get current {
    for (int i = 0; i < 285; i++) {
      if (stars[i] == 0) return i;
    }
    return 285;
  }
}

// ---------------------------------------------------------------- sound
class Sfx {
  static final List<ap.AudioPlayer> _pool = [];
  static ap.AudioPlayer? _music;
  static ap.AudioPlayer? _stepP;
  static int _i = 0;
  static bool ready = false;
  static bool _musicStarted = false;

  static Future<void> init() async {
    try {
      try {
        await ap.AudioPlayer.global.setAudioContext(ap.AudioContextConfig(focus: ap.AudioContextConfigFocus.mixWithOthers).build());
      } catch (_) {}
      for (int i = 0; i < 6; i++) {
        _pool.add(ap.AudioPlayer());
      }
      _stepP = ap.AudioPlayer();
      _music = ap.AudioPlayer();
      await _music!.setReleaseMode(ap.ReleaseMode.loop);
      ready = true;
    } catch (_) {
      ready = false;
    }
  }

  static void play(String name, {double vol = .9}) {
    if (!Store.sfxOn || !ready || _pool.isEmpty) return;
    try {
      final p = _pool[_i % _pool.length];
      _i++;
      p.play(ap.AssetSource('$name.wav'), volume: vol).catchError((_) {});
    } catch (_) {}
  }

  static void step() {
    if (!Store.sfxOn || !ready || _stepP == null) return;
    try {
      _stepP!.play(ap.AssetSource('step.wav'), volume: .3).catchError((_) {});
    } catch (_) {}
  }

  static Future<void> startMusic() async {
    if (!ready || !Store.musicOn || _music == null) return;
    try {
      _musicStarted = true;
      await _music!.play(ap.AssetSource('music.wav'), volume: .28);
    } catch (_) {}
  }

  static Future<void> pauseMusic() async {
    try {
      await _music?.pause();
    } catch (_) {}
  }

  static Future<void> resumeMusic() async {
    if (!ready || !Store.musicOn) return;
    try {
      if (_musicStarted) {
        await _music?.resume();
      } else {
        await startMusic();
      }
    } catch (_) {}
  }

  static Future<void> stopMusic() async {
    try {
      await _music?.stop();
      _musicStarted = false;
    } catch (_) {}
  }

  static void toggleMusic() {
    Store.musicOn = !Store.musicOn;
    Store.sp.setBool('music', Store.musicOn);
    if (Store.musicOn) {
      startMusic();
    } else {
      stopMusic();
    }
  }

  static void toggleSfx() {
    Store.sfxOn = !Store.sfxOn;
    Store.sp.setBool('sfx', Store.sfxOn);
    if (Store.sfxOn) play('click');
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await Store.init();
  unawaited(Cloud.init());
  unawaited(Sfx.init().then((_) => Sfx.startMusic()));
  runApp(const KunuzApp());
}

class KunuzApp extends StatefulWidget {
  const KunuzApp({super.key});
  @override
  State<KunuzApp> createState() => _KunuzAppState();
}

class _KunuzAppState extends State<KunuzApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      Sfx.resumeMusic();
    } else if (state == AppLifecycleState.paused) {
      Sfx.pauseMusic();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'كنوز العراق',
      theme: ThemeData(brightness: Brightness.dark, scaffoldBackgroundColor: navy, useMaterial3: true),
      builder: (c, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
      home: const HomeScreen(),
    );
  }
}

void precacheKnosh(BuildContext context) {
  for (final n in kSprites) {
    precacheImage(AssetImage('assets/knosh_$n.png'), context);
  }
}

// ---------------------------------------------------------------- shapes
Color _lit(Color c, double l) => HSLColor.fromColor(c).withLightness(l.clamp(0.0, 1.0)).toColor();

Path shapePath(Size s, int n) {
  final r = Rect.fromLTWH(0, 0, s.width, s.height);
  if (n == 0) return Path()..addOval(r);
  if (n == 4) return Path()..addRRect(RRect.fromRectAndRadius(r, Radius.circular(s.width * .28)));
  final p = Path();
  final cx = s.width / 2, cy = s.height / 2, rad = s.width / 2;
  for (int i = 0; i < n; i++) {
    final a = -m.pi / 2 + 2 * m.pi * i / n;
    final x = cx + rad * m.cos(a), y = cy + rad * m.sin(a);
    if (i == 0) {
      p.moveTo(x, y);
    } else {
      p.lineTo(x, y);
    }
  }
  return p..close();
}

class ShapePainter extends CustomPainter {
  final int type;
  ShapePainter(this.type);
  @override
  void paint(Canvas canvas, Size size) {
    final path = shapePath(size, pSides[type]);
    final base = pColors[type];
    canvas.drawPath(path.shift(const Offset(0, 2.5)), Paint()..color = Colors.black45..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
    final rect = Offset.zero & size;
    canvas.drawPath(
        path,
        Paint()
          ..shader = RadialGradient(center: const Alignment(-.35, -.45), radius: 1.0, colors: [_lit(base, .75), base, _lit(base, .28)]).createShader(rect));
    canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeJoin = StrokeJoin.round
          ..color = al(Colors.white, .55));
    canvas.drawOval(Rect.fromLTWH(size.width * .2, size.height * .1, size.width * .38, size.height * .2), Paint()..color = al(Colors.white, .35));
  }

  @override
  bool shouldRepaint(ShapePainter o) => o.type != type;
}

class PieceView extends StatelessWidget {
  final int type, sp;
  final double size;
  const PieceView(this.type, this.size, {this.sp = 0, super.key});
  @override
  Widget build(BuildContext context) {
    Widget core = SizedBox(
      width: size,
      height: size,
      child: Stack(alignment: Alignment.center, children: [
        CustomPaint(size: Size(size, size), painter: ShapePainter(type)),
        Text(pEmoji[type], style: TextStyle(fontSize: size * .46)),
        if (sp > 0)
          Icon(sp == 1 ? Icons.swap_horiz : sp == 2 ? Icons.swap_vert : Icons.auto_awesome,
              size: size * .62, color: Colors.white, shadows: const [Shadow(color: Colors.black87, blurRadius: 6), Shadow(color: gold, blurRadius: 12)]),
      ]),
    );
    if (sp > 0) {
      core = DecoratedBox(
          decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: al(gold, .9), blurRadius: 14, spreadRadius: 2)]), child: core);
    }
    return core;
  }
}

// ---------------------------------------------------------------- decoration
void drawStars(Canvas canvas, Size s, double alpha) {
  final sp = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.2
    ..color = al(Colors.white, alpha);
  const step = 62.0;
  for (double y = 0; y < s.height + step; y += step) {
    for (double x = ((y ~/ step) % 2) * step / 2; x < s.width + step; x += step) {
      final p = Path();
      for (int i = 0; i < 16; i++) {
        final a = i * m.pi / 8;
        final r = i.isEven ? step * .42 : step * .22;
        final px = x + r * m.cos(a), py = y + r * m.sin(a);
        if (i == 0) {
          p.moveTo(px, py);
        } else {
          p.lineTo(px, py);
        }
      }
      canvas.drawPath(p..close(), sp);
    }
  }
}

class StarsPainter extends CustomPainter {
  final double alpha;
  StarsPainter(this.alpha);
  @override
  void paint(Canvas canvas, Size s) => drawStars(canvas, s, alpha);
  @override
  bool shouldRepaint(StarsPainter o) => o.alpha != alpha;
}

class DecoPainter extends CustomPainter {
  final double t;
  final Color c;
  DecoPainter(this.t, this.c);
  @override
  void paint(Canvas canvas, Size s) {
    drawStars(canvas, s, .07);
    // golden arches on top
    final ap = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = al(gold, .28);
    final aw = s.width / 5;
    for (int i = 0; i < 5; i++) {
      canvas.drawArc(Rect.fromLTWH(i * aw + 6, -aw * .55 + 16, aw - 12, aw * 1.1), 0, m.pi, false, ap);
    }
    // soft light from the top
    final lr = Rect.fromLTWH(0, 0, s.width, s.height * .45);
    canvas.drawRect(lr, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [al(goldLight, .13), al(goldLight, 0)]).createShader(lr));
    _palm(canvas, Offset(14, s.height), 190, 1, t);
    _palm(canvas, Offset(s.width - 14, s.height), 150, -1, t + .3);
    final dp = Paint();
    for (int i = 0; i < 26; i++) {
      final seed = (i * 0.6180339) % 1;
      final y = (1 - ((t * (.5 + seed * .7) + seed * 3) % 1)) * s.height;
      final x = (seed * s.width + 18 * m.sin(t * 6.28 + i)) % s.width;
      dp.color = al(gold, .25 + .45 * ((i % 4) / 4));
      canvas.drawCircle(Offset(x, y), 1.5 + (i % 3), dp);
    }
  }

  void _palm(Canvas canvas, Offset base, double h, int dir, double t) {
    final dark = Paint()
      ..color = al(Colors.black, .32)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;
    final top = Offset(base.dx + dir * 22, base.dy - h);
    final trunk = Path()
      ..moveTo(base.dx, base.dy)
      ..quadraticBezierTo(base.dx + dir * 4, base.dy - h * .55, top.dx, top.dy);
    canvas.drawPath(trunk, dark);
    final sway = .08 * m.sin(t * 6.28);
    final fp = Paint()
      ..color = al(Colors.black, .32)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < 7; i++) {
      final a = -m.pi + i * m.pi / 6 + sway;
      final e = top + Offset(m.cos(a) * h * .38, m.sin(a) * h * .28 + h * .14);
      final ctrl = top + Offset(m.cos(a) * h * .2, m.sin(a) * h * .38 - 6);
      canvas.drawPath(Path()..moveTo(top.dx, top.dy)..quadraticBezierTo(ctrl.dx, ctrl.dy, e.dx, e.dy), fp);
    }
  }

  @override
  bool shouldRepaint(DecoPainter o) => true;
}

// Ishtar-gate style band: lapis glaze with golden rosettes
class IshtarBand extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final r = Offset.zero & s;
    canvas.drawRect(r, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2E6AD0), lapis, Color(0xFF16397A)]).createShader(r));
    final gl = Paint()
      ..color = gold
      ..strokeWidth = 2;
    canvas.drawLine(const Offset(0, 1.5), Offset(s.width, 1.5), gl);
    canvas.drawLine(Offset(0, s.height - 1.5), Offset(s.width, s.height - 1.5), gl);
    final cy = s.height / 2;
    final step = s.height * 1.9;
    final fp = Paint()..color = gold;
    final cp = Paint()..color = const Color(0xFFFFF2C2);
    for (double x = step / 2; x < s.width; x += step) {
      for (int i = 0; i < 8; i++) {
        final a = i * m.pi / 4;
        canvas.drawCircle(Offset(x + m.cos(a) * s.height * .2, cy + m.sin(a) * s.height * .2), s.height * .09, fp);
      }
      canvas.drawCircle(Offset(x, cy), s.height * .1, cp);
      final dx = x + step / 2;
      final d = Path()
        ..moveTo(dx, cy - s.height * .17)
        ..lineTo(dx + s.height * .12, cy)
        ..lineTo(dx, cy + s.height * .17)
        ..lineTo(dx - s.height * .12, cy)
        ..close();
      canvas.drawPath(d, Paint()..color = al(gold, .85));
    }
  }

  @override
  bool shouldRepaint(IshtarBand o) => false;
}

// ---------------------------------------------------------------- iraqi flag
void drawFlag(Canvas canvas, Rect r, double t) {
  const n = 24;
  final amp = r.height * .07;
  double wave(double u) => amp * m.sin(u * 2 * m.pi * 1.2 - t * 2 * m.pi) * (0.2 + 0.8 * u);
  Path band(double y0, double y1) {
    final p = Path();
    for (int i = 0; i <= n; i++) {
      final u = i / n;
      final x = r.left + r.width * u;
      final y = r.top + r.height * y0 + wave(u);
      if (i == 0) {
        p.moveTo(x, y);
      } else {
        p.lineTo(x, y);
      }
    }
    for (int i = n; i >= 0; i--) {
      final u = i / n;
      p.lineTo(r.left + r.width * u, r.top + r.height * y1 + wave(u));
    }
    return p..close();
  }

  canvas.drawPath(band(0, .3345), Paint()..color = const Color(0xFFCE1126));
  canvas.drawPath(band(.3333, .6678), Paint()..color = Colors.white);
  canvas.drawPath(band(.6666, 1), Paint()..color = const Color(0xFF111111));
  final tp = TextPainter(
      text: TextSpan(text: 'الله أكبر', style: TextStyle(color: const Color(0xFF007A3D), fontSize: r.height * .3, fontWeight: FontWeight.w900)),
      textDirection: TextDirection.rtl)
    ..layout();
  tp.paint(canvas, Offset(r.center.dx - tp.width / 2, r.center.dy - tp.height / 2 + wave(.5)));
  canvas.save();
  canvas.clipPath(band(0, 1));
  final sw = r.width / n;
  for (int i = 0; i < n; i++) {
    final u = i / n;
    final d = m.cos(u * 2 * m.pi * 1.2 - t * 2 * m.pi);
    final col = d > 0 ? al(Colors.white, d * .2) : al(Colors.black, -d * .2);
    canvas.drawRect(Rect.fromLTWH(r.left + i * sw, r.top - amp * 2, sw + .6, r.height + amp * 4), Paint()..color = col);
  }
  canvas.restore();
}

class FlagPolePainter extends CustomPainter {
  final double t;
  FlagPolePainter(this.t);
  @override
  void paint(Canvas canvas, Size s) {
    canvas.drawLine(Offset(4, s.height), const Offset(4, 4), Paint()
      ..color = goldDeep
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round);
    canvas.drawCircle(const Offset(4, 4), 4.5, Paint()..color = gold);
    final fw = s.width - 8;
    drawFlag(canvas, Rect.fromLTWH(6, 7, fw, fw * .62), t);
  }

  @override
  bool shouldRepaint(FlagPolePainter o) => o.t != t;
}

class _FlagOnly extends CustomPainter {
  final double t;
  _FlagOnly(this.t);
  @override
  void paint(Canvas canvas, Size s) {
    final a = s.height * .07;
    drawFlag(canvas, Rect.fromLTWH(0, a * 2, s.width, s.height - a * 4), t);
  }

  @override
  bool shouldRepaint(_FlagOnly o) => o.t != t;
}

class WavingFlag extends StatefulWidget {
  final double w;
  const WavingFlag({super.key, this.w = 80});
  @override
  State<WavingFlag> createState() => _WavingFlagState();
}

class _WavingFlagState extends State<WavingFlag> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200))..repeat();
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
        animation: c,
        builder: (ctx, _) => CustomPaint(size: Size(widget.w, widget.w * .75), painter: _FlagOnly(c.value)));
  }
}

// ---------------------------------------------------------------- landmarks
void drawLandmark(Canvas c, Size s, int p, Color col, double opacity) {
  final w = s.width, h = s.height;
  final rr = m.min(w, h);
  final f = Paint()..color = col;
  final st = Paint()
    ..color = col
    ..style = PaintingStyle.stroke
    ..strokeWidth = m.max(1.4, w * .014)
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  final cutF = Paint()..blendMode = BlendMode.clear;
  final cutS = Paint()
    ..blendMode = BlendMode.clear
    ..style = PaintingStyle.stroke
    ..strokeWidth = m.max(1.2, w * .012)
    ..strokeCap = StrokeCap.round;
  void rect(double l, double t, double r, double b) => c.drawRect(Rect.fromLTRB(l * w, t * h, r * w, b * h), f);
  void cutRect(double l, double t, double r, double b) => c.drawRect(Rect.fromLTRB(l * w, t * h, r * w, b * h), cutF);
  void line(double x0, double y0, double x1, double y1) => c.drawLine(Offset(x0 * w, y0 * h), Offset(x1 * w, y1 * h), st);
  void cl(double x0, double y0, double x1, double y1) => c.drawLine(Offset(x0 * w, y0 * h), Offset(x1 * w, y1 * h), cutS);
  void dome(double cx, double by, double r) {
    final rad = r * w;
    c.drawPath(Path()
      ..moveTo(cx * w - rad, by * h)
      ..arcToPoint(Offset(cx * w + rad, by * h), radius: Radius.circular(rad), clockwise: true)
      ..close(), f);
  }

  void spire(double cx, double y, double len) {
    line(cx, y, cx, y - len);
    c.drawCircle(Offset(cx * w, (y - len) * h), w * .014, f);
  }

  void minaret(double cx, double by, double ty, double hw) {
    rect(cx - hw, ty, cx + hw, by);
    rect(cx - hw * 1.6, ty + .05, cx + hw * 1.6, ty + .08);
    dome(cx, ty, hw * 1.3);
    spire(cx, ty - hw * 1.3 * w / h, .06);
  }

  void cutArch(double cx, double by, double hw, double ah) {
    c.drawPath(Path()
      ..moveTo((cx - hw) * w, by * h)
      ..lineTo((cx - hw) * w, (by - ah) * h)
      ..arcToPoint(Offset((cx + hw) * w, (by - ah) * h), radius: Radius.circular(hw * w), clockwise: true)
      ..lineTo((cx + hw) * w, by * h)
      ..close(), cutF);
  }

  void tri(double x0, double y0, double x1, double y1, double x2, double y2) =>
      c.drawPath(Path()..moveTo(x0 * w, y0 * h)..lineTo(x1 * w, y1 * h)..lineTo(x2 * w, y2 * h)..close(), f);
  void palm(double cx, double by, double hh) {
    final top = Offset(cx * w + w * .03, (by - hh) * h);
    c.drawPath(Path()..moveTo(cx * w, by * h)..quadraticBezierTo(cx * w + w * .01, (by - hh * .5) * h, top.dx, top.dy), st..strokeWidth = m.max(2.0, w * .022));
    st.strokeWidth = m.max(1.4, w * .014);
    for (int i = 0; i < 7; i++) {
      final a = -m.pi + i * m.pi / 6;
      final e = top + Offset(m.cos(a) * w * .11, m.sin(a) * h * .08 + h * .06);
      final ct = top + Offset(m.cos(a) * w * .05, m.sin(a) * h * .1 - h * .03);
      c.drawPath(Path()..moveTo(top.dx, top.dy)..quadraticBezierTo(ct.dx, ct.dy, e.dx, e.dy), st);
    }
  }

  void waves(double y0, double x0, double x1) {
    for (int i = 0; i < 2; i++) {
      final y = (y0 + i * .055) * h;
      c.drawPath(
          Path()
            ..moveTo(x0 * w, y)
            ..quadraticBezierTo((x0 + (x1 - x0) * .25) * w, y - h * .03, (x0 + (x1 - x0) * .5) * w, y)
            ..quadraticBezierTo((x0 + (x1 - x0) * .75) * w, y + h * .03, x1 * w, y),
          st);
    }
  }

  void flame(double cx, double by, double hh, double ww) {
    c.drawPath(
        Path()
          ..moveTo(cx * w, by * h)
          ..cubicTo((cx - ww) * w, by * h, (cx - ww * .6) * w, (by - hh * .5) * h, cx * w, (by - hh) * h)
          ..cubicTo((cx + ww * .6) * w, (by - hh * .5) * h, (cx + ww) * w, by * h, cx * w, by * h)
          ..close(),
        f);
  }

  c.saveLayer(Offset.zero & s, Paint()..color = al(Colors.white, opacity));
  switch (p) {
    case 0: // Baghdad - martyr's monument
      c.save();
      c.clipRect(Rect.fromLTRB(0, 0, w * .485, h));
      dome(.5, .78, .3);
      c.restore();
      c.save();
      c.clipRect(Rect.fromLTRB(w * .515, 0, w, h));
      dome(.5, .78, .3);
      c.restore();
      rect(.16, .78, .84, .88);
      line(.5, .78, .5, .2);
      break;
    case 1: // Babylon - Ishtar gate
      rect(.12, .36, .34, .9);
      rect(.66, .36, .88, .9);
      rect(.34, .5, .66, .9);
      for (int i = 0; i < 4; i++) {
        rect(.12 + i * .0575, .3, .12 + i * .0575 + .035, .36);
        rect(.66 + i * .0575, .3, .66 + i * .0575 + .035, .36);
      }
      cutArch(.5, .9, .09, .2);
      for (int i = 0; i < 3; i++) {
        cutRect(.16, .46 + i * .13, .21, .5 + i * .13);
        cutRect(.25, .46 + i * .13, .30, .5 + i * .13);
        cutRect(.70, .46 + i * .13, .75, .5 + i * .13);
        cutRect(.79, .46 + i * .13, .84, .5 + i * .13);
      }
      break;
    case 2: // Karbala
      dome(.5, .6, .2);
      rect(.3, .6, .7, .88);
      minaret(.2, .88, .34, .022);
      minaret(.8, .88, .34, .022);
      spire(.5, .6 - .2 * w / h, .07);
      cutArch(.5, .88, .07, .16);
      cl(.3, .66, .7, .66);
      break;
    case 3: // Najaf
      dome(.5, .56, .23);
      rect(.27, .56, .73, .88);
      minaret(.16, .88, .22, .025);
      minaret(.84, .88, .22, .025);
      spire(.5, .56 - .23 * w / h, .07);
      cutArch(.5, .88, .1, .2);
      cl(.27, .62, .73, .62);
      break;
    case 4: // Qadisiyah - palms
      palm(.3, .9, .6);
      palm(.55, .9, .78);
      palm(.78, .9, .5);
      rect(.1, .88, .9, .93);
      break;
    case 5: // Muthanna - dunes and sun
      c.drawPath(
          Path()
            ..moveTo(0, h * .9)
            ..quadraticBezierTo(w * .25, h * .45, w * .5, h * .8)
            ..quadraticBezierTo(w * .75, h * .55, w, h * .85)
            ..lineTo(w, h)
            ..lineTo(0, h)
            ..close(),
          f);
      c.drawCircle(Offset(w * .78, h * .26), rr * .13, f);
      for (int i = 0; i < 10; i++) {
        final a = i * m.pi / 5;
        c.drawLine(Offset(w * .78 + m.cos(a) * rr * .18, h * .26 + m.sin(a) * rr * .18), Offset(w * .78 + m.cos(a) * rr * .26, h * .26 + m.sin(a) * rr * .26), st);
      }
      break;
    case 6: // Dhi Qar - ziggurat of Ur
      rect(.15, .76, .85, .9);
      rect(.27, .62, .73, .76);
      rect(.38, .5, .62, .62);
      rect(.45, .4, .55, .5);
      cl(.5, .9, .5, .5);
      cl(.46, .9, .46, .78);
      cl(.54, .9, .54, .78);
      break;
    case 7: // Maysan - mudhif and boat
      c.drawPath(
          Path()
            ..moveTo(w * .12, h * .8)
            ..arcToPoint(Offset(w * .88, h * .8), radius: Radius.elliptical(w * .38, h * .5), clockwise: true)
            ..close(),
          f);
      for (int i = 1; i < 5; i++) {
        final x = .12 + i * .152;
        final k = (x - .5) / .38;
        cl(x, .8, x, .8 - .5 * m.sqrt(m.max(0.0, 1 - k * k)) + .04);
      }
      cutArch(.5, .8, .08, .18);
      c.drawPath(
          Path()
            ..moveTo(w * .18, h * .86)
            ..quadraticBezierTo(w * .5, h * 1.0, w * .82, h * .86)
            ..close(),
          f);
      break;
    case 8: // Basra - dhow
      c.drawPath(
          Path()
            ..moveTo(w * .15, h * .7)
            ..lineTo(w * .85, h * .7)
            ..lineTo(w * .72, h * .86)
            ..lineTo(w * .28, h * .86)
            ..close(),
          f);
      rect(.495, .16, .505, .7);
      tri(.52, .18, .52, .66, .88, .66);
      tri(.48, .3, .48, .66, .18, .66);
      waves(.9, .05, .95);
      break;
    case 9: // Wasit - barrage
      rect(.08, .34, .92, .42);
      for (int i = 0; i < 6; i++) {
        rect(.1 + i * .16, .42, .1 + i * .16 + .06, .72);
      }
      rect(.08, .72, .92, .8);
      waves(.86, .05, .95);
      break;
    case 10: // Diyala - orange tree
      rect(.47, .55, .53, .9);
      c.drawCircle(Offset(w * .5, h * .36), rr * .28, f);
      c.drawCircle(Offset(w * .36, h * .48), rr * .2, f);
      c.drawCircle(Offset(w * .64, h * .48), rr * .2, f);
      for (int i = 0; i < 5; i++) {
        c.drawCircle(Offset(w * (.38 + i * .06), h * (.34 + (i % 2) * .12)), rr * .04, cutF);
      }
      rect(.25, .9, .75, .93);
      break;
    case 11: // Salah al-Din - Malwiya minaret
      rect(.3, .86, .7, .92);
      for (int i = 0; i < 5; i++) {
        final hw = .17 - i * .025;
        final y1 = .86 - i * .13;
        rect(.5 - hw, y1 - .12, .5 + hw, y1);
        cl(.5 - hw, y1 - .02, .5 + hw, y1 - .1);
      }
      dome(.5, .22, .05);
      spire(.5, .22 - .05 * w / h, .05);
      break;
    case 12: // Kirkuk - eternal flames
      flame(.34, .88, .5, .13);
      flame(.5, .88, .72, .16);
      flame(.66, .88, .46, .12);
      rect(.2, .88, .8, .93);
      break;
    case 13: // Nineveh - leaning Al-Hadba minaret
      c.drawPath(
          Path()
            ..moveTo(w * .43, h * .9)
            ..lineTo(w * .57, h * .9)
            ..lineTo(w * .66, h * .26)
            ..lineTo(w * .54, h * .26)
            ..close(),
          f);
      for (int i = 0; i < 4; i++) {
        final y = .8 - i * .14;
        final t = (.9 - y) / .64;
        cl(.43 + .11 * t, y, .57 + .09 * t, y);
      }
      dome(.6, .26, .06);
      spire(.6, .26 - .06 * w / h, .05);
      rect(.3, .9, .7, .94);
      break;
    case 14: // Anbar - Haditha dam
      rect(.08, .48, .92, .84);
      rect(.04, .44, .96, .5);
      for (int i = 0; i < 6; i++) {
        cutRect(.13 + i * .14, .6, .13 + i * .14 + .09, .84);
      }
      waves(.9, .05, .95);
      break;
    case 15: // Dohuk - mountains
      tri(0, .9, .28, .38, .52, .9);
      tri(.3, .9, .58, .25, .88, .9);
      tri(.6, .9, .82, .48, 1.0, .9);
      cl(.22, .5, .34, .5);
      cl(.5, .4, .66, .4);
      break;
    case 16: // Erbil - citadel
      c.drawPath(
          Path()
            ..moveTo(w * .12, h * .9)
            ..lineTo(w * .88, h * .9)
            ..lineTo(w * .78, h * .5)
            ..lineTo(w * .22, h * .5)
            ..close(),
          f);
      rect(.26, .38, .74, .5);
      for (int i = 0; i < 7; i++) {
        rect(.26 + i * .07, .33, .26 + i * .07 + .04, .38);
      }
      cutArch(.5, .9, .08, .22);
      for (int i = 0; i < 4; i++) {
        cutRect(.3 + i * .12, .42, .33 + i * .12, .47);
      }
      break;
    case 17: // Sulaymaniyah - mountains and waterfall
      tri(0, .9, .3, .34, .55, .9);
      tri(.4, .9, .7, .25, 1.0, .9);
      cl(.5, .5, .5, .9);
      cl(.55, .42, .55, .9);
      cl(.6, .55, .6, .9);
      break;
    default: // Halabja - terraced houses
      tri(0, .9, .5, .22, 1.0, .9);
      for (int i = 0; i < 6; i++) {
        rect(.08 + .13 * i, .74 - .08 * i, .08 + .13 * i + .11, .9);
        cutRect(.11 + .13 * i, .8 - .08 * i, .14 + .13 * i, .84 - .08 * i);
      }
      break;
  }
  c.restore();
}

class LandmarkPainter extends CustomPainter {
  final int p;
  final Color col;
  final double opacity;
  LandmarkPainter(this.p, this.col, this.opacity);
  @override
  void paint(Canvas canvas, Size s) => drawLandmark(canvas, s, p, col, opacity);
  @override
  bool shouldRepaint(LandmarkPainter o) => o.p != p || o.col != col || o.opacity != opacity;
}

// ---------------------------------------------------------------- chest
class ChestPainter extends CustomPainter {
  final bool open;
  final double t;
  ChestPainter(this.open, this.t);
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    if (open) {
      final glow = .55 + .3 * m.sin(t * 2 * m.pi);
      canvas.drawCircle(Offset(w / 2, h * .4), w * .85, Paint()..shader = RadialGradient(colors: [al(goldLight, glow), al(gold, 0)]).createShader(Rect.fromCircle(center: Offset(w / 2, h * .4), radius: w * .85)));
    }
    final bodyC = open ? const Color(0xFF8B4A12) : const Color(0xFF4F5560);
    final bandC = open ? gold : const Color(0xFF9AA0AC);
    final ol = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = al(Colors.black, .55);
    final body = RRect.fromRectAndRadius(Rect.fromLTWH(w * .08, h * .47, w * .84, h * .45), Radius.circular(w * .06));
    if (open) {
      for (int i = 0; i < 7; i++) {
        canvas.drawCircle(Offset(w * (.2 + i * .1), h * (.45 - (i % 3) * .035)), w * .075, Paint()..color = i.isEven ? gold : goldLight);
      }
    }
    canvas.drawRRect(body, Paint()..color = bodyC);
    canvas.drawRRect(body, ol);
    final dy = open ? -h * .13 : 0.0;
    final lid = Path()
      ..moveTo(w * .08, h * .47 + dy)
      ..quadraticBezierTo(w * .5, -h * .22 + dy, w * .92, h * .47 + dy)
      ..close();
    canvas.drawPath(lid, Paint()..color = _lit(bodyC, open ? .3 : .34));
    canvas.drawPath(lid, ol);
    final bp = Paint()..color = bandC;
    canvas.drawRect(Rect.fromLTWH(w * .26, h * .47, w * .07, h * .45), bp);
    canvas.drawRect(Rect.fromLTWH(w * .67, h * .47, w * .07, h * .45), bp);
    canvas.drawRect(Rect.fromLTWH(w * .08, h * .62, w * .84, h * .05), bp);
    canvas.drawCircle(Offset(w / 2, h * .6), w * .08, Paint()..color = bandC);
    canvas.drawCircle(Offset(w / 2, h * .6), w * .08, ol);
    canvas.drawCircle(Offset(w / 2, h * .6), w * .025, Paint()..color = Colors.black87);
  }

  @override
  bool shouldRepaint(ChestPainter o) => o.open != open || o.t != t;
}

// ---------------------------------------------------------------- rug, tea, grid, coins
class RugPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final r = RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(10));
    canvas.drawRRect(r.shift(const Offset(0, 3)), Paint()..color = al(Colors.black, .35)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
    canvas.drawRRect(r, Paint()..color = const Color(0xFF8B1E2D));
    canvas.drawRRect(r.deflate(3), Paint()..style = PaintingStyle.stroke..strokeWidth = 3..color = gold);
    canvas.drawRRect(r.deflate(9), Paint()..style = PaintingStyle.stroke..strokeWidth = 1.5..color = al(gold, .6));
    final dp = Paint()..color = al(gold, .6);
    for (double x = 22; x < s.width - 12; x += 26) {
      final c = Offset(x, s.height / 2);
      canvas.drawPath(Path()..moveTo(c.dx, c.dy - 6)..lineTo(c.dx + 6, c.dy)..lineTo(c.dx, c.dy + 6)..lineTo(c.dx - 6, c.dy)..close(), dp);
      canvas.drawCircle(Offset(x + 13, s.height / 2), 2, Paint()..color = al(Colors.white, .5));
    }
    final fp = Paint()
      ..color = const Color(0xFFEFD9A0)
      ..strokeWidth = 2;
    for (double x = 4; x < s.width; x += 6) {
      canvas.drawLine(Offset(x, 0), Offset(x, -6), fp);
      canvas.drawLine(Offset(x, s.height), Offset(x, s.height + 6), fp);
    }
  }

  @override
  bool shouldRepaint(RugPainter o) => false;
}

class TeaPainter extends CustomPainter {
  final double t;
  TeaPainter(this.t);
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    canvas.drawOval(Rect.fromLTWH(0, h * .86, w, h * .14), Paint()..color = const Color(0xFFE8C26A));
    final glass = Path()
      ..moveTo(w * .18, h * .38)
      ..quadraticBezierTo(w * .02, h * .62, w * .22, h * .88)
      ..lineTo(w * .78, h * .88)
      ..quadraticBezierTo(w * .98, h * .62, w * .82, h * .38)
      ..close();
    canvas.drawPath(glass, Paint()..color = al(const Color(0xFFB5380F), .92));
    canvas.drawPath(glass, Paint()..style = PaintingStyle.stroke..strokeWidth = 2.5..color = al(Colors.white, .8));
    canvas.drawRect(Rect.fromLTWH(w * .16, h * .34, w * .68, h * .06), Paint()..color = al(Colors.white, .85));
    final st = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < 3; i++) {
      final ph = (t * 2 + i * .33) % 1;
      st.color = al(Colors.white, (1 - ph) * .6);
      final x = w * (.32 + i * .18);
      final y0 = h * .3 - ph * h * .28;
      canvas.drawPath(Path()..moveTo(x, y0)..cubicTo(x - 5, y0 - 7, x + 5, y0 - 12, x, y0 - 18), st);
    }
  }

  @override
  bool shouldRepaint(TeaPainter o) => true;
}

class GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final cs = s.width / 8;
    final p = Paint();
    for (int r = 0; r < 8; r++) {
      for (int c = 0; c < 8; c++) {
        p.color = al(Colors.white, (r + c) % 2 == 0 ? .07 : .02);
        canvas.drawRect(Rect.fromLTWH(c * cs, r * cs, cs, cs), p);
      }
    }
  }

  @override
  bool shouldRepaint(GridPainter o) => false;
}

class FrameShinePainter extends CustomPainter {
  final double t;
  final double radius, thick;
  FrameShinePainter(this.t, this.radius, this.thick);
  @override
  void paint(Canvas canvas, Size s) {
    final outer = RRect.fromRectAndRadius(Offset.zero & s, Radius.circular(radius));
    final inner = outer.deflate(thick);
    final ring = Path.combine(PathOperation.difference, Path()..addRRect(outer), Path()..addRRect(inner));
    canvas.save();
    canvas.clipPath(ring);
    final x = (t * 1.7 - .45) * s.width;
    final rc = Rect.fromLTWH(x, 0, s.width * .35, s.height);
    canvas.drawRect(rc, Paint()..shader = LinearGradient(begin: Alignment.centerLeft, end: Alignment.centerRight, colors: [al(Colors.white, 0), al(Colors.white, .8), al(Colors.white, 0)]).createShader(rc));
    canvas.restore();
    final stud = Paint()..color = goldLight;
    final dark = Paint()..color = const Color(0xFF7A4B00);
    final o = thick / 2;
    for (final c in [Offset(o, o), Offset(s.width - o, o), Offset(o, s.height - o), Offset(s.width - o, s.height - o)]) {
      canvas.drawCircle(c, thick * .42, dark);
      canvas.drawCircle(c, thick * .32, stud);
    }
  }

  @override
  bool shouldRepaint(FrameShinePainter o) => o.t != t;
}

class CoinRain extends CustomPainter {
  final double t;
  CoinRain(this.t);
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint();
    for (int i = 0; i < 40; i++) {
      final seed = (i * 0.7548776) % 1;
      final y = ((t * (.7 + seed * .8) + seed * 5) % 1) * (s.height + 40) - 20;
      final x = ((i * 0.381966) % 1) * s.width;
      final w = 9.0 * (0.4 + 0.6 * m.cos(t * 12 + i).abs());
      p.color = i % 3 == 0 ? goldDeep : gold;
      canvas.drawOval(Rect.fromCenter(center: Offset(x, y), width: w * 2, height: 18), p);
    }
  }

  @override
  bool shouldRepaint(CoinRain o) => true;
}

// golden road linking the level nodes of one province
class MapPathPainter extends CustomPainter {
  final List<Offset> pts;
  final int reach;
  MapPathPainter(this.pts, this.reach);

  Path _seg(int i) {
    final a = pts[i], b = pts[i + 1];
    final mid = Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
    final d = b - a;
    final len = d.distance;
    final nx = len == 0 ? 0.0 : -d.dy / len;
    final ny = len == 0 ? 0.0 : d.dx / len;
    final amp = (i.isEven ? 1 : -1) * 9.0;
    return Path()
      ..moveTo(a.dx, a.dy)
      ..quadraticBezierTo(mid.dx + nx * amp, mid.dy + ny * amp, b.dx, b.dy);
  }

  @override
  void paint(Canvas canvas, Size s) {
    final dim = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round
      ..color = al(gold, .3);
    final shadow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 13
      ..strokeCap = StrokeCap.round
      ..color = al(Colors.black, .3);
    final body = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round
      ..color = goldDeep;
    final top = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..color = gold;
    final dash = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..color = al(Colors.white, .75);
    for (int i = 0; i < pts.length - 1; i++) {
      final p = _seg(i);
      if (i < reach) {
        canvas.drawPath(p, shadow);
        canvas.drawPath(p, body);
        canvas.drawPath(p, top);
        for (final mt in p.computeMetrics()) {
          double d = 0;
          while (d < mt.length) {
            canvas.drawPath(mt.extractPath(d, m.min(d + 5, mt.length)), dash);
            d += 13;
          }
        }
      } else {
        canvas.drawPath(p, dim);
      }
    }
  }

  @override
  bool shouldRepaint(MapPathPainter o) => o.reach != reach || o.pts.length != pts.length;
}

// ---------------------------------------------------------------- knosh sprites
class KImg extends StatelessWidget {
  final String n;
  final double h;
  const KImg(this.n, this.h, {super.key});
  @override
  Widget build(BuildContext context) {
    return Image.asset('assets/knosh_$n.png', height: h, width: h * kAr, fit: BoxFit.contain, gaplessPlayback: true, filterQuality: FilterQuality.medium);
  }
}

// loops through poses (used on win / lose / home screens)
class PoseLoop extends StatefulWidget {
  final List<String> names;
  final List<int> ms;
  final double h;
  final bool bounce;
  final double sway;
  const PoseLoop({super.key, required this.names, required this.ms, required this.h, this.bounce = false, this.sway = 0});
  @override
  State<PoseLoop> createState() => _PoseLoopState();
}

class _PoseLoopState extends State<PoseLoop> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat();
  late final int t0 = DateTime.now().millisecondsSinceEpoch;
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
        animation: c,
        builder: (ctx, _) {
          final total = widget.ms.fold(0, (a, b) => a + b);
          int e = (DateTime.now().millisecondsSinceEpoch - t0) % total;
          int idx = 0;
          while (idx < widget.ms.length - 1 && e >= widget.ms[idx]) {
            e -= widget.ms[idx];
            idx++;
          }
          final ph = e / widget.ms[idx];
          final dy = widget.bounce ? -widget.h * .06 * m.sin(ph * m.pi) : 0.0;
          final rot = widget.sway * m.sin(c.value * 2 * m.pi);
          return Transform.translate(
              offset: Offset(0, dy), child: Transform.rotate(angle: rot, alignment: Alignment.bottomCenter, child: KImg(widget.names[idx], widget.h)));
        });
  }
}

// ---------------------------------------------------------------- live knosh on the rug
class KnoshStage extends StatefulWidget {
  final double height;
  final int province;
  const KnoshStage({super.key, required this.height, required this.province});
  @override
  State<KnoshStage> createState() => KnoshStageState();
}

class KnoshStageState extends State<KnoshStage> with SingleTickerProviderStateMixin {
  late final Ticker _tk;
  Duration _last = Duration.zero;
  double _clock = 0, _x = .3, _since = 0, _hold = 0, _phase = 0, _frameT = 0, _sipT = 0;
  int _dir = 1, _frameMs = 260, _textKey = 0, _stepN = 0;
  String _mode = 'stand';
  List<String> _frames = ['idle'];
  bool _step = false;
  String _text = 'يلا نبدي!';

  @override
  void initState() {
    super.initState();
    _tk = createTicker(_onTick)..start();
  }

  @override
  void dispose() {
    _tk.dispose();
    super.dispose();
  }

  void say(String t) {
    _text = t;
    _textKey++;
    if (mounted) setState(() {});
  }

  void react(List<String> frames, double seconds, {String? say, int ms = 260}) {
    if (_mode == 'frozen') return;
    _mode = 'react';
    _frames = frames;
    _frameMs = ms;
    _hold = seconds;
    _since = 0;
    if (frames.contains('jump')) Sfx.play('jump', vol: .6);
    if (frames.contains('clap1')) Sfx.play('clap', vol: .55);
    if (say != null) this.say(say);
  }

  void poke() {
    if (_mode == 'frozen') return;
    _since = 0;
    if (_mode == 'tea') {
      _mode = 'walk';
      _phase = 0;
      say('يلا كمّل! 💪');
    }
  }

  void freeze() {
    _mode = 'frozen';
  }

  void _tapKnosh() {
    Sfx.play('click');
    const lines = ['أني هنا! 😄', 'ركّز باللعبة 😉', 'كلّش حلو!', 'لا تخلّيني أنتظر ☕'];
    react(['thumb'], 1.6, say: lines[rnd.nextInt(lines.length)]);
  }

  void _onTick(Duration el) {
    double dt = (el - _last).inMicroseconds / 1000000.0;
    _last = el;
    if (dt > .1) dt = .1;
    if (dt < 0) dt = 0;
    if (_mode == 'frozen') return;
    _clock += dt;
    _since += dt;
    if (_mode == 'react') {
      _hold -= dt;
      if (_hold <= 0) {
        _mode = 'walk';
        _phase = 0;
      }
    } else if (_mode == 'tea') {
      _sipT += dt;
      if (_sipT > 3.5) {
        _sipT = 0;
        Sfx.play('sip', vol: .5);
      }
    } else if (_since >= 8) {
      _mode = 'tea';
      _sipT = 0;
      Sfx.play('sip', vol: .5);
      say('اشرب چاي وانتظرك ☕');
    } else {
      _phase += dt;
      if (_mode == 'walk') {
        _x += _dir * .15 * dt;
        if (_x > 1) {
          _x = 1;
          _dir = -1;
        } else if (_x < 0) {
          _x = 0;
          _dir = 1;
        }
        _frameT += dt;
        if (_frameT >= .26) {
          _frameT = 0;
          _step = !_step;
          _stepN++;
          if (_stepN.isEven) Sfx.step();
        }
        if (_phase > 5.5) {
          _mode = 'stand';
          _phase = 0;
        }
      } else if (_phase > 1.6) {
        _mode = 'walk';
        _phase = 0;
      }
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final h = widget.height;
    final rh = (h * .15).clamp(26.0, 40.0);
    final bot = rh * .3 - 2;
    final kh = h - bot;
    final sw = kh * kAr;
    return LayoutBuilder(builder: (c, box) {
      final w = box.maxWidth;
      final left = (w - sw) * _x;
      String name;
      if (_mode == 'walk') {
        name = _dir < 0 ? (_step ? 'wl2' : 'wl1') : (_step ? 'wr2' : 'wr1');
      } else if (_mode == 'tea') {
        name = 'tea';
      } else if (_mode == 'react') {
        final i = ((_clock * 1000).floor() ~/ _frameMs) % _frames.length;
        name = _frames[i];
      } else {
        name = 'idle';
      }
      double dy = 0;
      if (_mode == 'walk') dy = -kh * .014 * m.sin(_clock * 12.1).abs();
      if (name == 'jump') dy -= kh * .07 * m.sin(_clock * 11).abs();
      final sc = 1 + .012 * m.sin(_clock * 2.6);
      final cx = left + sw / 2;
      final onRight = cx < w * .5;
      final maxW = (onRight ? (w - cx - 44) : (cx - 44)).clamp(110.0, 300.0);
      return SizedBox(
        height: h,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned(left: w * .12, right: w * .12, bottom: rh * .55, height: h * .62, child: IgnorePointer(child: CustomPaint(painter: LandmarkPainter(widget.province, Colors.white, .14)))),
          Positioned(left: 8, right: 8, bottom: 4, height: rh, child: CustomPaint(painter: RugPainter())),
          Positioned(left: 22, bottom: rh * .55, width: 30, height: 40, child: CustomPaint(painter: TeaPainter(_clock % 1))),
          Positioned(right: 20, bottom: rh * .55, width: 58, height: h * .55, child: CustomPaint(painter: FlagPolePainter(_clock * .5))),
          Positioned(
            left: left,
            bottom: bot,
            width: sw,
            height: kh,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _tapKnosh,
              child: Transform.translate(offset: Offset(0, dy), child: Transform(alignment: Alignment.bottomCenter, transform: Matrix4.diagonal3Values(1, sc, 1), child: KImg(name, kh))),
            ),
          ),
          Positioned(
            top: 2,
            left: onRight ? cx + 40 : null,
            right: onRight ? null : (w - cx) + 40,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxW),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: Container(
                  key: ValueKey(_textKey),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  decoration: BoxDecoration(color: const Color(0xFFFFF3D6), borderRadius: BorderRadius.circular(18), border: Border.all(color: gold, width: 2), boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 6)]),
                  child: Text(_text, style: const TextStyle(color: Colors.black87, fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ),
            ),
          ),
        ]),
      );
    });
  }
}

// ---------------------------------------------------------------- small widgets
class SoundBtn extends StatelessWidget {
  final bool on;
  final IconData onIcon, offIcon;
  final VoidCallback onTap;
  const SoundBtn({super.key, required this.on, required this.onIcon, required this.offIcon, required this.onTap});
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        margin: const EdgeInsets.symmetric(horizontal: 3),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: on ? const [goldLight, goldDeep] : const [Color(0xFF9E9E9E), Color(0xFF5E5E5E)]),
          boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 4, offset: Offset(0, 2))],
        ),
        child: Icon(on ? onIcon : offIcon, size: 20, color: const Color(0xFF3B2300)),
      ),
    );
  }
}

// ---------------------------------------------------------------- home / map
const double kWelcomeH = 176;
const double kCardH = 340;

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeState();
}

class _HomeState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  Timer? tm;
  final ScrollController sc = ScrollController();
  late final AnimationController pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300))..repeat(reverse: true);

  @override
  void initState() {
    super.initState();
    tm = Timer.periodic(const Duration(seconds: 15), (_) {
      Store.tick();
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      precacheKnosh(context);
      final cp = m.min(Store.current, 284) ~/ 15;
      if (sc.hasClients) {
        final off = kWelcomeH + cp * (kCardH + 16);
        sc.jumpTo(m.min(off, sc.position.maxScrollExtent));
      }
    });
  }

  @override
  void dispose() {
    tm?.cancel();
    sc.dispose();
    pulse.dispose();
    super.dispose();
  }

  void _msg(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t, style: const TextStyle(fontSize: 16)), duration: const Duration(seconds: 2)));

  void _gift() {
    final d = DateTime.now();
    final key = '${d.year}-${d.month}-${d.day}';
    if (Store.sp.getString('gift') == key) {
      Sfx.play('bad', vol: .5);
      _msg('استلمت هديتك اليوم، ارجع باجر 🎁');
      return;
    }
    Store.sp.setString('gift', key);
    Store.addLife();
    unawaited(Cloud.gift());
    Sfx.play('gift');
    setState(() {});
    _msg('عاش! حصلت حياة إضافية ❤️');
  }

  void _play(int p, int l) {
    final g = p * 15 + l;
    if (!Store.unlocked(g)) {
      Sfx.play('bad', vol: .5);
      _msg('خلّص المرحلة السابقة أول 🔒');
      return;
    }
    Store.tick();
    if (Store.lives <= 0) {
      Sfx.play('bad', vol: .5);
      _msg('خلصت الحيوات! خذ الهدية 🎁 أو انتظر شوية');
      return;
    }
    Sfx.play('click');
    Navigator.push(context, MaterialPageRoute(builder: (_) => GameScreen(p: p, l: l))).then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          SizedBox(height: 20, width: double.infinity, child: CustomPaint(painter: IshtarBand())),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 8, 4),
            child: Row(children: [
              CircleAvatar(radius: 27, backgroundColor: gold, child: CircleAvatar(radius: 24, backgroundColor: const Color(0xFFFBE7B5), backgroundImage: const AssetImage('assets/knosh_face.png'))),
              const SizedBox(width: 8),
              const Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Text('كنوز العراق', style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold, color: gold)))),
              Text('${Store.lives}', style: const TextStyle(fontSize: 22)),
              const Text(' ❤️ ', style: TextStyle(fontSize: 22)),
              IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () {
                    Sfx.play('click');
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const LeaderScreen()));
                  },
                  icon: const Text('🏆', style: TextStyle(fontSize: 28))),
              IconButton(visualDensity: VisualDensity.compact, onPressed: _gift, icon: const Text('🎁', style: TextStyle(fontSize: 28))),
            ]),
          ),
          Expanded(
            child: ListView.builder(
              controller: sc,
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
              itemCount: Store.provs.length + 1,
              itemBuilder: (c, i) {
                if (i == 0) return _welcome();
                return _provCard(i - 1);
              },
            ),
          ),
        ]),
      ),
    );
  }

  Widget _welcome() {
    final first = Store.done == 0;
    return SizedBox(
      height: kWelcomeH,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          PoseLoop(names: const ['wave', 'idle'], ms: const [700, 500], h: kWelcomeH - 12),
          const SizedBox(width: 4),
          Expanded(
            child: Container(
              margin: const EdgeInsets.only(bottom: 40),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: const Color(0xFFFFF3D6), borderRadius: BorderRadius.circular(18), border: Border.all(color: gold, width: 2), boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 6)]),
              child: Text(first ? 'هلا بيك يا بطل! أني كنوش، يلا نلم كنوز العراق محافظة محافظة 💛' : 'رجعت يا بطل! كمّل من وين وقفت 💛', style: const TextStyle(color: Colors.black87, fontSize: 16, fontWeight: FontWeight.w600)),
            ),
          ),
          Column(mainAxisAlignment: MainAxisAlignment.end, children: [
            SoundBtn(
                on: Store.musicOn,
                onIcon: Icons.music_note,
                offIcon: Icons.music_off,
                onTap: () {
                  Sfx.toggleMusic();
                  setState(() {});
                }),
            const SizedBox(height: 6),
            SoundBtn(
                on: Store.sfxOn,
                onIcon: Icons.volume_up,
                offIcon: Icons.volume_off,
                onTap: () {
                  Sfx.toggleSfx();
                  setState(() {});
                }),
            const SizedBox(height: 4),
          ]),
        ]),
      ),
    );
  }

  Widget _provCard(int p) {
    final prov = Store.provs[p];
    final col = provColors[p % provColors.length];
    int done = 0;
    for (int l = 0; l < 15; l++) {
      if (Store.stars[p * 15 + l] > 0) done++;
    }
    final cur = Store.current;
    return Container(
      height: kCardH,
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [col, navy]),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: gold, width: 3),
        boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 8, offset: Offset(0, 4))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(23),
        child: Stack(children: [
          Positioned.fill(child: CustomPaint(painter: StarsPainter(.06))),
          Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
              child: Row(children: [
                SizedBox(width: 58, height: 44, child: CustomPaint(painter: LandmarkPainter(p, goldLight, 1))),
                const SizedBox(width: 10),
                Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Text(prov.name, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: gold)))),
                Text('$done/15 ', style: const TextStyle(fontSize: 20)),
                const Text('🎁', style: TextStyle(fontSize: 22)),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
              child: ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: done / 15, minHeight: 12, backgroundColor: Colors.black38, color: gold)),
            ),
            Expanded(child: _map(p, done, cur)),
          ]),
        ]),
      ),
    );
  }

  Offset _nodePos(int l, double w, double h) {
    final row = l ~/ 5, k = l % 5;
    const xl = .27, xr = .89;
    final fr = k / 4;
    final x = (row.isEven ? xr - (xr - xl) * fr : xl + (xr - xl) * fr) * w;
    const ys = [.22, .53, .84];
    return Offset(x, ys[row] * h + 6 * m.sin(l * 1.3));
  }

  Widget _map(int p, int done, int cur) {
    return LayoutBuilder(builder: (c, box) {
      final w = box.maxWidth, h = box.maxHeight;
      final pts = <Offset>[];
      for (int l = 0; l < 15; l++) {
        pts.add(_nodePos(l, w, h));
      }
      final chest = Offset(w * .09, pts[14].dy);
      pts.add(chest);
      return Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(child: Padding(padding: EdgeInsets.fromLTRB(w * .12, h * .08, w * .12, h * .06), child: CustomPaint(painter: LandmarkPainter(p, Colors.white, .12)))),
        Positioned.fill(child: CustomPaint(painter: MapPathPainter(pts, done))),
        Positioned(
          left: chest.dx - 26,
          top: chest.dy - 30,
          width: 52,
          height: 52,
          child: AnimatedBuilder(animation: pulse, builder: (c2, _) => CustomPaint(painter: ChestPainter(done >= 15, pulse.value))),
        ),
        for (int l = 0; l < 15; l++) _node(p, l, pts[l], cur),
      ]);
    });
  }

  Widget _node(int p, int l, Offset pos, int cur) {
    final g = p * 15 + l;
    final un = Store.unlocked(g);
    final st = Store.stars[g];
    final isCur = g == cur;
    final boss = Store.provs[p].levels[l].boss;
    return Positioned(
      left: pos.dx - 25,
      top: pos.dy - 22,
      width: 50,
      height: 62,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _play(p, l),
        child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
          if (isCur)
            Align(
              alignment: Alignment.topCenter,
              child: AnimatedBuilder(
                animation: pulse,
                builder: (c, _) => Transform.scale(
                  scale: 1.2 + .25 * pulse.value,
                  child: Container(width: 44, height: 44, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: al(Colors.white, .85 - .5 * pulse.value), width: 3))),
                ),
              ),
            ),
          Align(
            alignment: Alignment.topCenter,
            child: Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: un
                    ? LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: boss ? const [Color(0xFFFF8A65), Color(0xFFC2410C)] : const [goldLight, goldDeep])
                    : const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF9E9E9E), Color(0xFF5E5E5E)]),
                border: Border.all(color: un ? Colors.white : Colors.black26, width: 2),
                boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 4, offset: Offset(0, 3))],
              ),
              child: un ? Text('${l + 1}', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold, color: Color(0xFF3B2300))) : const Text('🔒', style: TextStyle(fontSize: 18)),
            ),
          ),
          if (boss) const Positioned(top: -15, left: 0, right: 0, child: Center(child: Text('👑', style: TextStyle(fontSize: 18)))),
          if (st > 0) Positioned(top: 45, left: 0, right: 0, child: Center(child: Text('⭐' * st, style: const TextStyle(fontSize: 10)))),
          if (isCur)
            Positioned(
              top: boss ? -50 : -36,
              left: 0,
              right: 0,
              child: Center(
                child: AnimatedBuilder(
                  animation: pulse,
                  builder: (c, _) => Transform.translate(
                    offset: Offset(0, -4 * pulse.value),
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFFFBE7B5), border: Border.all(color: gold, width: 2), image: const DecorationImage(image: AssetImage('assets/knosh_face.png'), fit: BoxFit.cover)),
                    ),
                  ),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------- leaderboard
class LeaderScreen extends StatefulWidget {
  const LeaderScreen({super.key});
  @override
  State<LeaderScreen> createState() => _LeaderState();
}

class _LeaderState extends State<LeaderScreen> {
  late Future<List<Map<String, dynamic>>?> f = Cloud.top();

  void _rename() {
    final ctl = TextEditingController();
    showDialog(
        context: context,
        builder: (c) => AlertDialog(
              title: const Text('اسمك في الترتيب'),
              content: TextField(controller: ctl, maxLength: 20, autofocus: true, decoration: const InputDecoration(hintText: 'اكتب اسمك')),
              actions: [
                TextButton(
                    onPressed: () async {
                      final n = ctl.text.trim();
                      Navigator.pop(c);
                      if (n.isNotEmpty) {
                        await Cloud.rename(n);
                        await Cloud.save(Store.done, Store.total);
                        if (!mounted) return;
                        setState(() {
                          f = Cloud.top();
                        });
                      }
                    },
                    child: const Text('حفظ')),
              ],
            ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('🏆 لوحة الأبطال', style: TextStyle(color: gold, fontWeight: FontWeight.bold)), backgroundColor: navy, actions: [IconButton(onPressed: _rename, icon: const Icon(Icons.edit))]),
      body: FutureBuilder<List<Map<String, dynamic>>?>(
        future: f,
        builder: (c, s) {
          if (s.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator(color: gold));
          final d = s.data;
          if (d == null) return const Center(child: Text('ما كو اتصال حالياً 📶', style: TextStyle(fontSize: 20)));
          if (d.isEmpty) return const Center(child: Text('كن أول بطل!', style: TextStyle(fontSize: 20)));
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: d.length,
            itemBuilder: (c, i) {
              final r = d[i];
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(color: i == 0 ? goldDeep : babyl, borderRadius: BorderRadius.circular(16), border: Border.all(color: al(gold, .6))),
                child: Row(children: [
                  Text(i < 3 ? ['🥇', '🥈', '🥉'][i] : '${i + 1}', style: const TextStyle(fontSize: 24)),
                  const SizedBox(width: 12),
                  Expanded(child: Text('${r['name'] ?? 'لاعب'}', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold))),
                  Text('${r['stars']} ⭐  ', style: const TextStyle(fontSize: 18)),
                  Text('م${r['levels_done']}', style: const TextStyle(fontSize: 16)),
                ]),
              );
            },
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------- game
class Piece {
  int id, type, r, c, sp, tr = 0, tgt = -1;
  bool dead = false;
  Piece(this.id, this.type, this.r, this.c, [this.sp = 0]);
}

class Spark {
  final double x, y, dx, dy;
  final Color col;
  Spark(this.x, this.y, this.dx, this.dy, this.col);
}

class GameScreen extends StatefulWidget {
  final int p, l;
  const GameScreen({super.key, required this.p, required this.l});
  @override
  State<GameScreen> createState() => _GameState();
}

class _GameState extends State<GameScreen> with TickerProviderStateMixin {
  late final Lv lv;
  late Map<int, int> goals;
  late final Map<int, int> goal0;
  late int moves;
  List<List<Piece?>> g = [];
  final List<Piece> all = [];
  final List<Spark> sparks = [];
  int nid = 0, sparkGen = 0, result = 0, stars = 0, popKey = 0, combo = 0;
  bool busy = false;
  bool _pre = false;
  Piece? sel;
  String pop = '';
  Offset? panStart;
  bool panDone = false;
  final GlobalKey<KnoshStageState> stage = GlobalKey<KnoshStageState>();

  late final AnimationController bg = AnimationController(vsync: this, duration: const Duration(seconds: 14))..repeat();
  late final AnimationController shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 450));
  late final AnimationController rain = AnimationController(vsync: this, duration: const Duration(seconds: 4));

  @override
  void initState() {
    super.initState();
    lv = Store.provs[widget.p].levels[widget.l];
    goals = {...lv.goals};
    goal0 = {...lv.goals};
    moves = lv.moves;
    _fresh();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final k = stage.currentState;
      if (widget.p == 0 && widget.l < 3) {
        k?.react(['point'], 4.0, say: 'بدّل قطعتين جنب بعض حتى تلم ٣ متشابهات!');
      } else {
        k?.react(['wave', 'idle'], 1.8, say: 'يلا نبدي!', ms: 600);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_pre) {
      _pre = true;
      precacheKnosh(context);
    }
  }

  @override
  void dispose() {
    for (final c in [bg, shake, rain]) {
      c.dispose();
    }
    super.dispose();
  }

  // ---- board logic
  void _fresh() {
    final k = lv.types;
    do {
      all.clear();
      g = List.generate(8, (_) => List<Piece?>.filled(8, null));
      for (int r = 0; r < 8; r++) {
        for (int c = 0; c < 8; c++) {
          int t;
          do {
            t = rnd.nextInt(k);
          } while ((c >= 2 && g[r][c - 1]!.type == t && g[r][c - 2]!.type == t) || (r >= 2 && g[r - 1][c]!.type == t && g[r - 2][c]!.type == t));
          final p = Piece(nid++, t, r, c);
          g[r][c] = p;
          all.add(p);
        }
      }
    } while (!_hasMove());
  }

  List<List<int>> _runs() {
    final res = <List<int>>[];
    for (int r = 0; r < 8; r++) {
      int c = 0;
      while (c < 8) {
        final p = g[r][c];
        if (p == null) {
          c++;
          continue;
        }
        int e = c;
        while (e + 1 < 8 && g[r][e + 1] != null && g[r][e + 1]!.type == p.type) {
          e++;
        }
        if (e - c >= 2) res.add([for (int x = c; x <= e; x++) r * 8 + x]);
        c = e + 1;
      }
    }
    for (int c = 0; c < 8; c++) {
      int r = 0;
      while (r < 8) {
        final p = g[r][c];
        if (p == null) {
          r++;
          continue;
        }
        int e = r;
        while (e + 1 < 8 && g[e + 1][c] != null && g[e + 1][c]!.type == p.type) {
          e++;
        }
        if (e - r >= 2) res.add([for (int y = r; y <= e; y++) y * 8 + c]);
        r = e + 1;
      }
    }
    return res;
  }

  bool _anyRun(List<List<int>> t) {
    for (int r = 0; r < 8; r++) {
      for (int c = 0; c < 8; c++) {
        if (c + 2 < 8 && t[r][c] == t[r][c + 1] && t[r][c] == t[r][c + 2]) return true;
        if (r + 2 < 8 && t[r][c] == t[r + 1][c] && t[r][c] == t[r + 2][c]) return true;
      }
    }
    return false;
  }

  bool _hasMove() {
    final t = List.generate(8, (r) => List.generate(8, (c) => g[r][c]!.sp == 3 ? -1 - r * 8 - c : g[r][c]!.type));
    for (int r = 0; r < 8; r++) {
      for (int c = 0; c < 8; c++) {
        if (g[r][c]!.sp == 3) return true;
        for (final d in [const [0, 1], const [1, 0]]) {
          final r2 = r + d[0], c2 = c + d[1];
          if (r2 >= 8 || c2 >= 8) continue;
          final a = t[r][c];
          t[r][c] = t[r2][c2];
          t[r2][c2] = a;
          final ok = _anyRun(t);
          t[r2][c2] = t[r][c];
          t[r][c] = a;
          if (ok) return true;
        }
      }
    }
    return false;
  }

  Future<bool> _w(int ms) async {
    await Future.delayed(Duration(milliseconds: ms));
    return mounted;
  }

  void _exch(Piece a, Piece b) {
    final ar = a.r, ac = a.c;
    a.r = b.r;
    a.c = b.c;
    b.r = ar;
    b.c = ac;
    g[a.r][a.c] = a;
    g[b.r][b.c] = b;
  }

  Future<void> _swap(Piece a, Piece b) async {
    if (busy || result != 0) return;
    busy = true;
    sel = null;
    HapticFeedback.selectionClick();
    Sfx.play('swap', vol: .7);
    _exch(a, b);
    setState(() {});
    if (!await _w(190)) return;
    if (_runs().isEmpty && a.sp != 3 && b.sp != 3) {
      _exch(a, b);
      Sfx.play('bad', vol: .6);
      final k = stage.currentState;
      if (widget.p == 0 && widget.l < 5) {
        k?.react(['point'], 2.4, say: 'ما صارت! جرّب مكان ثاني 🤔');
      } else {
        k?.say('جرّب مكان ثاني 🤔');
      }
      setState(() {});
      if (!await _w(190)) return;
      busy = false;
      return;
    }
    moves--;
    final force = <int>{};
    if (a.sp == 3) {
      a.tgt = b.type;
      force.add(a.r * 8 + a.c);
    }
    if (b.sp == 3) {
      b.tgt = a.type;
      force.add(b.r * 8 + b.c);
    }
    setState(() {});
    await _resolve(a, b, force);
    if (!mounted) return;
    _finish();
  }

  Future<void> _resolve(Piece? a, Piece? b, Set<int> force) async {
    combo = 0;
    while (true) {
      final runs = _runs();
      if (runs.isEmpty && force.isEmpty) break;
      combo++;
      final clear = <int>{...force};
      force = {};
      final make = <int, List<int>>{};
      bool big = false;
      bool boomed = false;
      for (final run in runs) {
        clear.addAll(run);
        if (run.length >= 4) {
          big = true;
          int cell = run[run.length ~/ 2];
          for (final p in [a, b]) {
            if (p != null && run.contains(p.r * 8 + p.c)) cell = p.r * 8 + p.c;
          }
          final horiz = run[0] ~/ 8 == run[1] ~/ 8;
          make[cell] = [run.length >= 5 ? 3 : (horiz ? 1 : 2), g[cell ~/ 8][cell % 8]!.type];
        }
      }
      a = null;
      b = null;
      final q = clear.toList();
      for (int i = 0; i < q.length; i++) {
        final p = g[q[i] ~/ 8][q[i] % 8];
        if (p == null || p.sp == 0) continue;
        boomed = true;
        final ex = <int>[];
        if (p.sp == 1) {
          for (int x = 0; x < 8; x++) {
            ex.add(p.r * 8 + x);
          }
        } else if (p.sp == 2) {
          for (int y = 0; y < 8; y++) {
            ex.add(y * 8 + p.c);
          }
        } else {
          final tt = p.tgt >= 0 ? p.tgt : p.type;
          for (int r = 0; r < 8; r++) {
            for (int c = 0; c < 8; c++) {
              if (g[r][c]?.type == tt) ex.add(r * 8 + c);
            }
          }
          big = true;
        }
        for (final e in ex) {
          if (clear.add(e)) q.add(e);
        }
      }
      sparks.clear();
      sparkGen++;
      for (final cell in clear) {
        final p = g[cell ~/ 8][cell % 8];
        if (p == null) continue;
        if (goals.containsKey(p.type) && goals[p.type]! > 0) goals[p.type] = goals[p.type]! - 1;
        p.dead = true;
        g[p.r][p.c] = null;
        if (sparks.length < 100) {
          for (int s = 0; s < 3; s++) {
            final ang = rnd.nextDouble() * 2 * m.pi;
            sparks.add(Spark(p.c + .5, p.r + .5, m.cos(ang), m.sin(ang), s == 0 ? Colors.white : (s == 1 ? gold : pColors[p.type])));
          }
        }
      }
      make.forEach((cell, v) {
        final np = Piece(nid++, v[1], cell ~/ 8, cell % 8, v[0]);
        g[np.r][np.c] = np;
        all.add(np);
      });
      Sfx.play('pop${m.min(combo, 5)}');
      if (make.isNotEmpty) Sfx.play('power', vol: .7);
      if (boomed) Sfx.play('boom', vol: .8);
      if (combo >= 3) Sfx.play('combo', vol: .7);
      if (combo >= 2 || big) {
        _cheer(cheers[rnd.nextInt(cheers.length)], big: combo >= 3 || big, lvl: combo);
      }
      HapticFeedback.lightImpact();
      setState(() {});
      if (!await _w(300)) return;
      await _gravity();
      if (!mounted) return;
      all.removeWhere((p) => p.dead);
    }
  }

  Future<void> _gravity() async {
    final k = lv.types;
    final fix = <Piece>[];
    for (int c = 0; c < 8; c++) {
      int w = 7;
      for (int r = 7; r >= 0; r--) {
        final p = g[r][c];
        if (p != null) {
          g[r][c] = null;
          g[w][c] = p;
          p.r = w;
          w--;
        }
      }
      final n = w + 1;
      for (int r = 0; r <= w; r++) {
        final p = Piece(nid++, rnd.nextInt(k), r - n, c);
        p.tr = r;
        g[r][c] = p;
        all.add(p);
        fix.add(p);
      }
    }
    setState(() {});
    if (!await _w(40)) return;
    for (final p in fix) {
      p.r = p.tr;
    }
    setState(() {});
    await _w(340);
  }

  void _finish() {
    if (goals.values.every((v) => v <= 0)) {
      _win();
    } else if (moves <= 0) {
      _lose();
    } else {
      if (!_hasMove()) _reshuffle();
      if (moves <= 3) stage.currentState?.say('باقي $moves حركات، ركّز! 💪');
      busy = false;
      setState(() {});
    }
  }

  void _reshuffle() {
    stage.currentState?.say('خلطتها إلك 🔀');
    do {
      for (final row in g) {
        for (final p in row) {
          if (p != null) p.type = rnd.nextInt(lv.types);
        }
      }
    } while (_runs().isNotEmpty || !_hasMove());
  }

  void _cheer(String text, {bool big = false, int lvl = 1}) {
    pop = text;
    popKey++;
    if (big) shake.forward(from: 0);
    final k = stage.currentState;
    if (k == null) return;
    if (big || lvl >= 3) {
      k.react(['jump', 'cheer'], 1.7, say: text, ms: 420);
    } else if (text == cheers[1]) {
      k.react(['thumb'], 1.4, say: text);
    } else {
      k.react(['clap1', 'clap2'], 1.3, say: text, ms: 200);
    }
  }

  void _win() {
    final r = moves / lv.moves;
    stars = r >= .4 ? 3 : (r >= .2 ? 2 : 1);
    final gi = widget.p * 15 + widget.l;
    if (Store.stars[gi] < stars) Store.stars[gi] = stars;
    Store.save();
    unawaited(Cloud.save(Store.done, Store.total));
    result = 1;
    stage.currentState?.freeze();
    rain.repeat();
    Sfx.play('win');
    for (int i = 0; i < stars; i++) {
      Future.delayed(Duration(milliseconds: 700 + i * 380), () {
        if (mounted) Sfx.play('star');
      });
    }
    setState(() {});
  }

  void _lose() {
    Store.loseLife();
    result = 2;
    stage.currentState?.freeze();
    Sfx.play('lose');
    setState(() {});
  }

  // ---- input
  int _cellOf(Offset o, double cs) => (o.dy ~/ cs).clamp(0, 7) * 8 + (o.dx ~/ cs).clamp(0, 7);

  void _tap(Offset o, double cs) {
    stage.currentState?.poke();
    if (busy || result != 0) return;
    final cell = _cellOf(o, cs);
    final p = g[cell ~/ 8][cell % 8];
    if (p == null) return;
    final s = sel;
    if (s != null && (s.r - p.r).abs() + (s.c - p.c).abs() == 1) {
      _swap(s, p);
    } else {
      Sfx.play('select', vol: .6);
      setState(() => sel = p);
    }
  }

  void _pan(Offset o, double cs) {
    if (busy || result != 0 || panDone || panStart == null) return;
    final d = o - panStart!;
    if (d.distance < cs * .35) return;
    panDone = true;
    stage.currentState?.poke();
    final cell = _cellOf(panStart!, cs);
    final p = g[cell ~/ 8][cell % 8];
    if (p == null) return;
    int r2 = p.r, c2 = p.c;
    if (d.dx.abs() > d.dy.abs()) {
      c2 += d.dx > 0 ? 1 : -1;
    } else {
      r2 += d.dy > 0 ? 1 : -1;
    }
    if (r2 < 0 || r2 > 7 || c2 < 0 || c2 > 7) return;
    final q = g[r2][c2];
    if (q != null) _swap(p, q);
  }

  // ---- ui
  @override
  Widget build(BuildContext context) {
    final col = provColors[widget.p % provColors.length];
    final gi = widget.p * 15 + widget.l;
    final w = MediaQuery.of(context).size.width - 20;
    return Scaffold(
      body: Stack(children: [
        Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [navy, _lit(col, .3), _lit(col, .22)])))),
        Positioned.fill(child: AnimatedBuilder(animation: bg, builder: (c, _) => CustomPaint(painter: DecoPainter(bg.value, col)))),
        SafeArea(
          child: Column(children: [
            SizedBox(height: 18, width: double.infinity, child: CustomPaint(painter: IshtarBand())),
            _topBar(),
            _goalBar(),
            Center(child: _board(w)),
            Expanded(child: _bottom()),
          ]),
        ),
        if (result == 1) _winOverlay(gi),
        if (result == 2) _loseOverlay(),
      ]),
    );
  }

  Widget _topBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 2, 10, 0),
      child: Row(children: [
        IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: () {
              Sfx.play('click');
              Navigator.pop(context);
            },
            icon: const Icon(Icons.arrow_back, size: 26)),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text('${Store.provs[widget.p].name} - ${widget.l + 1}${lv.boss ? ' 👑' : ''}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: gold)),
          ),
        ),
        SoundBtn(
            on: Store.musicOn,
            onIcon: Icons.music_note,
            offIcon: Icons.music_off,
            onTap: () {
              Sfx.toggleMusic();
              setState(() {});
            }),
        SoundBtn(
            on: Store.sfxOn,
            onIcon: Icons.volume_up,
            offIcon: Icons.volume_off,
            onTap: () {
              Sfx.toggleSfx();
              setState(() {});
            }),
        const SizedBox(width: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFFFFD66B), goldDeep]), borderRadius: BorderRadius.circular(20), boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 4, offset: Offset(0, 2))]),
          child: Text('الحركات $moves', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF3B2300))),
        ),
      ]),
    );
  }

  Widget _goalBar() {
    final tot = goal0.values.fold(0, (a, b) => a + b);
    final left = goals.values.fold(0, (a, b) => a + (b > 0 ? b : 0));
    final prog = tot == 0 ? 1.0 : (tot - left) / tot;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
        decoration: BoxDecoration(color: al(Colors.black, .4), borderRadius: BorderRadius.circular(18), border: Border.all(color: al(gold, .8), width: 2)),
        child: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            const Text('🎯 الهدف', style: TextStyle(fontSize: 17, color: gold, fontWeight: FontWeight.bold)),
            for (final e in goals.entries)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: e.value > 0 ? al(Colors.white, .1) : al(const Color(0xFF2EBD59), .3),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: e.value > 0 ? al(gold, .5) : const Color(0xFF2EBD59), width: 1.5),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  PieceView(e.key, 34),
                  const SizedBox(width: 6),
                  Text(e.value > 0 ? '${e.value}' : '✅', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
                ]),
              ),
          ]),
          const SizedBox(height: 6),
          ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: prog, minHeight: 10, backgroundColor: Colors.black45, color: gold)),
        ]),
      ),
    );
  }

  Widget _board(double w) {
    final cs = (w - 28) / 8;
    final side = cs * 8;
    return AnimatedBuilder(
      animation: shake,
      builder: (c, child) => Transform.translate(offset: Offset(m.sin(shake.value * 34) * 7 * (1 - shake.value), 0), child: child),
      child: Stack(children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [goldLight, goldDeep, goldLight, goldDeep]),
            borderRadius: BorderRadius.circular(26),
            boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 14, offset: Offset(0, 6))],
          ),
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(color: const Color(0xFF0E1D3D), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFF7A4B00), width: 2)),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                width: side,
                height: side,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (d) => _tap(d.localPosition, cs),
                  onPanStart: (d) {
                    panStart = d.localPosition;
                    panDone = false;
                  },
                  onPanUpdate: (d) => _pan(d.localPosition, cs),
                  child: Stack(children: [
                    Positioned.fill(child: CustomPaint(painter: GridPainter())),
                    for (final p in all) _pieceW(p, cs),
                    if (sel != null && !sel!.dead)
                      Positioned(left: sel!.c * cs, top: sel!.r * cs, width: cs, height: cs, child: IgnorePointer(child: Container(margin: const EdgeInsets.all(1), decoration: BoxDecoration(borderRadius: BorderRadius.circular(cs * .3), border: Border.all(color: Colors.white, width: 3))))),
                    for (final s in sparks) _sparkW(s, cs),
                    if (pop.isNotEmpty) _popW(),
                  ]),
                ),
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(animation: bg, builder: (c, _) => CustomPaint(painter: FrameShinePainter((bg.value * 4) % 1, 26, 10))),
          ),
        ),
      ]),
    );
  }

  Widget _pieceW(Piece p, double cs) {
    return AnimatedPositioned(
      key: ValueKey(p.id),
      duration: Duration(milliseconds: p.dead ? 1 : 280),
      curve: Curves.easeOutCubic,
      left: p.c * cs,
      top: p.r * cs,
      width: cs,
      height: cs,
      child: AnimatedScale(
        scale: p.dead ? 0.0 : 1.0,
        duration: const Duration(milliseconds: 230),
        curve: Curves.easeIn,
        child: AnimatedOpacity(
          opacity: p.dead ? 0.0 : 1.0,
          duration: const Duration(milliseconds: 230),
          child: Padding(padding: const EdgeInsets.all(3), child: PieceView(p.type, cs - 6, sp: p.sp)),
        ),
      ),
    );
  }

  Widget _sparkW(Spark s, double cs) {
    return Positioned.fill(
      key: ValueKey('${sparkGen}_${s.x}_${s.y}_${s.dx}'),
      child: IgnorePointer(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 650),
          builder: (c, t, _) => CustomPaint(painter: _SparkPainter(s, t, cs)),
        ),
      ),
    );
  }

  Widget _popW() {
    return Positioned.fill(
      child: IgnorePointer(
        child: Center(
          child: TweenAnimationBuilder<double>(
            key: ValueKey(popKey),
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 1000),
            builder: (c, t, _) => Opacity(
              opacity: t < .65 ? 1 : ((1 - t) / .35).clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(0, -50 * t),
                child: Transform.scale(
                  scale: Curves.elasticOut.transform((t * 1.6).clamp(0.0, 1.0)) * 1.2,
                  child: Text(pop, style: const TextStyle(fontSize: 46, fontWeight: FontWeight.w900, color: gold, shadows: [Shadow(color: Colors.black, blurRadius: 8, offset: Offset(2, 3)), Shadow(color: Color(0xFFB45309), blurRadius: 18)])),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _bottom() {
    return LayoutBuilder(builder: (c, box) {
      final h = box.maxHeight.clamp(90.0, 300.0);
      return Padding(
        padding: const EdgeInsets.only(top: 2),
        child: KnoshStage(key: stage, height: h, province: widget.p),
      );
    });
  }

  Widget _winOverlay(int gi) {
    return Positioned.fill(
      child: Container(
        color: al(Colors.black, .74),
        child: Stack(children: [
          Positioned.fill(child: AnimatedBuilder(animation: rain, builder: (c, _) => CustomPaint(painter: CoinRain(rain.value)))),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const WavingFlag(w: 76),
                  const Text('عاش يا بطل! 🎉', style: TextStyle(fontSize: 36, fontWeight: FontWeight.w900, color: gold)),
                  const SizedBox(height: 6),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    for (int i = 0; i < 3; i++)
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: 1),
                        duration: Duration(milliseconds: 500 + i * 350),
                        curve: Curves.elasticOut,
                        builder: (c, t, _) => Transform.scale(
                          scale: t,
                          child: Opacity(opacity: i < stars ? 1.0 : .25, child: const Text('⭐', style: TextStyle(fontSize: 58, shadows: [Shadow(color: Colors.black, blurRadius: 6)]))),
                        ),
                      ),
                  ]),
                  const SizedBox(height: 4),
                  const PoseLoop(names: ['jump', 'cheer', 'clap1', 'clap2', 'clap1', 'clap2'], ms: [520, 640, 230, 230, 230, 230], h: 230, bounce: true),
                  const SizedBox(height: 10),
                  Wrap(spacing: 10, runSpacing: 8, alignment: WrapAlignment.center, children: [
                    if (gi + 1 < 285) _btn('التالي ▶', () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => GameScreen(p: (gi + 1) ~/ 15, l: (gi + 1) % 15)))),
                    _btn('إعادة', () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => GameScreen(p: widget.p, l: widget.l)))),
                    _btn('الخريطة', () => Navigator.pop(context)),
                  ]),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _loseOverlay() {
    return Positioned.fill(
      child: Container(
        color: al(Colors.black, .76),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('خلصت الحركات 😔', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, color: gold)),
                const SizedBox(height: 6),
                Text('باقي لك ${Store.lives} ❤️', style: const TextStyle(fontSize: 22)),
                const SizedBox(height: 4),
                const PoseLoop(names: ['sad'], ms: [1000], h: 250, sway: .025),
                const SizedBox(height: 10),
                Wrap(spacing: 10, children: [
                  _btn('عيد المحاولة', () {
                    if (Store.lives <= 0) {
                      Navigator.pop(context);
                      return;
                    }
                    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => GameScreen(p: widget.p, l: widget.l)));
                  }),
                  _btn('الخريطة', () => Navigator.pop(context)),
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _btn(String t, VoidCallback f) {
    return ElevatedButton(
      onPressed: () {
        Sfx.play('click');
        f();
      },
      style: ElevatedButton.styleFrom(backgroundColor: gold, foregroundColor: const Color(0xFF3B2300), padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)), elevation: 6),
      child: Text(t, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
    );
  }
}

class _SparkPainter extends CustomPainter {
  final Spark s;
  final double t;
  final double cs;
  _SparkPainter(this.s, this.t, this.cs);
  @override
  void paint(Canvas canvas, Size size) {
    final dist = cs * 1.1 * Curves.easeOut.transform(t);
    final o = Offset(s.x * cs + s.dx * dist, s.y * cs + s.dy * dist + 10 * t * t * cs / 10);
    canvas.drawCircle(o, (1 - t) * 6 + 1, Paint()..color = al(s.col, (1 - t).clamp(0.0, 1.0)));
  }

  @override
  bool shouldRepaint(_SparkPainter o) => o.t != t;
}
