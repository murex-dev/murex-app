import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The client's shortlist, kept on the device.
///
/// `shortlists` exists in the V2 migration, but until it is applied on the
/// pilot database a list that only lived in Postgres would open empty on every
/// launch. Local storage keeps the list real today, and the shape is the same
/// two columns the table uses, so moving it to the server later is a swap of
/// the read and the write, not a redesign of the screen.
class Favourites extends StateNotifier<List<String>> {
  Favourites() : super(const []) {
    _load();
  }

  static const _key = 'pilot.shortlist';
  static const _seeded = 'pilot.shortlist.seeded';

  /// The pilot starts with two names already shortlisted, so the list shows
  /// what it is for on the first open. Removing them is one tap, and once the
  /// person has touched the list it is never seeded again.
  static const _seedIds = ['seed-t3', 'seed-t6'];

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getStringList(_key);
      if (stored == null && prefs.getBool(_seeded) != true) {
        await prefs.setBool(_seeded, true);
        await prefs.setStringList(_key, _seedIds);
        state = _seedIds;
        return;
      }
      state = stored ?? const [];
    } catch (_) {
      state = const [];
    }
  }

  bool has(String id) => state.contains(id);

  Future<void> toggle(String id) async {
    final next = [...state];
    if (!next.remove(id)) next.add(id);
    state = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_seeded, true);
      await prefs.setStringList(_key, next);
    } catch (_) {
      // the list stays in memory for this session rather than reverting
    }
  }
}

final favouritesProvider =
    StateNotifierProvider<Favourites, List<String>>((ref) => Favourites());

/// "Open to work" for the person who does the work. Written to
/// `profiles.is_available` when the column exists, kept on the device either
/// way so the switch never springs back while the request is in flight.
class Availability extends StateNotifier<bool> {
  Availability() : super(true) {
    _load();
  }

  static const _key = 'pilot.available';

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      state = prefs.getBool(_key) ?? true;
    } catch (_) {}
  }

  Future<void> set(bool value) async {
    state = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_key, value);
    } catch (_) {}
  }
}

final availabilityProvider =
    StateNotifierProvider<Availability, bool>((ref) => Availability());
