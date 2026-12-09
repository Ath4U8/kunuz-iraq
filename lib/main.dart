import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

const pieces = ['🍉', '🍪', '🍯', '🐟', '🍵', '🍎'];
const marks = ['', '↔', '↕', '☕'];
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

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  prefs = await SharedPreferences.getInstance();
  provinces = jsonDecode(await rootBundle.loadString('assets/levels.json'));
  runApp(MaterialApp(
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
  @override
  Widget build(BuildContext c) {
    int done = prefs.getInt('done') ?? 0;
    return Scaffold(
      appBar: AppBar(title: const Text('كنوز العراق - مغامرات كنوش'), backgroundColor: Colors.teal, actions: [Center(child: Padding(padding: const EdgeInsets.all(8), child: Text('❤️ ${lives()}', style: const TextStyle(fontSize: 18))))]),
      body: ListView.builder(
        itemCount: provinces.length,
        itemBuilder: (_, p) => Padding(
          padding: const EdgeInsets.all(10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(provinces[p]['name'], style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (int i = 0; i < 15; i++)
                ElevatedButton(
                  onPressed: p * 15 + i > done ? null : () async {
                    if (lives() == 0) {
                      ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content: Text('خلصت حياتك، ارجع بعد شوية')));
                      return;
                    }
                    await Navigator.push(c, MaterialPageRoute(builder: (_) => Game(lv: provinces[p]['levels'][i], idx: p * 15 + i, name: provinces[p]['name'])));
                    setState(() {});
                  },
                  child: Text(i == 14 ? '👑' : '${i + 1}${(prefs.getInt('s${p * 15 + i}') ?? 0) > 0 ? '⭐' * prefs.getInt('s${p * 15 + i}')! : ''}'),
                )
            ])
          ]),
        ),
      ),
    );
  }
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
  late List<List<int>> t, s;
  late Map<int, int> need;
  Point<int>? sel;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    k = widget.lv['types'];
    moves = widget.lv['moves'];
    need = {for (var e in (widget.lv['goals'] as Map).entries) int.parse(e.key): e.value as int};
    s = List.generate(n, (_) => List.filled(n, 0));
    do {
      t = List.generate(n, (_) => List.generate(n, (_) => r.nextInt(k)));
    } while (findRuns().isNotEmpty);
  }

  List<Map> findRuns() {
    var res = <Map>[];
    for (int a = 0; a < n; a++) {
      for (int h = 0; h < 2; h++) {
        int v(int q) => h == 0 ? t[a][q] : t[q][a];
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
        int c = q[i], y = c ~/ n, x = c % n, sp = s[y][x];
        if (sp == 0 || make.containsKey(c)) continue;
        Iterable<int> ex = sp == 1
            ? [for (int j = 0; j < n; j++) y * n + j]
            : sp == 2
                ? [for (int j = 0; j < n; j++) j * n + x]
                : [for (int a = 0; a < n * n; a++) if (t[a ~/ n][a % n] == t[y][x]) a];
        for (var e in ex) {
          if (clear.add(e)) q.add(e);
        }
      }
      for (var c in clear) {
        int y = c ~/ n, x = c % n;
        if (make.containsKey(c)) continue;
        int ty = t[y][x];
        if (ty >= 0 && (need[ty] ?? 0) > 0) need[ty] = need[ty]! - 1;
        t[y][x] = -1;
        s[y][x] = 0;
      }
      make.forEach((c, v) => s[c ~/ n][c % n] = v);
      for (int x = 0; x < n; x++) {
        int w = n - 1;
        for (int y = n - 1; y >= 0; y--) {
          if (t[y][x] >= 0) {
            t[w][x] = t[y][x];
            s[w][x] = s[y][x];
            w--;
          }
        }
        for (int y = w; y >= 0; y--) {
          t[y][x] = r.nextInt(k);
          s[y][x] = 0;
        }
      }
      setState(() {});
      await Future.delayed(const Duration(milliseconds: 280));
    }
  }

  void swap(int y1, int x1, int y2, int x2) {
    var a = t[y1][x1]; t[y1][x1] = t[y2][x2]; t[y2][x2] = a;
    var b = s[y1][x1]; s[y1][x1] = s[y2][x2]; s[y2][x2] = b;
  }

  void tap(int y, int x) async {
    if (busy || moves <= 0) return;
    if (sel == null) { setState(() => sel = Point(x, y)); return; }
    var a = sel!;
    sel = null;
    if ((a.x - x).abs() + (a.y - y).abs() != 1) { setState(() => sel = Point(x, y)); return; }
    busy = true;
    swap(a.y, a.x, y, x);
    setState(() {});
    await Future.delayed(const Duration(milliseconds: 200));
    if (findRuns().isEmpty) {
      swap(a.y, a.x, y, x);
      setState(() {});
    } else {
      moves--;
      await resolve(y * n + x);
    }
    busy = false;
    check();
  }

  void check() {
    if (need.values.every((v) => v <= 0)) {
      int st = moves >= 8 ? 3 : moves >= 4 ? 2 : 1;
      if (st > (prefs.getInt('s${widget.idx}') ?? 0)) prefs.setInt('s${widget.idx}', st);
      if ((prefs.getInt('done') ?? 0) <= widget.idx) prefs.setInt('done', widget.idx + 1);
      dlg('كنوش: عاشت ايدك! ${'⭐' * st}', [TextButton(onPressed: () { Navigator.pop(context); Navigator.pop(context); }, child: const Text('كمّل'))]);
    } else if (moves <= 0) {
      loseLife();
      dlg('كنوش: خلصت الحركات! تريد 5 حركات زيادة؟', [
        // TODO: اربط هنا إعلان AdMob المكافأة. حالياً تُمنح الحركات مباشرة للتجربة.
        TextButton(onPressed: () { Navigator.pop(context); setState(() => moves += 5); }, child: const Text('شاهد إعلان (+5 حركات)')),
        TextButton(onPressed: () { Navigator.pop(context); Navigator.pop(context); }, child: const Text('خروج')),
      ]);
    }
  }

  void dlg(String m, List<Widget> a) => showDialog(context: context, barrierDismissible: false, builder: (_) => AlertDialog(content: Text(m, style: const TextStyle(fontSize: 20)), actions: a));

  @override
  Widget build(BuildContext c) {
    return Scaffold(
      appBar: AppBar(title: Text('${widget.name} - ${widget.idx % 15 + 1}'), backgroundColor: Colors.teal),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
            Text('الحركات: $moves', style: const TextStyle(fontSize: 20)),
            for (var e in need.entries) Text('${pieces[e.key]} ${max(0, e.value)}', style: const TextStyle(fontSize: 20)),
          ]),
        ),
        Expanded(
          child: Center(
            child: AspectRatio(
              aspectRatio: 1,
              child: GridView.builder(
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: n),
                itemCount: n * n,
                itemBuilder: (_, i) {
                  int y = i ~/ n, x = i % n;
                  bool on = sel != null && sel!.x == x && sel!.y == y;
                  return GestureDetector(
                    onTap: () => tap(y, x),
                    child: Container(
                      margin: const EdgeInsets.all(2),
                      decoration: BoxDecoration(color: on ? Colors.amber[200] : Colors.orange[50], borderRadius: BorderRadius.circular(8), border: s[y][x] > 0 ? Border.all(color: Colors.deepPurple, width: 3) : null),
                      child: Center(child: Text(t[y][x] < 0 ? '' : pieces[t[y][x]] + marks[s[y][x]], style: const TextStyle(fontSize: 24))),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ]),
    );
  }
}
