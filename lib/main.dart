import 'dart:async';
import 'dart:convert';
import 'dart:math' as m;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'cloud.dart';

const gold = Color(0xFFF6B93B);
const goldDeep = Color(0xFFC98A12);
const navy = Color(0xFF12254A);
const babyl = Color(0xFF1C3F7A);
final rnd = m.Random();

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
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await Store.init();
  unawaited(Cloud.init());
  runApp(const KunuzApp());
}

class KunuzApp extends StatelessWidget {
  const KunuzApp({super.key});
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
          ..color = Colors.white.withOpacity(.55));
    canvas.drawOval(Rect.fromLTWH(size.width * .2, size.height * .1, size.width * .38, size.height * .2), Paint()..color = Colors.white.withOpacity(.35));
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
          decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: gold.withOpacity(.9), blurRadius: 14, spreadRadius: 2)]), child: core);
    }
    return core;
  }
}

// ---------------------------------------------------------------- decoration
class DecoPainter extends CustomPainter {
  final double t;
  final Color c;
  DecoPainter(this.t, this.c);
  @override
  void paint(Canvas canvas, Size s) {
    // islamic star pattern
    final sp = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = Colors.white.withOpacity(.07);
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
    // arches on top
    final ap = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = gold.withOpacity(.25);
    final aw = s.width / 5;
    for (int i = 0; i < 5; i++) {
      canvas.drawArc(Rect.fromLTWH(i * aw + 6, -aw * .55, aw - 12, aw * 1.1), 0, m.pi, false, ap);
    }
    // palms
    _palm(canvas, Offset(14, s.height), 190, 1, t);
    _palm(canvas, Offset(s.width - 14, s.height), 150, -1, t + .3);
    // floating gold dust
    final dp = Paint();
    for (int i = 0; i < 26; i++) {
      final seed = (i * 0.6180339) % 1;
      final y = (1 - ((t * (.5 + seed * .7) + seed * 3) % 1)) * s.height;
      final x = (seed * s.width + 18 * m.sin(t * 6.28 + i)) % s.width;
      dp.color = gold.withOpacity(.25 + .45 * ((i % 4) / 4));
      canvas.drawCircle(Offset(x, y), 1.5 + (i % 3), dp);
    }
  }

  void _palm(Canvas canvas, Offset base, double h, int dir, double t) {
    final dark = Paint()
      ..color = Colors.black.withOpacity(.32)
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
      ..color = Colors.black.withOpacity(.32)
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

class RugPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final r = RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(10));
    canvas.drawRRect(r, Paint()..color = const Color(0xFF8B1E2D));
    canvas.drawRRect(r.deflate(4), Paint()..style = PaintingStyle.stroke..strokeWidth = 3..color = gold);
    canvas.drawRRect(r.deflate(11), Paint()..style = PaintingStyle.stroke..strokeWidth = 1.5..color = gold.withOpacity(.6));
    final dp = Paint()..color = gold.withOpacity(.55);
    for (double x = 22; x < s.width - 12; x += 26) {
      final c = Offset(x, s.height / 2);
      canvas.drawPath(Path()..moveTo(c.dx, c.dy - 7)..lineTo(c.dx + 7, c.dy)..lineTo(c.dx, c.dy + 7)..lineTo(c.dx - 7, c.dy)..close(), dp);
    }
    final fp = Paint()..color = const Color(0xFFEFD9A0)..strokeWidth = 2;
    for (double x = 4; x < s.width; x += 6) {
      canvas.drawLine(Offset(x, 0), Offset(x, -7), fp);
      canvas.drawLine(Offset(x, s.height), Offset(x, s.height + 7), fp);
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
    canvas.drawPath(glass, Paint()..color = const Color(0xFFB5380F).withOpacity(.92));
    canvas.drawPath(glass, Paint()..style = PaintingStyle.stroke..strokeWidth = 2.5..color = Colors.white.withOpacity(.8));
    canvas.drawRect(Rect.fromLTWH(w * .16, h * .34, w * .68, h * .06), Paint()..color = Colors.white.withOpacity(.85));
    final st = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < 3; i++) {
      final ph = (t * 2 + i * .33) % 1;
      st.color = Colors.white.withOpacity((1 - ph) * .6);
      final x = w * (.32 + i * .18);
      final y0 = h * .3 - ph * h * .28;
      canvas.drawPath(
          Path()
            ..moveTo(x, y0)
            ..cubicTo(x - 6, y0 - 8, x + 6, y0 - 14, x, y0 - 22),
          st);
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
        p.color = Colors.white.withOpacity((r + c) % 2 == 0 ? .07 : .02);
        canvas.drawRect(Rect.fromLTWH(c * cs, r * cs, cs, cs), p);
      }
    }
  }

  @override
  bool shouldRepaint(GridPainter o) => false;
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

