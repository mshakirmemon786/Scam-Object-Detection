import 'dart:async';

import 'auth_repository.dart';

/// In-memory auth used by the dev entry point and by tests. Fake accounts
/// only; it never talks to any server.
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({
    this.latency = const Duration(milliseconds: 350),
    AppUser? initialUser,
  }) : _user = initialUser;

  final Duration latency;

  /// Simulates "no internet": every network call throws.
  bool offline = false;

  final Map<String, _Account> _accounts = {};
  final _controller = StreamController<AppUser?>.broadcast();
  AppUser? _user;
  String? _currentEmail;
  bool _recentLogin = true;

  /// Test helper: pretend the last sign-in is old.
  set recentLogin(bool v) => _recentLogin = v;

  void seed({
    required String name,
    required String email,
    required String password,
  }) {
    _accounts[email.toLowerCase()] = _Account(name, password);
  }

  @override
  AppUser? get currentUser => _user;

  @override
  Stream<AppUser?> authStateChanges() async* {
    yield _user;
    yield* _controller.stream;
  }

  void _emit(AppUser? u) {
    _user = u;
    _controller.add(u);
  }

  Future<void> _net() async {
    await Future<void>.delayed(latency);
    if (offline) {
      throw const AuthFailure(
          'No internet connection. Check your network and try again.',
          code: 'network-request-failed');
    }
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    await _net();
    final acc = _accounts[email.trim().toLowerCase()];
    if (acc == null || acc.password != password) {
      throw const AuthFailure('Incorrect email or password.',
          code: 'invalid-credential');
    }
    _currentEmail = email.trim().toLowerCase();
    _recentLogin = true;
    _emit(AppUser(uid: 'fake-$_currentEmail', email: _currentEmail, displayName: acc.name));
  }

  @override
  Future<void> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    await _net();
    final key = email.trim().toLowerCase();
    if (_accounts.containsKey(key)) {
      throw const AuthFailure(
          'An account with this email already exists. Try logging in.',
          code: 'email-already-in-use');
    }
    _accounts[key] = _Account(name.trim(), password);
    _currentEmail = key;
    _recentLogin = true;
    _emit(AppUser(uid: 'fake-$key', email: key, displayName: name.trim()));
  }

  /// Emails for which a reset mail was "sent".
  final List<String> resetRequests = [];

  @override
  Future<void> sendPasswordReset(String email) async {
    await _net();
    // Like Firebase (email enumeration protection): same result either way.
    resetRequests.add(email.trim().toLowerCase());
  }

  @override
  Future<void> signInWithGoogle() async {
    await _net();
    _currentEmail = 'google.user@example.com';
    _recentLogin = true;
    _emit(const AppUser(
      uid: 'fake-google',
      email: 'google.user@example.com',
      displayName: 'Google User',
      usesPassword: false,
      usesGoogle: true,
    ));
  }

  @override
  Future<void> signOut() async {
    _currentEmail = null;
    _emit(null);
  }

  @override
  Future<void> reauthenticateWithPassword(String password) async {
    await _net();
    final acc = _accounts[_currentEmail];
    if (acc == null || acc.password != password) {
      throw const AuthFailure('Incorrect email or password.',
          code: 'wrong-password');
    }
    _recentLogin = true;
  }

  @override
  Future<void> reauthenticateWithGoogle() async {
    await _net();
    _recentLogin = true;
  }

  @override
  Future<void> deleteAccount() async {
    await _net();
    if (!_recentLogin) {
      throw const AuthFailure(
          'For your security, please confirm your password again.',
          code: 'requires-recent-login');
    }
    _accounts.remove(_currentEmail);
    _currentEmail = null;
    _emit(null);
  }
}

class _Account {
  _Account(this.name, this.password);
  final String name;
  final String password;
}
