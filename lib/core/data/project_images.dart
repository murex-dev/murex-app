import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// A project image, kept where the app owns it.
///
/// The picker hands back a file in the system cache. Saving that path means
/// the picture disappears the first time the phone cleans its cache, and the
/// project is left pointing at nothing. The picture is copied into the app's
/// own folder instead, and the row keeps both the absolute path to draw now
/// and the file's name so it can be found again if the folder moves.
class StoredProjectImage {
  const StoredProjectImage({required this.path, required this.name});

  /// Absolute path, for drawing the image immediately.
  final String path;

  /// Name inside the app's projects folder, for finding it later.
  final String name;
}

String _extensionOf(String path) {
  final dot = path.lastIndexOf('.');
  if (dot < 0 || dot < path.lastIndexOf('/')) return '.jpg';
  final ext = path.substring(dot).toLowerCase();
  return ext.length > 5 ? '.jpg' : ext;
}

/// Copies the picked file into the app's folder. Returns null when the picture
/// cannot be read, so the project still saves instead of dead-ending.
Future<StoredProjectImage?> storeProjectImage(
  String sourcePath,
  String projectId, {
  Directory? baseDir,
}) async {
  final source = File(sourcePath);
  if (!await source.exists()) return null;
  try {
    final base = baseDir ?? await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/projects');
    await dir.create(recursive: true);
    final name = '$projectId${_extensionOf(sourcePath)}';
    final target = await source.copy('${dir.path}/$name');
    return StoredProjectImage(path: target.path, name: name);
  } catch (_) {
    return null;
  }
}

/// Finds a stored picture after a reinstall or a folder move.
Future<String?> recoverProjectImage(String name, {Directory? baseDir}) async {
  if (name.isEmpty) return null;
  try {
    final base = baseDir ?? await getApplicationDocumentsDirectory();
    final path = '${base.path}/projects/$name';
    return await File(path).exists() ? path : null;
  } catch (_) {
    return null;
  }
}
