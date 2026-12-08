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
    try {
      await Supabase.initialize(
        url: SupabaseConfig.url,
        anonKey: SupabaseConfig.anonKey,
        // the session token is a credential: keep it in secure storage
        authOptions: const FlutterAuthClientOptions(
          localStorage: SecureLocalStorage(),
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

  /// Only call when [isConfigured] is true.
  static SupabaseClient get client => Supabase.instance.client;

  static bool get isSignedIn =>
      isInitialized && client.auth.currentUser != null;

  static String? get currentUserId => client.auth.currentUser?.id;
}
