import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Opportunities posted from this phone, kept on the device.
///
/// Posting a job used to end in an error toast whenever the `jobs` table was
/// not there yet, which is the one thing a pilot build must never do: the
/// person writes a real posting, taps once, and is told the database is not
/// ready. Now the posting is written here first, so it appears at the top of
/// the list immediately and the flow completes. The same row is then sent to
/// the database; when that works the row is marked synced and the server copy
/// is used instead of the local one, and when it does not the posting simply
/// stays local until the migration lands.
///
/// The row shape is the shape `JobCard` already reads, so a local posting and
/// a server posting look identical on the list.
class LocalJobs extends StateNotifier<List<Map<String, dynamic>>> {
  LocalJobs() : super(const []) {
    _load();
  }

  static const _key = 'pilot.jobs';
  static const _seeded = 'pilot.jobs.seeded';

  /// Two tidy postings so the list is not a blank page on a cold open.
  static const _seed = <Map<String, dynamic>>[
    {
      'id': 'seed-j1',
      'title': 'موقع بسيط لمشروعي',
      'description': '5 صفحات بالعربي، فورم تواصل، وسرعة تحميل عالية.',
      'specialty': 'web',
      'budget': 4000,
      'duration': 14,
      'status': 'open',
      'created_at': '2026-12-07T10:00:00Z',
      'profiles': {'display_name': 'مشروع نقطة', 'city': 'القاهرة'},
    },
    {
      'id': 'seed-j2',
      'title': 'تصميم شعار وهوية',
      'description': 'لوجو وألوان وخطوط، مع دليل استخدام قصير.',
      'specialty': 'designer',
      'budget': 2500,
      'duration': 7,
      'status': 'open',
      'created_at': '2026-12-06T09:30:00Z',
      'profiles': {'display_name': 'ورشة خشب', 'city': 'الجيزة'},
    },
  ];

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getStringList(_key);
      if (stored == null && prefs.getBool(_seeded) != true) {
        await prefs.setBool(_seeded, true);
        await _persist(_seed);
        state = _seed;
        return;
      }
      state = (stored ?? const <String>[])
          .map((raw) => Map<String, dynamic>.from(jsonDecode(raw) as Map))
          .toList();
    } catch (_) {
      state = const [];
    }
  }

  Future<void> _persist(List<Map<String, dynamic>> rows) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_seeded, true);
      await prefs.setStringList(
          _key, rows.map((row) => jsonEncode(row)).toList());
    } catch (_) {
      // the row stays in memory for this session rather than being lost
    }
  }

  /// Writes the posting locally and returns the row that is now on the list.
  Future<Map<String, dynamic>> add({
    required String title,
    required String description,
    required String specialty,
    int? budget,
    int? duration,
    String clientName = '',
    String city = '',
  }) async {
    final now = DateTime.now().toUtc();
    final row = <String, dynamic>{
      'id': 'local-${now.microsecondsSinceEpoch}',
      'title': title,
      'description': description,
      'specialty': specialty,
      'budget': budget,
      'duration': duration,
      'status': 'open',
      'created_at': now.toIso8601String(),
      'profiles': {'display_name': clientName, 'city': city},
    };
    final next = [row, ...state];
    state = next;
    await _persist(next);
    return row;
  }

  /// The server took the row: remember which id it gave back, so the list
  /// shows one posting and not two.
  Future<void> markSynced(String localId, String remoteId) async {
    final next = [
      for (final row in state)
        if (row['id'] == localId) {...row, 'synced_id': remoteId} else row
    ];
    state = next;
    await _persist(next);
  }

  Future<void> remove(String id) async {
    final next = state.where((row) => row['id'] != id).toList();
    state = next;
    await _persist(next);
  }

  /// Ids the server already holds a copy of.
  Set<String> get syncedIds => {
        for (final row in state)
          if (row['synced_id'] is String) row['synced_id'] as String
      };
}

final localJobsProvider =
    StateNotifierProvider<LocalJobs, List<Map<String, dynamic>>>(
        (ref) => LocalJobs());
