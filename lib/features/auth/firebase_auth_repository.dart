import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'auth_repository.dart';

/// Real Firebase implementation. Passwords are handled only by Firebase
/// (never stored or logged by the app).
class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository({FirebaseAuth? auth})
      : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;
  static bool _googleReady = false;

  @override
  AppUser? get currentUser => _map(_auth.currentUser);

  @override
  Stream<AppUser?> authStateChanges() => _auth.userChanges().map(_map);

  static AppUser? _map(User? u) {
    if (u == null) return null;
    final providers = u.providerData.map((p) => p.providerId).toSet();
    return AppUser(
      uid: u.uid,
      email: u.email,
      displayName: u.displayName,
      usesPassword: providers.contains('password'),
      usesGoogle: providers.contains('google.com'),
    );
  }

  @override
  Future<void> signIn({required String email, required String password}) =>
      _guard(() => _auth.signInWithEmailAndPassword(
          email: email.trim(), password: password));

  @override
  Future<void> signUp({
    required String name,
    required String email,
    required String password,
  }) =>
      _guard(() async {
        final cred = await _auth.createUserWithEmailAndPassword(
            email: email.trim(), password: password);
        await cred.user?.updateDisplayName(name.trim());
        await cred.user?.reload();
      });

  @override
  Future<void> sendPasswordReset(String email) => _guard(() async {
        try {
          await _auth.sendPasswordResetEmail(email: email.trim());
        } on FirebaseAuthException catch (e) {
          // Do not reveal whether an account exists (email enumeration).
          if (e.code != 'user-not-found') rethrow;
        }
      });

  Future<AuthCredential> _googleCredential() async {
    if (!_googleReady) {
      await GoogleSignIn.instance.initialize();
      _googleReady = true;
    }
    final account = await GoogleSignIn.instance.authenticate();
    final idToken = account.authentication.idToken;
    if (idToken == null) {
      throw const AuthFailure(
          'Google did not return a sign-in token. Please try again.',
          code: 'google-no-token');
    }
    return GoogleAuthProvider.credential(idToken: idToken);
  }

  @override
  Future<void> signInWithGoogle() => _guard(() async {
        final cred = await _googleCredential();
        await _auth.signInWithCredential(cred);
      });

  @override
  Future<void> signOut() async {
    await _auth.signOut();
    try {
      if (_googleReady) await GoogleSignIn.instance.signOut();
    } catch (_) {}
  }

  @override
  Future<void> reauthenticateWithPassword(String password) => _guard(() async {
        final user = _auth.currentUser;
        final email = user?.email;
        if (user == null || email == null) {
          throw const AuthFailure('You are not signed in.',
              code: 'no-user');
        }
        await user.reauthenticateWithCredential(
            EmailAuthProvider.credential(email: email, password: password));
      });

  @override
  Future<void> reauthenticateWithGoogle() => _guard(() async {
        final user = _auth.currentUser;
        if (user == null) {
          throw const AuthFailure('You are not signed in.', code: 'no-user');
        }
        await user.reauthenticateWithCredential(await _googleCredential());
      });

  @override
  Future<void> deleteAccount() => _guard(() async {
        final user = _auth.currentUser;
        if (user == null) {
          throw const AuthFailure('You are not signed in.', code: 'no-user');
        }
        await user.delete();
        try {
          if (_googleReady) await GoogleSignIn.instance.signOut();
        } catch (_) {}
      });

  Future<void> _guard(Future<void> Function() body) async {
    try {
      await body();
    } on AuthFailure {
      rethrow;
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(messageForCode(e.code), code: e.code);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        throw const AuthFailure('Sign-in cancelled.',
            code: 'cancelled', cancelled: true);
      }
      throw AuthFailure(
          'Google sign-in failed. Check your connection and try again.',
          code: 'google-${e.code.name}');
    } catch (_) {
      throw const AuthFailure(
          'Something went wrong. Check your connection and try again.');
    }
  }

  /// Maps Firebase error codes to messages a person can act on.
  static String messageForCode(String code) {
    switch (code) {
      case 'invalid-email':
        return 'That email address does not look right.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
      case 'invalid-login-credentials':
        return 'Incorrect email or password.';
      case 'email-already-in-use':
        return 'An account with this email already exists. Try logging in.';
      case 'weak-password':
        return 'Choose a stronger password (at least 8 characters).';
      case 'network-request-failed':
        return 'No internet connection. Check your network and try again.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a moment and try again.';
      case 'requires-recent-login':
        return 'For your security, please confirm your password again.';
      case 'operation-not-allowed':
        return 'This sign-in method is not enabled yet.';
      default:
        return 'Something went wrong. Please try again.';
    }
  }
}
