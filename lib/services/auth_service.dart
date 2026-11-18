import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

class AuthService {
  Future<void> signIn({required String email, required String password}) async {
    if (Firebase.apps.isEmpty) {
      throw FirebaseAuthException(code: 'not-initialized');
    }
    await FirebaseAuth.instance.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
  }

  Future<void> signOut() => FirebaseAuth.instance.signOut();
}
