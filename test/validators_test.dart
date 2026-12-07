import 'package:flutter_test/flutter_test.dart';
import 'package:murex_app/core/utils/validators.dart';

void main() {
  group('Validators.email', () {
    test('returns null for a valid email', () {
      expect(Validators.email('abdo@example.com'), isNull);
    });

    test('rejects empty and malformed emails', () {
      expect(Validators.email(null), 'emailRequired');
      expect(Validators.email(''), 'emailRequired');
      expect(Validators.email('   '), 'emailRequired');
      expect(Validators.email('not-an-email'), 'emailInvalid');
      expect(Validators.email('a@b'), 'emailInvalid');
      expect(Validators.email('a@b.'), 'emailInvalid');
    });
  });

  group('Validators.password', () {
    test('returns null for a valid password', () {
      expect(Validators.password('secret1'), isNull);
    });

    test('rejects empty and too-short passwords', () {
      expect(Validators.password(null), 'passwordRequired');
      expect(Validators.password(''), 'passwordRequired');
      expect(Validators.password('12345'), 'passwordTooShort');
    });
  });

  group('Validators.confirmPassword', () {
    test('returns null when the passwords match', () {
      expect(Validators.confirmPassword('secret1', 'secret1'), isNull);
    });

    test('rejects a mismatch', () {
      expect(
        Validators.confirmPassword('secret1', 'other'),
        'passwordsDoNotMatch',
      );
    });
  });

  group('Validators.username', () {
    test('returns null for a valid username', () {
      expect(Validators.username('abdo_707'), isNull);
      expect(Validators.username('abc'), isNull);
    });

    test('rejects empty, too-short, and invalid usernames', () {
      expect(Validators.username(null), 'usernameRequired');
      expect(Validators.username(''), 'usernameRequired');
      expect(Validators.username('ab'), 'usernameInvalid');
      expect(Validators.username('has space'), 'usernameInvalid');
      expect(Validators.username('no-dash'), 'usernameInvalid');
      expect(Validators.username('a' * 31), 'usernameInvalid');
    });
  });

  group('Validators.displayName', () {
    test('returns null for a non-empty name', () {
      expect(Validators.displayName('Abdulrahman'), isNull);
    });

    test('rejects an empty name', () {
      expect(Validators.displayName(null), 'displayNameRequired');
      expect(Validators.displayName('   '), 'displayNameRequired');
    });
  });

  group('Validators.required', () {
    test('returns null for a non-empty value', () {
      expect(Validators.required('x', 'someKey'), isNull);
    });

    test('returns the given key for empty values', () {
      expect(Validators.required(null, 'someKey'), 'someKey');
      expect(Validators.required('   ', 'someKey'), 'someKey');
    });
  });
}
