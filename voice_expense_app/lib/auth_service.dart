import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _google = GoogleSignIn();

  /// Returns null if the person closed the account picker.
  Future<User?> signInWithGoogle() async {
    final account = await _google.signIn();
    if (account == null) return null;
    final google = await account.authentication;
    final result = await _auth.signInWithCredential(
      GoogleAuthProvider.credential(
        accessToken: google.accessToken,
        idToken: google.idToken,
      ),
    );
    return result.user;
  }

  Future<void> signOut() async {
    await _auth.signOut();
    try {
      await _google.signOut();
    } catch (e) {
      debugPrint('Google sign-out failed: $e'); // already out of Firebase
    }
  }
}
