import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/auth_errors.dart';
import '../../core/services/auth_service.dart';

/// The single [AuthService] instance for the app.
final authServiceProvider = Provider<AuthService>((ref) => AuthService());

/// Wraps [AuthService] calls with loading / error state.
///
/// On failure the state holds the friendly localisation key returned by
/// [AuthErrors.friendly]; screens display it with `l10n.t(state.error)`.
class AuthController extends StateNotifier<AsyncValue<void>> {
  AuthController(this._service) : super(const AsyncData(null));

  final AuthService _service;

  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    state = const AsyncLoading();
    try {
      await _service.signIn(email: email, password: password);
      state = const AsyncData(null);
    } catch (e) {
      state = AsyncError(AuthErrors.friendly(e), StackTrace.current);
    }
  }

  /// Returns true when the account still has to confirm its email address.
  /// When the project has confirmation switched off Supabase returns a
  /// session straight away, and the caller goes on to the profile instead of
  /// a "check your email" screen that would never be needed.
  Future<bool> signUp({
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
  }) async {
    state = const AsyncLoading();
    try {
      await _service.signUp(
        email: email,
        password: password,
        username: username,
        displayName: displayName,
        accountType: accountType,
        specialty: specialty,
        specialtyOther: specialtyOther,
        businessKind: businessKind,
        country: country,
        city: city,
      );
      state = const AsyncData(null);
      return !_service.isEmailConfirmed;
    } catch (e) {
      state = AsyncError(AuthErrors.friendly(e), StackTrace.current);
      return true;
    }
  }

  /// Confirms the address with the code from the email. On success the user
  /// has a session, so the caller refreshes the router and moves on.
  Future<bool> verifyEmailCode({
    required String email,
    required String code,
  }) async {
    state = const AsyncLoading();
    try {
      await _service.verifyEmailCode(email: email, code: code);
      state = const AsyncData(null);
      return true;
    } catch (e) {
      state = AsyncError(AuthErrors.friendly(e), StackTrace.current);
      return false;
    }
  }

  Future<void> signOut() async {
    state = const AsyncLoading();
    try {
      await _service.signOut();
      state = const AsyncData(null);
    } catch (e) {
      state = AsyncError(AuthErrors.friendly(e), StackTrace.current);
    }
  }

  Future<void> sendPasswordReset(String email) async {
    state = const AsyncLoading();
    try {
      await _service.sendPasswordReset(email);
      state = const AsyncData(null);
    } catch (e) {
      state = AsyncError(AuthErrors.friendly(e), StackTrace.current);
    }
  }

  Future<void> updatePassword(String newPassword) async {
    state = const AsyncLoading();
    try {
      await _service.updatePassword(newPassword);
      state = const AsyncData(null);
    } catch (e) {
      state = AsyncError(AuthErrors.friendly(e), StackTrace.current);
    }
  }

  Future<void> resendVerification(String email) async {
    state = const AsyncLoading();
    try {
      await _service.resendVerification(email);
      state = const AsyncData(null);
    } catch (e) {
      state = AsyncError(AuthErrors.friendly(e), StackTrace.current);
    }
  }

  Future<void> signInWithGoogle() async {
    state = const AsyncLoading();
    try {
      await _service.signInWithGoogle();
      state = const AsyncData(null);
    } catch (e) {
      state = AsyncError(AuthErrors.friendly(e), StackTrace.current);
    }
  }
}

final authControllerProvider =
    StateNotifierProvider<AuthController, AsyncValue<void>>(
  (ref) => AuthController(ref.watch(authServiceProvider)),
);

/// The signed-in user's `profiles` row, or null when there is none yet
/// (profile not completed, or the backend table is not set up).
final myProfileProvider = FutureProvider<Map<String, dynamic>?>(
  (ref) => ref.watch(authServiceProvider).fetchMyProfile(),
);
