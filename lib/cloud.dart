import 'package:supabase_flutter/supabase_flutter.dart';

class Cloud {
  static const _url = String.fromEnvironment('SUPABASE_URL');
  static const _key = String.fromEnvironment('SUPABASE_ANON_KEY');
  static bool ok = false;

  static SupabaseClient get _c => Supabase.instance.client;

  static Future<void> init() async {
    if (_url.isEmpty || _key.isEmpty) return;
    try {
      await Supabase.initialize(url: _url, anonKey: _key);
      if (_c.auth.currentUser == null) {
        await _c.auth.signInAnonymously();
      }
      ok = _c.auth.currentUser != null;
    } catch (_) {
      ok = false;
    }
  }

  static Future<void> save(int done, int stars) async {
    if (!ok) return;
    try {
      final id = _c.auth.currentUser!.id;
      await _c.from('players').upsert({'id': id});
      await _c.from('progress').upsert(
          {'player_id': id, 'levels_done': done, 'stars': stars, 'updated_at': DateTime.now().toIso8601String()});
    } catch (_) {}
  }

  static Future<List<Map<String, dynamic>>?> top() async {
    if (!ok) return null;
    try {
      final r = await _c.from('leaderboard').select();
      return List<Map<String, dynamic>>.from(r as List);
    } catch (_) {
      return null;
    }
  }

  static Future<void> rename(String name) async {
    if (!ok) return;
    try {
      final id = _c.auth.currentUser!.id;
      await _c.from('players').upsert({'id': id, 'name': name});
    } catch (_) {}
  }

  static Future<void> gift() async {
    if (!ok) return;
    try {
      final id = _c.auth.currentUser!.id;
      await _c.from('players').upsert({'id': id});
      await _c.from('daily_gifts').insert({'player_id': id, 'reward': 'life'});
    } catch (_) {}
  }

  // --- ربط شلونكم: جديد، ما يمس القديم ---

  static Future<String?> loadLinked() async {
    if (!ok) return null;
    try {
      final id = _c.auth.currentUser!.id;
      final r = await _c.from('players').select('shlonkom_username').eq('id', id).maybeSingle();
      if (r == null) return null;
      final v = r['shlonkom_username'];
      if (v == null) return null;
      return (v as String).isEmpty ? null : v as String;
    } catch (_) {
      return null;
    }
  }

  static Future<bool> linkShlonkom(String username) async {
    if (!ok) return false;
    try {
      final clean = username.trim().toLowerCase().split('@').first;
      if (clean.isEmpty) return false;
      final id = _c.auth.currentUser!.id;
      await _c.from('players').upsert({'id': id, 'shlonkom_username': clean});
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> unlinkShlonkom() async {
    if (!ok) return;
    try {
      final id = _c.auth.currentUser!.id;
      await _c.from('players').update({'shlonkom_username': null}).eq('id', id);
    } catch (_) {}
  }
}
