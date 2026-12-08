import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/supabase_client.dart';

/// All auth operations go through this class. Screens use
/// [AuthController] (features/auth) which wraps these calls with loading
/// and error state; this service itself stays UI-free.
///
/// Profile rows live in the `profiles` table of the NEW MuRex Supabase
/// project (spec §23). Nothing here touches the old project.
class AuthService {
  SupabaseClient get _client => SupabaseService.client;

  User? get currentUser => _client.auth.currentUser;

  bool get isSignedIn => currentUser != null;

  Stream<AuthState> get authStateChanges => _client.auth.onAuthStateChange;

  Future<AuthResponse> signUp({
    required String email,
    required String password,
    required String username,
    required String displayName,
  }) {
    return _client.auth.signUp(
      email: email,
      password: password,
      data: {'username': username, 'display_name': displayName},
    );
  }

  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) {
    return _client.auth.signInWithPassword(
      email: email,
      password: password,
    );
  }

  /// Global sign-out: the refresh token is revoked on the server too, so a
  /// copied token stops working. A local-only sign-out would leave it alive.
  Future<void> signOut() => _client.auth.signOut(scope: SignOutScope.global);

  Future<void> sendPasswordReset(String email) {
    return _client.auth.resetPasswordForEmail(email);
  }

  Future<UserResponse> updatePassword(String newPassword) {
    return _client.auth.updateUser(UserAttributes(password: newPassword));
  }

  Future<void> resendVerification(String email) {
    return _client.auth.resend(type: OtpType.signup, email: email);
  }

  /// Optional Google sign-in. Works only if the Google provider is enabled
  /// in the Supabase project; otherwise it throws and the UI shows a
  /// clear message. The app never depends on Google sign-in (spec §9).
  Future<void> signInWithGoogle() async {
    // the sign-in page must open in the real browser, not an in-app webview
    await _client.auth.signInWithOAuth(
      OAuthProvider.google,
      authScreenLaunchMode: LaunchMode.externalApplication,
    );
  }

  /// The signed-in user's `profiles` row, or null when the backend table
  /// does not exist yet / the profile was never completed.
  Future<Map<String, dynamic>?> fetchMyProfile() async {
    final id = currentUser?.id;
    if (id == null) return null;
    try {
      final row = await _client
          .from('profiles')
          .select()
          .eq('id', id)
          .maybeSingle();
      return row;
    } catch (_) {
      return null;
    }
  }

  Future<bool> isProfileComplete() async {
    final profile = await fetchMyProfile();
    if (profile == null) return false;
    final username = (profile['username'] as String?) ?? '';
    final displayName = (profile['display_name'] as String?) ?? '';
    return username.trim().isNotEmpty && displayName.trim().isNotEmpty;
  }

  Future<void> upsertProfile({
    required String username,
    required String displayName,
    String? bio,
    String? avatarPath,
  }) async {
    final id = currentUser!.id;
    await _client.from('profiles').upsert({
      'id': id,
      'username': username.trim(),
      'display_name': displayName.trim(),
      'bio': bio?.trim(),
      'avatar_path': avatarPath,
      'updated_at': DateTime.now().toIso8601String(),
    });
  }
}
