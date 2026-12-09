import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'cloud.dart';

const gold = Color(0xFFF5B83D), deep = Color(0xFF12264A), blue = Color(0xFF1E3A6B), cream = Color(0xFFFFF4D6);
const pieces = ['🍉', '🍪', '🍯', '🐟', '🍵', '🌴'];
const marks = ['', '↔', '↕', '☕'];
const cols = [
  [Color(0xFFFF7A7A), Color(0xFFB71C1C)],
  [Color(0xFFFFE08A), Color(0xFFD08A14)],
  [Color(0xFFFFB066), Color(0xFFA84F00)],
  [Color(0xFF7CCBFF), Color(0xFF0D47A1)],
  [Color(0xFFC9A074), Color(0xFF5D4030)],
  [Color(0xFF8DE89B), Color(0xFF1B6B2A)],
];
ShapeBorder shapeOf(int t) => switch (t) {
      0 => const CircleBorder(),
      1 => RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      2 => StarBorder.polygon(sides: 6, pointRounding: 0.35),
      3 => StarBorder.polygon(sides: 8, pointRounding: 0.5),
      4 => BeveledRectangleBorder(borderRadius: BorderRadius.circular(12)),
      _ => StarBorder.polygon(sides: 5, pointRounding: 0.3),
    };
Color provColor(int p) => HSVColor.fromAHSV(1, (30 + p * 41) % 360, 0.5, 0.55).toColor();

late SharedPreferences prefs;
List provinces = [];

int lives() {
  int l = prefs.getInt('lives') ?? 5, t = prefs.getInt('lt') ?? 0;
  if (l < 5) {
    int n = (DateTime.now().millisecondsSinceEpoch - t) ~/ 1800000;
    if (n > 0) {
      l = min(5, l + n);
      prefs.setInt('lives', l);
      prefs.setInt('lt', l >= 5 ? 0 : t + n * 1800000);
    }
  }
  return l;
}

void loseLife() {
  int l = lives();
  if (l == 5) prefs.setInt('lt', DateTime.now().millisecondsSinceEpoch);
  prefs.setInt('lives', max(0, l - 1));
}

int totalStars() {
  int t = 0;
  for (int i = 0; i < 285; i++) t += prefs.getInt('s$i') ?? 0;
  return t;
}

void syncUp() => saveProgress(prefs.getInt('done') ?? 0, totalStars(), prefs.getString('name'));

Future<void> syncDown() async {
  var p = await loadProgress();
  if (p != null && (p['levels_done'] as int) > (prefs.getInt('done') ?? 0)) prefs.setInt('done', p['levels_done']);
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  prefs = await SharedPreferences.getInstance();
  provinces = jsonDecode(await rootBundle.loadString('assets/levels.json'));
  await cloudInit();
  await syncDown();
  runApp(MaterialApp(
    title: 'كنوز العراق',
    debugShowCheckedModeBanner: false,
    builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
    home: const Home(),
  ));
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _H();
}

