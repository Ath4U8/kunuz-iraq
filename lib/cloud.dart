import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _url = String.fromEnvironment('SUPABASE_URL');
const _key = String.fromEnvironment('SUPABASE_ANON_KEY');

SupabaseClient get _db => Supabase.instance.client;

bool get cloudReady {
  try {
    return _url.isNotEmpty && _db.auth.currentUser != null;
  } catch (_) {
    return false;
  }
}

Future<void> cloudInit() async {
  if (_url.isEmpty || _key.isEmpty) return;
  try {
    await Supabase.initialize(url: _url, anonKey: _key);
    if (_db.auth.currentSession == null) await _db.auth.signInAnonymously();
  } catch (_) {}
}

Future<void> saveProgress(int done, int stars, String? name) async {
  if (!cloudReady) return;
  try {
    final id = _db.auth.currentUser!.id;
    await _db.from('players').upsert({'id': id, if (name != null) 'name': name});
    await _db.from('progress').upsert({'player_id': id, 'levels_done': done, 'stars': stars, 'updated_at': DateTime.now().toUtc().toIso8601String()});
  } catch (_) {}
}

Future<Map?> loadProgress() async {
  if (!cloudReady) return null;
  try {
    return await _db.from('progress').select().eq('player_id', _db.auth.currentUser!.id).maybeSingle();
  } catch (_) {
    return null;
  }
}

/// 'life' = استلم الهدية، null = استلمها اليوم، 'offline' = مشكلة اتصال
Future<String?> claimGift() async {
  if (!cloudReady) return 'offline';
  try {
    final id = _db.auth.currentUser!.id;
    await _db.from('players').upsert({'id': id});
    await _db.from('daily_gifts').insert({'player_id': id, 'reward': 'life'});
    return 'life';
  } on PostgrestException catch (e) {
    return e.code == '23505' ? null : 'offline';
  } catch (_) {
    return 'offline';
  }
}

class LeaderboardPage extends StatefulWidget {
  const LeaderboardPage({super.key});
  @override
  State<LeaderboardPage> createState() => _LB();
}

class _LB extends State<LeaderboardPage> {
  late Future<List> f = _load();
  Future<List> _load() async {
    if (!cloudReady) return [];
    try {
      return await _db.from('leaderboard').select();
    } catch (_) {
      return [];
    }
  }

  Future<void> _rename() async {
    final p = await SharedPreferences.getInstance();
    final ctl = TextEditingController(text: p.getString('name') ?? '');
    final v = await showDialog<String>(
        context: context,
        builder: (_) => AlertDialog(
              title: const Text('اسمك باللعبة'),
              content: TextField(controller: ctl, maxLength: 20),
              actions: [TextButton(onPressed: () => Navigator.pop(context, ctl.text.trim()), child: const Text('حفظ'))],
            ));
    if (v == null || v.isEmpty) return;
    await p.setString('name', v);
    int st = 0;
    for (int i = 0; i < 285; i++) st += p.getInt('s$i') ?? 0;
    await saveProgress(p.getInt('done') ?? 0, st, v);
    setState(() => f = _load());
  }

  @override
  Widget build(BuildContext c) => Scaffold(
        appBar: AppBar(title: const Text('لوحة الترتيب'), backgroundColor: Colors.teal, actions: [IconButton(icon: const Icon(Icons.edit), onPressed: _rename)]),
        body: FutureBuilder<List>(
          future: f,
          builder: (_, s) {
            if (s.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
            final l = s.data ?? [];
            if (l.isEmpty) return const Center(child: Text('ما كو بيانات (تأكد من الاتصال)'));
            return ListView.builder(
              itemCount: l.length,
              itemBuilder: (_, i) => ListTile(
                leading: Text('${i + 1}', style: const TextStyle(fontSize: 20)),
                title: Text('${l[i]['name'] ?? 'لاعب'}'),
                subtitle: Text('مراحل: ${l[i]['levels_done']}'),
                trailing: Text('⭐ ${l[i]['stars']}', style: const TextStyle(fontSize: 18)),
              ),
            );
          },
        ),
      );
}
