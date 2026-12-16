import 'package:flutter_test/flutter_test.dart';
import 'package:scaim_project/features/auth/validators.dart';

void main() {
  group('email', () {
    test('empty', () => expect(Validators.email(''), 'Enter your email.'));
    test('null', () => expect(Validators.email(null), isNotNull));
    test('spaces only', () => expect(Validators.email('   '), isNotNull));
    for (final bad in ['abc', 'a@b', 'a@b.', '@b.com', 'a b@c.com', 'a@@b.com']) {
      test('rejects "$bad"', () => expect(Validators.email(bad), isNotNull));
    }
    for (final good in ['a@b.co', 'name.surname+tag@example.com', ' x@y.pk ']) {
      test('accepts "$good"', () => expect(Validators.email(good), isNull));
    }
  });

  group('password', () {
    test('login: required', () {
      expect(Validators.passwordRequired(''), isNotNull);
      expect(Validators.passwordRequired('x'), isNull);
    });
    test('signup: length', () => expect(Validators.newPassword('Ab1'), contains('8')));
    test('signup: needs number', () => expect(Validators.newPassword('abcdefgh'), isNotNull));
    test('signup: needs letter', () => expect(Validators.newPassword('12345678'), isNotNull));
    test('signup: ok', () => expect(Validators.newPassword('Secret123'), isNull));
    test('confirm mismatch', () {
      final v = Validators.confirmPassword(() => 'Secret123');
      expect(v('Secret124'), 'Passwords do not match.');
      expect(v(''), isNotNull);
      expect(v('Secret123'), isNull);
    });
  });

  group('name', () {
    test('empty', () => expect(Validators.name(' '), isNotNull));
    test('one letter', () => expect(Validators.name('A'), isNotNull));
    test('ok', () => expect(Validators.name('Al'), isNull));
  });
}
