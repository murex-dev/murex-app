import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'project_images.dart';

/// The projects a person adds from the projects tab, kept on the device.
///
/// A programmer's proof of work is the reason the profile exists, so the tab
/// cannot be a screen that says "empty" and offers nothing. The project is
/// written here first: it appears on the list the moment it is saved, it can
/// be deleted, and it survives a restart even when the `projects` table is
/// not there yet. The same row is then sent to the database; when that works
/// the row is marked synced, and when it does not the project simply stays
/// local until the migration lands.
class LocalProjects extends StateNotifier<List<Map<String, dynamic>>> {
  LocalProjects() : super(const []) {
    _load();
  }

  static const _key = 'pilot.projects';

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rows = (prefs.getStringList(_key) ?? const <String>[])
          .map((raw) => Map<String, dynamic>.from(jsonDecode(raw) as Map))
          .toList();
      // the picture may have moved with a reinstall: find it again rather
      // than drawing a project that lost its image
      for (final row in rows) {
        final path = '${row['image_path'] ?? ''}'.trim();
        final name = '${row['image_name'] ?? ''}'.trim();
        if (path.isNotEmpty && File(path).existsSync()) continue;
        if (name.isEmpty) continue;
        final found = await recoverProjectImage(name);
        if (found != null) row['image_path'] = found;
      }
      state = rows;
    } catch (_) {
      state = const [];
    }
  }

  Future<void> _persist(List<Map<String, dynamic>> rows) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
          _key, rows.map((row) => jsonEncode(row)).toList());
    } catch (_) {
      // the row stays in memory for this session rather than being lost
    }
  }

  /// Writes the project locally and returns the row that is now on the list.
  Future<Map<String, dynamic>> add({
    required String title,
    required String description,
    String link = '',
    String imagePath = '',
  }) async {
    final now = DateTime.now().toUtc();
    final row = <String, dynamic>{
      'id': 'local-${now.microsecondsSinceEpoch}',
      'name': title,
      'description': description,
      'link': link,
      'image_path': imagePath,
      'status': 'completed',
      'created_at': now.toIso8601String(),
    };
    // the picker's file lives in the cache: copy it somewhere the app owns
    // before the row is written, or the image is gone when the cache clears
    if (imagePath.isNotEmpty) {
      final stored = await storeProjectImage(imagePath, row['id'] as String);
      if (stored != null) {
        row['image_path'] = stored.path;
        row['image_name'] = stored.name;
      }
    }
    final next = [row, ...state];
    state = next;
    await _persist(next);
    return row;
  }

  /// The server took the row: remember which id it gave back, so the list
  /// shows one project and not two.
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

final localProjectsProvider =
    StateNotifierProvider<LocalProjects, List<Map<String, dynamic>>>(
        (ref) => LocalProjects());
