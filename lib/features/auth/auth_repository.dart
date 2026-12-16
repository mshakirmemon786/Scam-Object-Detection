/// The signed-in user, independent of any backend.
class AppUser {
  const AppUser({
    required this.uid,
    required this.email,
    this.displayName,
    this.usesPassword = true,
    this.usesGoogle = false,
  });

  final String uid;
  final String? email;
  final String? displayName;
  final bool usesPassword;
  final bool usesGoogle;

  String get nameOrEmail {
    final n = displayName?.trim();
    if (n != null && n.isNotEmpty) return n;
    return email ?? 'Account';
  }
}

/// A readable, user-facing auth error.
class AuthFailure implements Exception {
  const AuthFailure(this.message, {this.code = 'unknown', this.cancelled = false});

  /// Message safe to show to the user.
  final String message;
  final String code;

  /// User dismissed a sign-in sheet; show nothing.
  final bool cancelled;

  bool get needsRecentLogin => code == 'requires-recent-login';

  @override
  String toString() => 'AuthFailure($code): $message';
}

abstract class AuthRepository {
  AppUser? get currentUser;
  Stream<AppUser?> authStateChanges();

  Future<void> signIn({required String email, required String password});
  Future<void> signUp({
    required String name,
    required String email,
    required String password,
  });
  Future<void> sendPasswordReset(String email);
  Future<void> signInWithGoogle();
  Future<void> signOut();

  /// Needed before deleting an account when the last sign-in is old.
  Future<void> reauthenticateWithPassword(String password);
  Future<void> reauthenticateWithGoogle();
  Future<void> deleteAccount();
}
