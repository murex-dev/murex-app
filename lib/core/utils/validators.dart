/// Input validators shared by auth + forms (spec §29: validate inputs).
/// Error strings are localisation keys (see lib/l10n maps).

class Validators {
  static final RegExp _emailRegex =
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final RegExp _usernameRegex = RegExp(r'^[a-zA-Z0-9_]{3,30}$');

  /// Returns a localisation key, or null when valid.
  static String? email(String? value) {
    if (value == null || value.trim().isEmpty) return 'emailRequired';
    if (!_emailRegex.hasMatch(value.trim())) return 'emailInvalid';
    return null;
  }

  static String? password(String? value) {
    if (value == null || value.isEmpty) return 'passwordRequired';
    if (value.length < 6) return 'passwordTooShort';
    return null;
  }

  static String? confirmPassword(String? value, String original) {
    if (value != original) return 'passwordsDoNotMatch';
    return null;
  }

  static String? username(String? value) {
    if (value == null || value.trim().isEmpty) return 'usernameRequired';
    if (!_usernameRegex.hasMatch(value.trim())) return 'usernameInvalid';
    return null;
  }

  static String? displayName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'displayNameRequired';
    }
    return null;
  }

  static String? required(String? value, String key) {
    if (value == null || value.trim().isEmpty) return key;
    return null;
  }
}
