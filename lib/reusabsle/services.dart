import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

class FirebaseServices {
  final _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn.instance;

  static bool _googleInitialized = false;

  Future<void> _ensureGoogleInitialized() async {
    if (_googleInitialized) return;
    await _googleSignIn.initialize();
    _googleInitialized = true;
  }

  Future<void> signinWithGoogle() async {
    await _ensureGoogleInitialized();
    final GoogleSignInAccount googleSignInAccount =
        await _googleSignIn.authenticate();
    final GoogleSignInAuthentication googleSignInAuthentication =
        googleSignInAccount.authentication;
    final AuthCredential authCredential = GoogleAuthProvider.credential(
        idToken: googleSignInAuthentication.idToken);
    await _auth.signInWithCredential(authCredential);
  }

  Future<void> signout() async {
    await _auth.signOut();
    await _ensureGoogleInitialized();
    await _googleSignIn.signOut();
  }
}
