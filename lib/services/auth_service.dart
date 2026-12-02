import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AuthService {
  Future<void>? _googleInitialization;

  User? get currentUser =>
      Firebase.apps.isEmpty ? null : FirebaseAuth.instance.currentUser;

  FirebaseAuth get _auth {
    if (Firebase.apps.isEmpty) {
      throw FirebaseAuthException(code: 'not-initialized');
    }
    return FirebaseAuth.instance;
  }

  Future<String> signIn({
    required String email,
    required String password,
  }) async {
    final result = await _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    return _idToken(result);
  }

  Future<String?> signInWithGoogle() async {
    final auth = _auth;
    if (kIsWeb) {
      try {
        return await _idToken(await auth.signInWithPopup(GoogleAuthProvider()));
      } on FirebaseAuthException catch (error) {
        if (error.code == 'popup-closed-by-user') return null;
        rethrow;
      }
    }

    final google = GoogleSignIn.instance;
    const serverClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');
    const iosClientId = String.fromEnvironment('GOOGLE_IOS_CLIENT_ID');
    try {
      await (_googleInitialization ??= google.initialize(
        serverClientId: serverClientId.isEmpty ? null : serverClientId,
        clientId:
            defaultTargetPlatform == TargetPlatform.iOS &&
                iosClientId.isNotEmpty
            ? iosClientId
            : null,
      ));
      final account = await google.authenticate();
      final googleIdToken = account.authentication.idToken;
      if (googleIdToken == null || googleIdToken.isEmpty) {
        throw FirebaseAuthException(code: 'invalid-credential');
      }
      final credential = GoogleAuthProvider.credential(idToken: googleIdToken);
      return await _idToken(await auth.signInWithCredential(credential));
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) return null;
      rethrow;
    }
  }

  Future<String?> signInWithGitHub() async {
    final auth = _auth;
    final provider = GithubAuthProvider()..addScope('user:email');
    try {
      final result = kIsWeb
          ? await auth.signInWithPopup(provider)
          : await auth.signInWithProvider(provider);
      if (result.user?.email?.trim().isNotEmpty != true) {
        throw FirebaseAuthException(code: 'github-email-required');
      }
      return await _idToken(result);
    } on FirebaseAuthException catch (error) {
      if (error.code == 'popup-closed-by-user' ||
          error.code == 'web-context-canceled' ||
          error.code == 'web-context-cancelled') {
        return null;
      }
      rethrow;
    }
  }

  Future<String> _idToken(UserCredential result) async {
    final token = await result.user?.getIdToken(true);
    if (token == null || token.isEmpty) {
      throw FirebaseAuthException(code: 'invalid-credential');
    }
    return token;
  }

  Future<void> register({
    required String email,
    required String password,
  }) async {
    await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    // El registro no permite saltarse el login ni acceder al catálogo.
    await _auth.signOut();
  }

  Future<void> resetPassword(String email) =>
      _auth.sendPasswordResetEmail(email: email);

  Future<void> signOut() async {
    await _auth.signOut();
    final initialized = _googleInitialization;
    if (initialized != null) {
      await initialized;
      await GoogleSignIn.instance.signOut();
    }
  }
}
