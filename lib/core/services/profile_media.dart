import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../constants/app_constants.dart';
import 'supabase_client.dart';

/// One place where a profile image is written. The cover can be changed from
/// the account page and the avatar from the editor, and both have to land in
/// the same shape: the owner's own folder, a fixed file name, upsert.
class ProfileMedia {
  const ProfileMedia._();

  static Future<String> upload({
    required String bucket,
    required String ownerId,
    required String name,
    required File file,
  }) async {
    final path = '$ownerId/$name.jpg';
    await SupabaseService.client.storage.from(bucket).upload(
          path,
          file,
          fileOptions: const FileOptions(
            upsert: true,
            contentType: 'image/jpeg',
          ),
        );
    return path;
  }

  static Future<String> uploadAvatar(String ownerId, File file) => upload(
        bucket: AppConstants.avatarsBucket,
        ownerId: ownerId,
        name: 'avatar',
        file: file,
      );

  static Future<String> uploadCover(String ownerId, File file) => upload(
        bucket: AppConstants.coversBucket,
        ownerId: ownerId,
        name: 'cover',
        file: file,
      );
}
