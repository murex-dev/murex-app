import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The Supabase session holds a bearer token: anyone who reads it owns the
/// account until it expires. The default implementation keeps it in plain
/// SharedPreferences, which lands in Android's backup and in any root-level
/// read, so the session is stored in the Keystore-backed secure storage
/// instead.
class SecureLocalStorage extends LocalStorage {
  const SecureLocalStorage({this.persistSessionKey = 'murex_session'});

  final String persistSessionKey;

  static const FlutterSecureStorage _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> hasAccessToken() async =>
      await _storage.read(key: persistSessionKey) != null;

  @override
  Future<String?> accessToken() => _storage.read(key: persistSessionKey);

  @override
  Future<void> removePersistedSession() =>
      _storage.delete(key: persistSessionKey);

  @override
  Future<void> persistSession(String persistSessionString) =>
      _storage.write(key: persistSessionKey, value: persistSessionString);
}

/// The PKCE code verifier is what turns the one-time code in a deep link into
/// a session, so it is as sensitive as the session itself. supabase_flutter
/// keeps it in plain SharedPreferences by default; this puts it in the same
/// Keystore-backed storage as the session.
class SecureGotrueAsyncStorage extends GotrueAsyncStorage {
  const SecureGotrueAsyncStorage();

  static const FlutterSecureStorage _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  static const String _prefix = 'murex_pkce_';

  @override
  Future<String?> getItem({required String key}) async {
    try {
      return await _storage.read(key: '$_prefix$key');
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> setItem({required String key, required String value}) async {
    try {
      await _storage.write(key: '$_prefix$key', value: value);
    } catch (_) {
      // a failed write only costs one extra sign-in attempt
    }
  }

  @override
  Future<void> removeItem({required String key}) async {
    try {
      await _storage.delete(key: '$_prefix$key');
    } catch (_) {}
  }
}
