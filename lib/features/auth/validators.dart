/// Form validators. Return null when valid, otherwise a readable message.
class Validators {
  Validators._();

  static final RegExp _email =
      RegExp(r'^[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}$');

  static String? name(String? v) {
    final s = v?.trim() ?? '';
    if (s.isEmpty) return 'Enter your name.';
    if (s.length < 2) return 'Name is too short.';
    return null;
  }

  static String? email(String? v) {
    final s = v?.trim() ?? '';
    if (s.isEmpty) return 'Enter your email.';
    if (!_email.hasMatch(s)) return 'Enter a valid email, like name@example.com.';
    return null;
  }

  /// Login: only require something; the server decides if it is right.
  static String? passwordRequired(String? v) {
    if (v == null || v.isEmpty) return 'Enter your password.';
    return null;
  }

  /// Signup: at least 8 characters, with a letter and a number.
  static String? newPassword(String? v) {
    final s = v ?? '';
    if (s.isEmpty) return 'Create a password.';
    if (s.length < 8) return 'Use at least 8 characters.';
    if (!RegExp(r'[A-Za-z]').hasMatch(s) || !RegExp(r'\d').hasMatch(s)) {
      return 'Use at least one letter and one number.';
    }
    return null;
  }

  static String? Function(String?) confirmPassword(String Function() original) =>
      (v) {
        if (v == null || v.isEmpty) return 'Repeat your password.';
        if (v != original()) return 'Passwords do not match.';
        return null;
      };
}
