import 'package:supabase_flutter/supabase_flutter.dart';

/// Maps Supabase auth errors to short, user-facing localisation keys
/// (see lib/l10n/app_en.dart / app_ar.dart). Screens display them with
/// `l10n.t(AuthErrors.friendly(error))`.
class AuthErrors {
  static String friendly(Object error) {
    final message = _messageOf(error).toLowerCase();

    if (message.contains('username_reserved')) {
      return 'errorUsernameReserved';
    }
    if (message.contains('username_change_too_soon')) {
      return 'errorUsernameChangeTooSoon';
    }
    if (message.contains('invalid_username')) {
      return 'usernameInvalid';
    }
    if (message.contains('invalid login credentials') ||
        message.contains('invalid email or password')) {
      return 'errorInvalidCredentials';
    }
    if (message.contains('user already registered') ||
        message.contains('already exists') ||
        message.contains('duplicate key')) {
      return 'errorEmailExists';
    }
    if (message.contains('password should be at least') ||
        message.contains('weak password')) {
      return 'errorWeakPassword';
    }
    if (message.contains('email not confirmed') ||
        message.contains('email link is invalid or has expired')) {
      return 'errorEmailNotConfirmed';
    }
    if (message.contains('network') ||
        message.contains('failed host lookup') ||
        message.contains('connection')) {
      return 'errorNetwork';
    }
    if (message.contains('oauth') || message.contains('provider')) {
      return 'errorProviderNotEnabled';
    }
    return 'errorGeneric';
  }

  static String _messageOf(Object error) {
    if (error is AuthException) return error.message;
    if (error is PostgrestException) return error.message;
    return error.toString();
  }
}
