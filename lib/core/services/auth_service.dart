import 'package:supabase_flutter/supabase_flutter.dart';

import '../constants/app_constants.dart';
import '../services/supabase_client.dart';
import '../data/local_profile_store.dart';

/// All auth operations go through this class. Screens use
/// [AuthController] (features/auth) which wraps these calls with loading
/// and error state; this service itself stays UI-free.
///
/// Profile rows live in the `profiles` table of the NEW MuRex Supabase
/// project (spec §23). Nothing here touches the old project.
class AuthService {
  SupabaseClient get _client => SupabaseService.client;

  /// Null until the backend is up. A build made without the backend
  /// configured has no session, and asking the client for one throws; the
  /// screens then read "no user" and draw their empty state instead of a raw
  /// exception page.
  User? get currentUser =>
      SupabaseService.isInitialized ? _client.auth.currentUser : null;

  bool get isSignedIn => currentUser != null;

  Stream<AuthState> get authStateChanges => _client.auth.onAuthStateChange;

  Future<AuthResponse> signUp({
    required String email,
    required String password,
    required String username,
    required String displayName,
    String? accountType,
    String? specialty,
    String? specialtyOther,
    String? businessKind,
    String? country,
    String? city,
  }) {
    // the profile row is written by the handle_new_user trigger before the
    // client has a session, so the account type has to travel in the metadata
    return _client.auth.signUp(
      email: email,
      password: password,
      data: {
        'username': username,
        'display_name': displayName,
        if (accountType != null) 'account_type': accountType,
        if (specialty != null) 'specialty': specialty,
        if (specialtyOther != null) 'specialty_other': specialtyOther,
        // the business owner's kind of work lives in its own column; work_kind
        // on the profile is the employment someone is looking for
        if (businessKind != null) 'business_kind': businessKind,
        if (country != null) 'country': country,
        if (city != null) 'city': city,
      },
      // without this the confirmation link lands on the project's default
      // Site URL (an empty page in a browser) instead of the app
      emailRedirectTo: AppConstants.authRedirectSignup,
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
    return _client.auth.resetPasswordForEmail(
      email,
      redirectTo: AppConstants.authRedirectRecovery,
    );
  }

  Future<UserResponse> updatePassword(String newPassword) {
    return _client.auth.updateUser(UserAttributes(password: newPassword));
  }

  Future<void> resendVerification(String email) {
    return _client.auth.resend(type: OtpType.signup, email: email);
  }

  /// The country the server sees on this request, as an ISO code, or null
  /// when detection is unavailable. The profile's country is set by a database
  /// trigger from the same detection, so this value is for display only: a
  /// client that lies here still cannot store a different country.
  Future<String?> detectCountry() async {
    try {
      final result = await _client.rpc<dynamic>('detected_country');
      final code = result?.toString().trim().toUpperCase() ?? '';
      if (code.length != 2) return null;
      return code;
    } catch (_) {
      return null;
    }
  }

  /// True when the signed-in address has been confirmed. A project with email
  /// confirmation switched off auto-confirms at sign-up, so this single check
  /// covers both settings: no session or an unconfirmed one both mean the
  /// account still has to prove the address.
  bool get isEmailConfirmed => currentUser?.emailConfirmedAt != null;

  /// Confirms the address with the 6-digit code from the email. This is the
  /// path that works when the confirmation link cannot open the app (no
  /// redirect allowlist entry, mail client opening its own browser, or a
  /// phone where the custom scheme is not registered). It needs the
  /// "Confirm signup" template to include {{ .Token }}.
  Future<AuthResponse> verifyEmailCode({
    required String email,
    required String code,
  }) {
    return _client.auth.verifyOTP(
      type: OtpType.signup,
      email: email,
      token: code,
    );
  }

  /// Optional Google sign-in. Works only if the Google provider is enabled
  /// in the Supabase project; otherwise it throws and the UI shows a
  /// clear message. The app never depends on Google sign-in (spec §9).
  Future<void> signInWithGoogle() async {
    // Google comes back into the app through the deep link, and the sign-in
    // page itself opens in the real browser rather than an in-app webview.
    await _client.auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: AppConstants.authRedirectUrl,
      authScreenLaunchMode: LaunchMode.externalApplication,
    );
  }

  /// The signed-in user's `profiles` row, or null when the backend table
  /// does not exist yet / the profile was never completed.
  Future<Map<String, dynamic>?> fetchMyProfile() async {
    final id = currentUser?.id;
    if (id == null) return null;
    Map<String, dynamic>? row;
    try {
      row = await _client
          .from('profiles')
          .select()
          .eq('id', id)
          .maybeSingle();
    } catch (_) {
      row = null;
    }
    // An edit that the database has not taken yet still shows: the pending
    // patch is applied over the row, so the profile a person sees is the
    // profile they just saved.
    final pending = await const LocalProfileStore().pending();
    if (pending.isEmpty) return row;
    return <String, dynamic>{...?row, ...pending};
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
    final values = <String, dynamic>{
      'username': username.trim(),
      'display_name': displayName.trim(),
      'bio': bio?.trim(),
      'avatar_path': avatarPath,
      'updated_at': DateTime.now().toIso8601String(),
    };
    // .upsert() is INSERT ... ON CONFLICT DO UPDATE and needs UPDATE on the
    // whole table; the grants are per column on purpose (is_admin has to stay
    // out of reach), so update the row and insert only when it is missing.
    final updated = await _client
        .from('profiles')
        .update(values)
        .eq('id', id)
        .select('id');
    if ((updated as List).isEmpty) {
      await _client.from('profiles').insert({'id': id, ...values});
    }
  }
}
