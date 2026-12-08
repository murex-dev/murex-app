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
    await _clearLegacyPlainSession();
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
  /// upgrade moves it to secure storage, but the old readable copy would stay
  /// behind, so it is removed once at startup.
  static Future<void> _clearLegacyPlainSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('supabase.auth.token');
    } catch (_) {
      // a cleanup that fails must not stop the app from starting
    }
  }

  /// Only call when [isConfigured] is true.
  static SupabaseClient get client => Supabase.instance.client;

  static bool get isSignedIn =>
      isInitialized && client.auth.currentUser != null;

  static String? get currentUserId => client.auth.currentUser?.id;
}