class _H extends State<Home> {
  Widget node(int p, int i, int done) {
    int g = p * 15 + i, st = prefs.getInt('s$g') ?? 0;
    bool open = g <= done, cur = g == done;
    return GestureDetector(
      onTap: !open
          ? null
          : () async {
              if (lives() == 0) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('خلصت حياتك، ارجع بعد شوية')));
                return;
              }
              await Navigator.push(context, MaterialPageRoute(builder: (_) => Game(lv: provinces[p]['levels'][i], idx: g, name: provinces[p]['name'])));
              setState(() {});
            },
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 52,
          height: 52,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: open ? const [Color(0xFFFFE08A), Color(0xFFD08A14)] : [Colors.grey.shade500, Colors.grey.shade700]),
            border: Border.all(color: cur ? Colors.white : Colors.black26, width: cur ? 4 : 2),
            boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 4, offset: Offset(0, 2))],
          ),
          child: Text(!open ? '🔒' : i == 14 ? '👑' : '${i + 1}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: deep)),
        ),
        Text(st > 0 ? '⭐' * st : ' ', style: const TextStyle(fontSize: 11)),
      ]),
    );
  }

  @override
  Widget build(BuildContext c) {
    int done = prefs.getInt('done') ?? 0;
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [deep, blue])),
        child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.all(10),
              child: Row(children: [
                const CircleAvatar(radius: 26, backgroundColor: gold, backgroundImage: AssetImage('assets/kunush.png')),
                const SizedBox(width: 10),
                const Expanded(child: Text('كنوز العراق', style: TextStyle(color: gold, fontSize: 26, fontWeight: FontWeight.w900))),
                Text('❤️ ${lives()}', style: const TextStyle(color: Colors.white, fontSize: 18)),
                IconButton(icon: const Text('🏆', style: TextStyle(fontSize: 24)), onPressed: () => Navigator.push(c, MaterialPageRoute(builder: (_) => const LeaderboardPage()))),
                IconButton(
                  icon: const Text('🎁', style: TextStyle(fontSize: 24)),
                  onPressed: () async {
                    var r = await claimGift();
                    if (r == 'life') {
                      prefs.setInt('lives', min(5, lives() + 1));
                      if (lives() >= 5) prefs.setInt('lt', 0);
                    }
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(r == 'life' ? 'عاش! جتك حياة هدية' : r == 'offline' ? 'ما كو اتصال بالسيرفر' : 'استلمت هديتك اليوم، ارجع باچر')));
                    setState(() {});
                  },
                ),
              ]),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: provinces.length,
                itemBuilder: (_, p) {
                  int inP = (done - p * 15).clamp(0, 15);
                  return Container(
                    margin: const EdgeInsets.fromLTRB(12, 6, 12, 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [provColor(p), deep]),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: gold, width: 3),
                    ),
                    child: Column(children: [
                      Row(children: [
                        Text(provinces[p]['name'], style: const TextStyle(color: gold, fontSize: 22, fontWeight: FontWeight.w900)),
                        const Spacer(),
                        Text('$inP/15 🎁', style: const TextStyle(color: Colors.white, fontSize: 16)),
                      ]),
                      const SizedBox(height: 6),
                      ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: inP / 15, minHeight: 10, color: gold, backgroundColor: Colors.black38)),
                      const SizedBox(height: 10),
                      for (int r = 0; r < 3; r++)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [for (int k = 0; k < 5; k++) node(p, r * 5 + (r.isOdd ? 4 - k : k), done)]),
                        ),
                    ]),
                  );
                },
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class Tile {
  static int _c = 0;
  final int id = _c++;
  int t, s = 0;
  bool dead = false, spawn = false;
  Tile(this.t);
}

class Game extends StatefulWidget {
  final Map lv;
  final int idx;
  final String name;
  const Game({super.key, required this.lv, required this.idx, required this.name});
  @override
  State<Game> createState() => _G();
}

class _G extends State<Game> {
  static const n = 8;
  final r = Random();
  late int k, moves;
  late List<List<Tile?>> g;
  late Map<int, int> need;
  Point<int>? sel;
  bool busy = false;
  String msg = 'يلا نبدي!';
  int combo = 0;

  @override
  void initState() {
    super.initState();
    k = widget.lv['types'];
    moves = widget.lv['moves'];
    need = {for (var e in (widget.lv['goals'] as Map).entries) int.parse(e.key): e.value as int};
    do {
      g = List.generate(n, (_) => List.generate(n, (_) => Tile(r.nextInt(k))));
    } while (findRuns().isNotEmpty);
  }

  int tp(int y, int x) {
    var q = g[y][x];
    return (q == null || q.dead) ? -1 : q.t;
  }

  List<Map> findRuns() {
    var res = <Map>[];
    for (int a = 0; a < n; a++) {
      for (int h = 0; h < 2; h++) {
        int v(int q) => h == 0 ? tp(a, q) : tp(q, a);
        int b = 0;
        while (b < n) {
          int c = b;
          while (c < n && v(c) == v(b) && v(b) >= 0) c++;
          if (c - b >= 3) res.add({'h': h == 0, 'cells': [for (int x = b; x < c; x++) h == 0 ? a * n + x : x * n + a]});
          b = max(c, b + 1);
        }
      }
    }
    return res;
  }

