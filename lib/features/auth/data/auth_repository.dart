import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../core/constants.dart';

class AuthRepository {
  AuthRepository({FirebaseAuth? firebaseAuth})
    : _firebaseAuth = firebaseAuth ?? FirebaseAuth.instance;

  final FirebaseAuth _firebaseAuth;
  GoogleSignInAccount? _lastGoogleAccount;

  Stream<User?> authStateChanges() => _firebaseAuth.authStateChanges();

  User? get currentUser => _firebaseAuth.currentUser;

  Future<UserCredential?> signInWithGoogle() async {
    try {
      final account = await GoogleSignIn.instance.authenticate(
        scopeHint: const ['email', 'profile', gmailModifyScope],
      );
      _lastGoogleAccount = account;

      final auth = account.authentication;
      final headers = await account.authorizationClient.authorizationHeaders(
        const [gmailModifyScope],
        promptIfNecessary: true,
      );

      final credential = GoogleAuthProvider.credential(
        idToken: auth.idToken,
        accessToken: headers?['Authorization']?.replaceFirst('Bearer ', ''),
      );
      return _firebaseAuth.signInWithCredential(credential);
    } on FirebaseException catch (error) {
      debugPrint('Google sign-in failed: ${error.message}');
      rethrow;
    }
  }

  Future<Map<String, String>> getGmailAuthHeaders() async {
    var account = _lastGoogleAccount;
    account ??= await GoogleSignIn.instance.attemptLightweightAuthentication();
    account ??= await GoogleSignIn.instance.authenticate(
      scopeHint: const [gmailModifyScope],
    );
    _lastGoogleAccount = account;

    final headers = await account.authorizationClient.authorizationHeaders(
      const [gmailModifyScope],
      promptIfNecessary: true,
    );

    if (headers == null) {
      throw StateError('Gmail permission was not granted.');
    }
    return headers;
  }

  Future<void> signOut() async {
    _lastGoogleAccount = null;
    await Future.wait([
      _firebaseAuth.signOut(),
      GoogleSignIn.instance.signOut(),
    ]);
  }
}
