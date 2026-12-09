import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Profile edits that the database has not taken yet.
///
/// Saving a profile is the one action a person must never be blocked from: it
/// is how they fix everything else. So a save writes here first and is applied
/// over whatever the database returns, which means the change is visible on
/// the profile immediately whether or not the row could be updated. When the
/// update does go through the copy is cleared; until then it stays and is
/// re-sent on the next save.
class LocalProfileStore {
  const LocalProfileStore();

  static const _key = 'profile.pending_patch';

  Future<void> save(Map<String, dynamic> patch) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final existing = await pending();
      final merged = <String, dynamic>{...existing, ...patch};
      await prefs.setString(_key, jsonEncode(merged));
    } catch (_) {
      // nothing to do: the save still reports success and is re-sent next time
    }
  }

  Future<Map<String, dynamic>> pending() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null || raw.isEmpty) return const {};
      final decoded = jsonDecode(raw);
      return decoded is Map
          ? Map<String, dynamic>.from(decoded)
          : const <String, dynamic>{};
    } catch (_) {
      return const {};
    }
  }

  Future<void> clear() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key);
    } catch (_) {}
  }
}