  Future<void> resolve(int? hint) async {
    combo = 0;
    while (true) {
      var rs = findRuns();
      if (rs.isEmpty) break;
      var clear = <int>{};
      var make = <int, int>{};
      for (var rn in rs) {
        var cells = rn['cells'] as List<int>;
        clear.addAll(cells);
        if (cells.length >= 4) {
          int at = (hint != null && cells.contains(hint)) ? hint : cells[cells.length ~/ 2];
          make[at] = cells.length >= 5 ? 3 : (rn['h'] ? 1 : 2);
        }
      }
      var q = clear.toList();
      for (int i = 0; i < q.length; i++) {
        int c = q[i], y = c ~/ n, x = c % n, sp = g[y][x]!.s;
        if (sp == 0 || make.containsKey(c)) continue;
        Iterable<int> ex = sp == 1
            ? [for (int j = 0; j < n; j++) y * n + j]
            : sp == 2
                ? [for (int j = 0; j < n; j++) j * n + x]
                : [for (int a = 0; a < n * n; a++) if (tp(a ~/ n, a % n) == g[y][x]!.t) a];
        for (var e in ex) {
          if (clear.add(e)) q.add(e);
        }
      }
      for (var c in clear) {
        var tl = g[c ~/ n][c % n]!;
        if (make.containsKey(c)) {
          tl.s = make[c]!;
          continue;
        }
        if ((need[tl.t] ?? 0) > 0) need[tl.t] = need[tl.t]! - 1;
        tl.dead = true;
      }
      combo++;
      msg = combo >= 3 ? 'كلّش حلو!' : combo == 2 ? 'عاش!' : msg;
      setState(() {});
      await Future.delayed(const Duration(milliseconds: 230));
      for (int x = 0; x < n; x++) {
        int w = n - 1;
        for (int y = n - 1; y >= 0; y--) {
          var tl = g[y][x];
          if (tl != null && !tl.dead) {
            g[w][x] = tl;
            w--;
          }
        }
        for (int y = w; y >= 0; y--) {
          g[y][x] = Tile(r.nextInt(k))..spawn = true;
        }
      }
      setState(() {});
      await Future.delayed(const Duration(milliseconds: 40));
      for (var row in g) {
        for (var tl in row) {
          tl!.spawn = false;
        }
      }
      setState(() {});
      await Future.delayed(const Duration(milliseconds: 320));
    }
  }

  void swap(int y1, int x1, int y2, int x2) {
    var a = g[y1][x1];
    g[y1][x1] = g[y2][x2];
    g[y2][x2] = a;
  }

  Future<void> trySwap(int y1, int x1, int y2, int x2) async {
    if (busy || moves <= 0 || y2 < 0 || x2 < 0 || y2 >= n || x2 >= n) return;
    busy = true;
    sel = null;
    swap(y1, x1, y2, x2);
    setState(() {});
    await Future.delayed(const Duration(milliseconds: 260));
    if (findRuns().isEmpty) {
      swap(y1, x1, y2, x2);
      msg = 'جرّب حركة ثانية';
      setState(() {});
    } else {
      moves--;
      await resolve(y2 * n + x2);
    }
    busy = false;
    check();
  }

  void tapCell(int y, int x) {
    if (busy) return;
    if (sel == null) {
      setState(() => sel = Point(x, y));
    } else if ((sel!.x - x).abs() + (sel!.y - y).abs() == 1) {
      trySwap(sel!.y, sel!.x, y, x);
    } else {
      setState(() => sel = Point(x, y));
    }
  }

  void check() {
    if (!mounted) return;
    if (need.values.every((v) => v <= 0)) {
      int st = moves >= 8 ? 3 : moves >= 4 ? 2 : 1;
      if (st > (prefs.getInt('s${widget.idx}') ?? 0)) prefs.setInt('s${widget.idx}', st);
      if ((prefs.getInt('done') ?? 0) <= widget.idx) prefs.setInt('done', widget.idx + 1);
      syncUp();
      dlg('عاشت ايدك! لكيت الكنز', '${'⭐' * st}', [btn('كمّل', () { Navigator.pop(context); Navigator.pop(context); })]);
    } else if (moves <= 0) {
      loseLife();
      dlg('خلصت الحركات!', 'تريد 5 حركات زيادة؟', [
        // TODO: اربط هنا إعلان AdMob المكافأة. حالياً تُمنح الحركات مباشرة للتجربة.
        btn('شاهد إعلان (+5 حركات)', () { Navigator.pop(context); setState(() => moves += 5); }),
        btn('خروج', () { Navigator.pop(context); Navigator.pop(context); }),
      ]);
    }
  }

