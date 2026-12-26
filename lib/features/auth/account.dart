import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

class Account {
  Account._(this.auth);
  final FirebaseAuth? auth;
  static Future<Account> open() async {
    const key = String.fromEnvironment('FIREBASE_API_KEY');
    if (key.isEmpty) return Account._(null);
    try {
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: key,
          appId: String.fromEnvironment('FIREBASE_APP_ID'),
          messagingSenderId: String.fromEnvironment('FIREBASE_SENDER_ID'),
          projectId: String.fromEnvironment('FIREBASE_PROJECT_ID'),
          authDomain: String.fromEnvironment('FIREBASE_AUTH_DOMAIN'),
        ),
      );
      if (!kIsWeb) {
        await GoogleSignIn.instance.initialize(
          serverClientId: const String.fromEnvironment('GOOGLE_WEB_CLIENT_ID'),
          clientId: defaultTargetPlatform == TargetPlatform.iOS
              ? const String.fromEnvironment('GOOGLE_IOS_CLIENT_ID')
              : null,
        );
      }
      return Account._(FirebaseAuth.instance);
    } catch (_) {
      return Account._(null);
    }
  }

  Stream<String?> get sessions =>
      auth?.authStateChanges().map(
        (u) =>
            u != null && u.providerData.any((p) => p.providerId == 'google.com')
            ? u.uid
            : null,
      ) ??
      Stream.value(null);
  Future<void> login() async {
    if (kIsWeb) {
      await auth!.signInWithPopup(GoogleAuthProvider());
    } else {
      final user = await GoogleSignIn.instance.authenticate();
      await auth!.signInWithCredential(
        GoogleAuthProvider.credential(idToken: user.authentication.idToken),
      );
    }
  }

  Future<void> logout() async {
    await auth!.signOut();
    if (!kIsWeb) await GoogleSignIn.instance.signOut();
  }
}
