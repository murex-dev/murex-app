import 'package:supabase_flutter/supabase_flutter.dart';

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
    await Supabase.initialize(
      url: SupabaseConfig.url,
      anonKey: SupabaseConfig.anonKey,
    );
    _initialized = true;
  }

  /// Only call when [isConfigured] is true.
  static SupabaseClient get client => Supabase.instance.client;

  static bool get isSignedIn =>
      isInitialized && client.auth.currentUser != null;

  static String? get currentUserId => client.auth.currentUser?.id;
}
