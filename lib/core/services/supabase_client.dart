import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'secure_local_storage.dart';
import 'supabase_config.dart';

/// Owns Supabase initialisation and exposes the client.
///
/// [initialize] is a no-op when the app was built without `--dart-define`
/// values — the router then sends the user to the setup screen.
class SupabaseService {
  static bool _initialized = false;

  static bool get isConfigured => SupabaseConfig.isConfigured;

  static bool get isInitialized => _initialized;

  static Future<void> initialize() async {
    if (!isConfigured || _initialized) return;
    await _migrateLegacySession();
    try {
      await Supabase.initialize(
        url: SupabaseConfig.url,
        anonKey: SupabaseConfig.anonKey,
        // the session token is a credential: keep it in secure storage
        authOptions: const FlutterAuthClientOptions(
          localStorage: SecureLocalStorage(),
          // PKCE: the deep link carries a one-time code, and the verifier
          // stays in this app's secure storage. With the implicit flow the
          // link would carry the session tokens themselves, and any app on
          // the phone that registers the same custom scheme could take them.
          authFlowType: AuthFlowType.pkce,
          // the verifier for that code is a credential too: keep it out of
          // plain SharedPreferences
          pkceAsyncStorage: SecureGotrueAsyncStorage(),
        ),
      );
      _initialized = true;
    } catch (_) {
      // Startup must never die here: a failed backend init must not
      // kill the app — the router shows the setup screen instead and
      // the app stays open.
      _initialized = false;
    }
  }

  /// Builds before v9 kept the session in plain SharedPreferences. The
  /// session is MOVED into secure storage, never dropped: the user has to stay
  /// signed in across the update, and a sign-out here would look like the
  /// account disappeared. The readable copy is removed only after the secure
  /// copy is confirmed.
  static Future<void> _migrateLegacySession() async {
    // supabase_flutter's own default key for the plain-storage session is
    // "sb-<project ref>-auth-token"
    final legacyKey = 'sb-${Uri.parse(SupabaseConfig.url).host.split(".").first}-auth-token';
    try {
      final prefs = await SharedPreferences.getInstance();
      String? foundKey;
      String? legacy = prefs.getString(legacyKey);
      if (legacy != null && legacy.isNotEmpty) {
        foundKey = legacyKey;
      } else {
        // the plugin's key is stable, but scan for it rather than sign the
        // user out if a future version renames it
        for (final key in prefs.getKeys()) {
          if (!key.contains('auth') || !key.contains('token')) continue;
          final value = prefs.getString(key);
          if (value != null && value.isNotEmpty) {
            legacy = value;
            foundKey = key;
            break;
          }
        }
      }
      if (legacy == null || foundKey == null) return;
      const secure = SecureLocalStorage();
      if (await secure.accessToken() == null) {
        await secure.persistSession(legacy);
      }
      if (await secure.accessToken() != null) {
        await prefs.remove(foundKey);
      }
    } catch (_) {
      // a failed migration must not stop the app: the user can still sign in
      // again, and their data lives on the server, not on the phone
    }
  }

  /// Only call when [isConfigured] is true.
  static SupabaseClient get client => Supabase.instance.client;

  static bool get isSignedIn =>
      isInitialized && client.auth.currentUser != null;

  static String? get currentUserId =>
      isInitialized ? client.auth.currentUser?.id : null;
}