// ---------------------------------------------------------------- home
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeState();
}

class _HomeState extends State<HomeScreen> {
  Timer? tm;
  @override
  void initState() {
    super.initState();
    tm = Timer.periodic(const Duration(seconds: 15), (_) {
      Store.tick();
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    tm?.cancel();
    super.dispose();
  }

  void _msg(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t, style: const TextStyle(fontSize: 16)), duration: const Duration(seconds: 2)));

  void _gift() {
    final d = DateTime.now();
    final key = '${d.year}-${d.month}-${d.day}';
    if (Store.sp.getString('gift') == key) {
      _msg('استلمت هديتك اليوم، ارجع باجر 🎁');
      return;
    }
    Store.sp.setString('gift', key);
    Store.addLife();
    unawaited(Cloud.gift());
    setState(() {});
    _msg('عاش! حصلت حياة إضافية ❤️');
  }

  void _play(int p, int l) {
    final g = p * 15 + l;
    if (!Store.unlocked(g)) {
      _msg('خلّص المرحلة السابقة أول 🔒');
      return;
    }
    Store.tick();
    if (Store.lives <= 0) {
      _msg('خلصت الحيوات! خذ الهدية 🎁 أو انتظر شوية');
      return;
    }
    Navigator.push(context, MaterialPageRoute(builder: (_) => GameScreen(p: p, l: l))).then((_) => setState(() {}));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 6),
            child: Row(children: [
              CircleAvatar(radius: 28, backgroundColor: gold, child: CircleAvatar(radius: 25, backgroundColor: const Color(0xFFFBE7B5), backgroundImage: const AssetImage('assets/knosh_face.png'))),
              const SizedBox(width: 10),
              const Expanded(child: Text('كنوز العراق', style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold, color: gold))),
              Text('${Store.lives}', style: const TextStyle(fontSize: 22)),
              const Text(' ❤️ ', style: TextStyle(fontSize: 24)),
              IconButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LeaderScreen())), icon: const Text('🏆', style: TextStyle(fontSize: 30))),
              IconButton(onPressed: _gift, icon: const Text('🎁', style: TextStyle(fontSize: 30))),
            ]),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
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
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Image.asset('assets/knosh_wave.png', height: 130),
        const SizedBox(width: 8),
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: const Color(0xFFFFF3D6), borderRadius: BorderRadius.circular(18)),
            child: const Text('هلا بيك يا بطل! أني كنوش، يلا نلم كنوز العراق محافظة محافظة 💛', style: TextStyle(color: Colors.black87, fontSize: 17, fontWeight: FontWeight.w600)),
          ),
        ),
      ]),
    );
  }

  Widget _provCard(int p) {
    final prov = Store.provs[p];
    final col = provColors[p % provColors.length];
    int done = 0;
    for (int l = 0; l < 15; l++) {
      if (Store.stars[p * 15 + l] > 0) done++;
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [col, navy]),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: gold, width: 3),
        boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 8, offset: Offset(0, 4))],
      ),
      child: Column(children: [
        Row(children: [
          Text(prov.name, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: gold)),
          const Spacer(),
          Text('$done/15 ', style: const TextStyle(fontSize: 20)),
          const Text('🎁', style: TextStyle(fontSize: 22)),
        ]),
        const SizedBox(height: 6),
        ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: done / 15, minHeight: 12, backgroundColor: Colors.black38, color: gold)),
        const SizedBox(height: 10),
        for (int row = 0; row < 3; row++)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [for (int k = 0; k < 5; k++) _node(p, row * 5 + k)]),
          ),
      ]),
    );
  }

  Widget _node(int p, int l) {
    final g = p * 15 + l;
    final un = Store.unlocked(g);
    final st = Store.stars[g];
    final cur = un && st == 0;
    final boss = Store.provs[p].levels[l].boss;
    return Transform.translate(
      offset: Offset(0, 9 * m.sin(l * 1.3)),
      child: GestureDetector(
        onTap: () => _play(p, l),
        child: SizedBox(
          width: 58,
          height: 74,
          child: Column(children: [
            Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
              Container(
                width: 52,
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: un
                      ? LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: boss ? const [Color(0xFFFF8A65), Color(0xFFC2410C)] : const [Color(0xFFFFE08A), goldDeep])
                      : const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF9E9E9E), Color(0xFF5E5E5E)]),
                  border: cur ? Border.all(color: Colors.white, width: 4) : null,
                  boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 4, offset: Offset(0, 3))],
                ),
                child: un ? Text('${l + 1}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF3B2300))) : const Text('🔒', style: TextStyle(fontSize: 22)),
              ),
              if (boss) const Positioned(top: -14, child: Text('👑', style: TextStyle(fontSize: 20))),
            ]),
            if (st > 0) Text('⭐' * st, style: const TextStyle(fontSize: 11)),
          ]),
        ),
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
                decoration: BoxDecoration(color: i == 0 ? goldDeep : babyl, borderRadius: BorderRadius.circular(16), border: Border.all(color: gold.withOpacity(.6))),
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
  Piece? sel;
  String bubble = 'يلا نبدي!', pop = '', mood = 'wave';
  Timer? moodT, jumpT;
  Offset? panStart;
  bool panDone = false;

  late final AnimationController bg = AnimationController(vsync: this, duration: const Duration(seconds: 14))..repeat();
  late final AnimationController breathe = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..repeat(reverse: true);
  late final AnimationController jump = AnimationController(vsync: this, duration: const Duration(milliseconds: 650));
  late final AnimationController wv = AnimationController(vsync: this, duration: const Duration(milliseconds: 700))..repeat();
  late final AnimationController shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 450));
  late final AnimationController rain = AnimationController(vsync: this, duration: const Duration(seconds: 4))..repeat();

  @override
  void initState() {
    super.initState();
    lv = Store.provs[widget.p].levels[widget.l];
    goals = {...lv.goals};
    goal0 = {...lv.goals};
    moves = lv.moves;
    _fresh();
    jump.forward(from: 0);
    moodT = Timer(const Duration(milliseconds: 2200), () {
      if (mounted) setState(() => mood = 'idle');
    });
  }

  @override
  void dispose() {
    moodT?.cancel();
    jumpT?.cancel();
    for (final c in [bg, breathe, jump, wv, shake, rain]) {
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
    _exch(a, b);
    setState(() {});
    if (!await _w(190)) return;
    if (_runs().isEmpty && a.sp != 3 && b.sp != 3) {
      _exch(a, b);
      bubble = 'جرّب مكان ثاني 🤔';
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
      if (combo >= 2 || big) {
        _cheer(cheers[rnd.nextInt(cheers.length)], big: combo >= 3 || big);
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
      if (moves <= 3) bubble = 'باقي $moves حركات، ركّز! 💪';
      busy = false;
      setState(() {});
    }
  }

  void _reshuffle() {
    bubble = 'خلطتها إلك 🔀';
    do {
      for (final row in g) {
        for (final p in row) {
          if (p != null) p.type = rnd.nextInt(lv.types);
        }
      }
    } while (_runs().isNotEmpty || !_hasMove());
  }

  void _cheer(String text, {bool big = false}) {
    pop = text;
    popKey++;
    bubble = text;
    mood = 'wave';
    jump.forward(from: 0);
    if (big) shake.forward(from: 0);
    moodT?.cancel();
    moodT = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => mood = 'idle');
    });
  }

  void _win() {
    final r = moves / lv.moves;
    stars = r >= .4 ? 3 : (r >= .2 ? 2 : 1);
    final gi = widget.p * 15 + widget.l;
    if (Store.stars[gi] < stars) Store.stars[gi] = stars;
    Store.save();
    unawaited(Cloud.save(Store.done, Store.total));
    result = 1;
    mood = 'wave';
    moodT?.cancel();
    bubble = 'عاش يا بطل! 🎉';
    jumpT = Timer.periodic(const Duration(milliseconds: 1000), (_) {
      if (mounted) jump.forward(from: 0);
    });
    setState(() {});
  }

  void _lose() {
    Store.loseLife();
    result = 2;
    mood = 'sad';
    moodT?.cancel();
    bubble = 'ما يخالف، عيد المحاولة 💛';
    setState(() {});
  }

  // ---- input
  int _cellOf(Offset o, double cs) => (o.dy ~/ cs).clamp(0, 7) * 8 + (o.dx ~/ cs).clamp(0, 7);

  void _tap(Offset o, double cs) {
    if (busy || result != 0) return;
    final cell = _cellOf(o, cs);
    final p = g[cell ~/ 8][cell % 8];
    if (p == null) return;
    final s = sel;
    if (s != null && (s.r - p.r).abs() + (s.c - p.c).abs() == 1) {
      _swap(s, p);
    } else {
      setState(() => sel = p);
    }
  }

  void _pan(Offset o, double cs) {
    if (busy || result != 0 || panDone || panStart == null) return;
    final d = o - panStart!;
    if (d.distance < cs * .35) return;
    panDone = true;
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
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 2, 12, 0),
              child: Row(children: [
                IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back, size: 28)),
                Text('${Store.provs[widget.p].name} - ${widget.l + 1}${lv.boss ? ' 👑' : ''}', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: gold)),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFFFFD66B), goldDeep]), borderRadius: BorderRadius.circular(22), boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 4, offset: Offset(0, 2))]),
                  child: Text('الحركات $moves', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF3B2300))),
                ),
              ]),
            ),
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

  Widget _goalBar() {
    final tot = goal0.values.fold(0, (a, b) => a + b);
    final left = goals.values.fold(0, (a, b) => a + (b > 0 ? b : 0));
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
        decoration: BoxDecoration(color: Colors.black.withOpacity(.35), borderRadius: BorderRadius.circular(18), border: Border.all(color: gold.withOpacity(.7), width: 2)),
        child: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            const Text('الهدف', style: TextStyle(fontSize: 16, color: gold, fontWeight: FontWeight.bold)),
            for (final e in goals.entries)
              Row(children: [
                PieceView(e.key, 34),
                const SizedBox(width: 6),
                Text(e.value > 0 ? '${e.value}' : '✅', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
              ]),
          ]),
          const SizedBox(height: 6),
          ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: tot == 0 ? 1 : (tot - left) / tot, minHeight: 10, backgroundColor: Colors.black45, color: gold)),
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
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFFE08A), goldDeep, Color(0xFFFFE08A)]),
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
      final h = box.maxHeight;
      final kh = (h * .97).clamp(80.0, 260.0);
      return Stack(clipBehavior: Clip.none, children: [
        Positioned(left: 14, right: 14, bottom: 10, height: (h * .2).clamp(26.0, 44.0), child: CustomPaint(painter: RugPainter())),
        Positioned(right: 36, bottom: 14, width: 62, height: 74, child: AnimatedBuilder(animation: bg, builder: (c, _) => CustomPaint(painter: TeaPainter(bg.value * 14 % 1)))),
        Positioned(left: 22, bottom: 16, child: _knosh(kh - 16)),
        Positioned(left: 22 + (kh - 16) * .8, top: 4, right: 110, child: _bubbleW()),
      ]);
    });
  }

  Widget _bubbleW() {
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        child: Container(
          key: ValueKey(bubble),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(color: const Color(0xFFFFF3D6), borderRadius: BorderRadius.circular(18), border: Border.all(color: gold, width: 2), boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 6)]),
          child: Text(bubble, style: const TextStyle(color: Colors.black87, fontSize: 17, fontWeight: FontWeight.bold)),
        ),
      ),
    );
  }

  Widget _knosh(double h) {
    return AnimatedBuilder(
      animation: Listenable.merge([breathe, jump, wv]),
      builder: (c, _) {
        final waving = mood == 'wave';
        final sad = mood == 'sad';
        final img = (waving && wv.value > .5) ? 'assets/knosh_wave.png' : 'assets/knosh_idle.png';
        final dy = -34 * m.sin(jump.value * m.pi) + (sad ? 8 : 0);
        final sc = 1 + .02 * breathe.value;
        final rot = waving ? .05 * m.sin(wv.value * 2 * m.pi) : (sad ? .07 : 0.0);
        Widget im = Image.asset(img, height: h, gaplessPlayback: true);
        if (sad) im = ColorFiltered(colorFilter: ColorFilter.mode(Colors.blueGrey.withOpacity(.35), BlendMode.srcATop), child: im);
        return Transform.translate(
          offset: Offset(0, dy),
          child: Transform(alignment: Alignment.bottomCenter, transform: Matrix4.rotationZ(rot) * Matrix4.diagonal3Values(1, sc, 1), child: im),
        );
      },
    );
  }

  Widget _winOverlay(int gi) {
    return Positioned.fill(
      child: Container(
        color: Colors.black.withOpacity(.72),
        child: Stack(children: [
          Positioned.fill(child: AnimatedBuilder(animation: rain, builder: (c, _) => CustomPaint(painter: CoinRain(rain.value)))),
          SafeArea(
            child: Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('عاش يا بطل! 🎉', style: TextStyle(fontSize: 38, fontWeight: FontWeight.w900, color: gold)),
                const SizedBox(height: 10),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (int i = 0; i < 3; i++)
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: 1),
                      duration: Duration(milliseconds: 500 + i * 350),
                      curve: Curves.elasticOut,
                      builder: (c, t, _) => Transform.scale(scale: t, child: Text('⭐', style: TextStyle(fontSize: 62, color: i < stars ? null : Colors.grey, shadows: const [Shadow(color: Colors.black, blurRadius: 6)]))),
                    ),
                ]),
                const SizedBox(height: 4),
                SizedBox(height: 240, child: _knosh(240)),
                const SizedBox(height: 10),
                Wrap(spacing: 10, runSpacing: 8, alignment: WrapAlignment.center, children: [
                  if (gi + 1 < 285) _btn('التالي ▶', () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => GameScreen(p: (gi + 1) ~/ 15, l: (gi + 1) % 15)))),
                  _btn('إعادة', () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => GameScreen(p: widget.p, l: widget.l)))),
                  _btn('الخريطة', () => Navigator.pop(context)),
                ]),
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _loseOverlay() {
    return Positioned.fill(
      child: Container(
        color: Colors.black.withOpacity(.75),
        child: SafeArea(
          child: Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('خلصت الحركات 😔', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900, color: gold)),
              const SizedBox(height: 6),
              Text('باقي لك ${Store.lives} ❤️', style: const TextStyle(fontSize: 22)),
              SizedBox(height: 250, child: _knosh(250)),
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
    );
  }

  Widget _btn(String t, VoidCallback f) {
    return ElevatedButton(
      onPressed: f,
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
    canvas.drawCircle(o, (1 - t) * 6 + 1, Paint()..color = s.col.withOpacity((1 - t).clamp(0.0, 1.0)));
  }

  @override
  bool shouldRepaint(_SparkPainter o) => o.t != t;
}
