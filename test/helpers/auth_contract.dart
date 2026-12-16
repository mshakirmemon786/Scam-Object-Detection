import 'package:flutter_test/flutter_test.dart';
import 'package:scaim_project/features/auth/auth_repository.dart';

/// Behaviour every [AuthRepository] must have. Run against the in-memory
/// fake in unit tests and against the Firebase Auth Emulator in the
/// integration test.
///
/// [create] returns a fresh repository; [uniqueEmail] makes an address that
/// was never used (the emulator keeps accounts between tests).
void authContract({
  required AuthRepository Function() create,
  required String Function() uniqueEmail,
  Future<void> Function(AuthRepository repo, bool offline)? setOffline,
  void Function(AuthRepository repo, bool recentLogin)? setRecentLogin,
}) {
  test('sign up creates the account and signs in', () async {
    final repo = create();
    final email = uniqueEmail();
    await repo.signUp(name: 'Ayesha Khan', email: email, password: 'Secret123');
    expect(repo.currentUser, isNotNull);
    expect(repo.currentUser!.email!.toLowerCase(), email.toLowerCase());
    expect(repo.currentUser!.displayName, 'Ayesha Khan');
    await repo.signOut();
  });

  test('sign up with an existing email fails with a readable message',
      () async {
    final repo = create();
    final email = uniqueEmail();
    await repo.signUp(name: 'A', email: email, password: 'Secret123');
    await repo.signOut();
    await expectLater(
      () => repo.signUp(name: 'B', email: email, password: 'Secret123'),
      throwsA(isA<AuthFailure>().having(
          (e) => e.message, 'message', contains('already exists'))),
    );
  });

  test('log in with the right password works, logout clears the user',
      () async {
    final repo = create();
    final email = uniqueEmail();
    await repo.signUp(name: 'A', email: email, password: 'Secret123');
    await repo.signOut();
    expect(repo.currentUser, isNull);
    await repo.signIn(email: email, password: 'Secret123');
    expect(repo.currentUser, isNotNull);
    await repo.signOut();
    expect(repo.currentUser, isNull);
  });

  test('wrong password is rejected with "Incorrect email or password"',
      () async {
    final repo = create();
    final email = uniqueEmail();
    await repo.signUp(name: 'A', email: email, password: 'Secret123');
    await repo.signOut();
    await expectLater(
      () => repo.signIn(email: email, password: 'WrongPass9'),
      throwsA(isA<AuthFailure>().having(
          (e) => e.message, 'message', 'Incorrect email or password.')),
    );
    expect(repo.currentUser, isNull);
  });

  test('unknown email gets the same message (no account enumeration)',
      () async {
    final repo = create();
    await expectLater(
      () => repo.signIn(email: uniqueEmail(), password: 'Secret123'),
      throwsA(isA<AuthFailure>().having(
          (e) => e.message, 'message', 'Incorrect email or password.')),
    );
  });

  test('forgot password completes without revealing if the email exists',
      () async {
    final repo = create();
    await repo.sendPasswordReset(uniqueEmail());
  });

  test('auth state stream reports sign in and sign out', () async {
    final repo = create();
    final email = uniqueEmail();
    final states = <bool>[];
    final sub = repo.authStateChanges().listen((u) => states.add(u != null));
    await Future<void>.delayed(const Duration(milliseconds: 100));
    await repo.signUp(name: 'A', email: email, password: 'Secret123');
    await Future<void>.delayed(const Duration(milliseconds: 200));
    await repo.signOut();
    await Future<void>.delayed(const Duration(milliseconds: 200));
    await sub.cancel();
    expect(states, containsAllInOrder([false, true, false]));
  });

  test('delete account removes it; logging in again fails', () async {
    final repo = create();
    final email = uniqueEmail();
    await repo.signUp(name: 'A', email: email, password: 'Secret123');
    await repo.deleteAccount();
    expect(repo.currentUser, isNull);
    await expectLater(
      () => repo.signIn(email: email, password: 'Secret123'),
      throwsA(isA<AuthFailure>()),
    );
  });

  if (setOffline != null) {
    test('no internet: readable message and no crash', () async {
      final repo = create();
      await setOffline(repo, true);
      await expectLater(
        () => repo.signIn(email: uniqueEmail(), password: 'Secret123'),
        throwsA(isA<AuthFailure>().having(
            (e) => e.message, 'message', contains('No internet'))),
      );
      await setOffline(repo, false);
    });
  }

  if (setRecentLogin != null) {
    test('delete needs recent login, then works after re-authentication',
        () async {
      final repo = create();
      final email = uniqueEmail();
      await repo.signUp(name: 'A', email: email, password: 'Secret123');
      setRecentLogin(repo, false);
      await expectLater(
        repo.deleteAccount(),
        throwsA(isA<AuthFailure>().having(
            (e) => e.needsRecentLogin, 'needsRecentLogin', isTrue)),
      );
      await repo.reauthenticateWithPassword('Secret123');
      await repo.deleteAccount();
      expect(repo.currentUser, isNull);
    });
  }
}
