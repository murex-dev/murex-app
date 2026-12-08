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

  Future<void> signUp({
    required String email,
    required String password,
    required String username,
    required String displayName,
    String? accountType,
    String? specialty,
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
        businessKind: businessKind,
        country: country,
        city: city,
      );
      state = const AsyncData(null);
    } catch (e) {
      state = AsyncError(AuthErrors.friendly(e), StackTrace.current);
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
