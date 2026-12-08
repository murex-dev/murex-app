import '../constants/app_constants.dart';
import '../services/supabase_client.dart';

/// The database stores storage *paths* (bucket-relative, always
/// `<user_id>/<file>`), never full URLs. Rows written before this rule may
/// still hold a full URL, so anything that already looks like one is returned
/// untouched instead of being wrapped twice.
String? publicStorageUrl(String bucket, String? path) {
  final value = path?.trim() ?? '';
  if (value.isEmpty) return null;
  if (value.startsWith('http://') || value.startsWith('https://')) return value;
  try {
    return SupabaseService.client.storage.from(bucket).getPublicUrl(value);
  } catch (_) {
    return null;
  }
}

String? avatarPublicUrl(String? path) =>
    publicStorageUrl(AppConstants.avatarsBucket, path);

String? coverPublicUrl(String? path) =>
    publicStorageUrl(AppConstants.coversBucket, path);

String? postImagePublicUrl(String? path) =>
    publicStorageUrl(AppConstants.postsBucket, path);

String? projectImagePublicUrl(String? path) =>
    publicStorageUrl(AppConstants.projectsBucket, path);

/// The stories bucket is private, so the app needs a signed URL for it.
Future<String?> signedStorageUrl(
  String bucket,
  String? path, {
  int expiresInSeconds = 3600,
}) async {
  final value = path?.trim() ?? '';
  if (value.isEmpty) return null;
  if (value.startsWith('http://') || value.startsWith('https://')) return value;
  try {
    return await SupabaseService.client.storage
        .from(bucket)
        .createSignedUrl(value, expiresInSeconds);
  } catch (_) {
    return null;
  }
}

Future<String?> storyImageUrl(String? path) =>
    signedStorageUrl(AppConstants.storiesBucket, path);
