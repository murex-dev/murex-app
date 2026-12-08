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