  Widget btn(String t, VoidCallback f) => Padding(
        padding: const EdgeInsets.all(4),
        child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: gold, foregroundColor: deep), onPressed: f, child: Text(t, style: const TextStyle(fontWeight: FontWeight.bold))),
      );

  void dlg(String title, String sub, List<Widget> a) => showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => Dialog(
          backgroundColor: cream,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: const BorderSide(color: gold, width: 4)),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const CircleAvatar(radius: 44, backgroundColor: gold, backgroundImage: AssetImage('assets/kunush.png')),
              const SizedBox(height: 10),
              Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: deep)),
              Text(sub, style: const TextStyle(fontSize: 28)),
              const SizedBox(height: 8),
              ...a,
            ]),
          ),
        ),
      );

  Widget tileView(Tile t, double cs, bool on) => AnimatedScale(
        scale: t.dead ? 0 : (on ? 1.12 : 1),
        duration: const Duration(milliseconds: 200),
        child: Padding(
          padding: EdgeInsets.all(cs * 0.07),
          child: Container(
            decoration: ShapeDecoration(
              shape: shapeOf(t.t),
              gradient: RadialGradient(center: const Alignment(-0.3, -0.4), radius: 1.0, colors: cols[t.t]),
              shadows: [BoxShadow(color: t.s > 0 ? gold : Colors.black45, blurRadius: t.s > 0 ? 10 : 4, offset: const Offset(0, 2))],
            ),
            child: Stack(alignment: Alignment.center, children: [
              Text(pieces[t.t], style: TextStyle(fontSize: cs * 0.46)),
              if (t.s > 0) Positioned(bottom: 0, right: 0, child: CircleAvatar(radius: cs * 0.14, backgroundColor: gold, child: Text(marks[t.s], style: TextStyle(fontSize: cs * 0.18, color: deep, fontWeight: FontWeight.bold)))),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext c) {
    final w = MediaQuery.of(c).size.width - 32, cs = w / n;
    Point<int>? st;
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [deep, provColor(widget.idx ~/ 15)])),
        child: SafeArea(
          child: Column(children: [
            Row(children: [
              IconButton(icon: const Icon(Icons.arrow_forward, color: Colors.white), onPressed: () => Navigator.pop(c)),
              Expanded(child: Text('${widget.name} - ${widget.idx % 15 + 1}', style: const TextStyle(color: gold, fontSize: 20, fontWeight: FontWeight.w900))),
              Container(
                margin: const EdgeInsets.all(8),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(color: gold, borderRadius: BorderRadius.circular(20)),
                child: Text('الحركات $moves', style: const TextStyle(color: deep, fontSize: 18, fontWeight: FontWeight.w900)),
              ),
            ]),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(children: [
                const CircleAvatar(radius: 28, backgroundColor: gold, backgroundImage: AssetImage('assets/kunush.png')),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(color: cream, borderRadius: BorderRadius.circular(16)),
                  child: Text(msg, style: const TextStyle(color: deep, fontWeight: FontWeight.bold, fontSize: 16)),
                ),
                const Spacer(),
                for (var e in need.entries)
                  Container(
                    margin: const EdgeInsets.only(right: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: Colors.black38, borderRadius: BorderRadius.circular(14), border: Border.all(color: gold)),
                    child: Text('${pieces[e.key]} ${max(0, e.value)}', style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                  ),
              ]),
            ),
            const SizedBox(height: 14),
            Container(
              width: w + 16,
              height: w + 16,
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [blue, deep]),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: gold, width: 5),
                boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 14)],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: GestureDetector(
                  onTapDown: (d) => tapCell((d.localPosition.dy ~/ cs).clamp(0, n - 1), (d.localPosition.dx ~/ cs).clamp(0, n - 1)),
                  onPanStart: (d) => st = Point((d.localPosition.dx ~/ cs).clamp(0, n - 1), (d.localPosition.dy ~/ cs).clamp(0, n - 1)),
                  onPanUpdate: (d) {
                    if (st == null || d.delta.distance == 0) return;
                    var s0 = st!;
                    st = null;
                    int dx = d.delta.dx.abs() > d.delta.dy.abs() ? d.delta.dx.sign.toInt() : 0;
                    int dy = dx == 0 ? d.delta.dy.sign.toInt() : 0;
                    trySwap(s0.y, s0.x, s0.y + dy, s0.x + dx);
                  },
                  child: Stack(children: [
                    for (int y = 0; y < n; y++)
                      for (int x = 0; x < n; x++)
                        if (g[y][x] != null)
                          AnimatedPositioned(
                            key: ValueKey(g[y][x]!.id),
                            duration: const Duration(milliseconds: 260),
                            curve: Curves.easeOutBack,
                            left: x * cs,
                            top: g[y][x]!.spawn ? -cs * (n + 1) : y * cs,
                            width: cs,
                            height: cs,
                            child: tileView(g[y][x]!, cs, sel != null && sel!.x == x && sel!.y == y),
                          ),
                  ]),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
