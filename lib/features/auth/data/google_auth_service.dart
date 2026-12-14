import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../core/services/firebase_environment.dart';

import '../domain/auth_repository.dart';
import 'firebase_auth_error_mapper.dart';

class GoogleAuthService {
  GoogleAuthService._();

  static final GoogleSignIn _googleSignIn = GoogleSignIn.instance;

  static Future<void>? _initialization;

  static bool get supportsSignIn =>
      kIsWeb || defaultTargetPlatform == TargetPlatform.android;

  // ==================================================
  // INITIALIZE GOOGLE SIGN-IN
  // ==================================================

  static Future<void> _initialize() async {
    try {
      await (_initialization ??= _googleSignIn.initialize());
    } catch (_) {
      _initialization = null;
      rethrow;
    }
  }

  // ==================================================
  // GOOGLE SIGN-IN
  // ==================================================

  static Future<void> signIn({FirebaseAuth? firebaseAuth}) async {
    final auth = firebaseAuth ?? FirebaseEnvironment.auth;

    try {
      // ==============================================
      // WEB AUTHENTICATION
      // ==============================================

      if (kIsWeb) {
        final provider = GoogleAuthProvider();

        provider.setCustomParameters({'prompt': 'select_account'});

        await auth.signInWithPopup(provider);

        return;
      }

      // ==============================================
      // CHECK PLATFORM SUPPORT
      // ==============================================

      if (!supportsSignIn) {
        throw const AuthFailure(
          'Google Sign-in is not available '
          'on this platform yet.',
        );
      }

      // ==============================================
      // INITIALIZE NATIVE GOOGLE SIGN-IN
      // ==============================================

      await _initialize();

      // ==============================================
      // SELECT GOOGLE ACCOUNT
      // ==============================================

      final account = await _googleSignIn.authenticate();

      // ==============================================
      // GET AUTHENTICATION TOKEN
      // ==============================================

      final authentication = account.authentication;

      final idToken = authentication.idToken;

      if (idToken == null) {
        throw const AuthFailure('Unable to authenticate your Google account.');
      }

      // ==============================================
      // CREATE FIREBASE CREDENTIAL
      // ==============================================

      final credential = GoogleAuthProvider.credential(idToken: idToken);

      // ==============================================
      // AUTHENTICATE WITH FIREBASE
      // ==============================================

      await auth.signInWithCredential(credential);

      // ==================================================
      // HANDLE GOOGLE SIGN-IN ERRORS
      // ==================================================
    } on GoogleSignInException catch (error) {
      final message = switch (error.code) {
        GoogleSignInExceptionCode.canceled => 'Google Sign-in was cancelled.',

        GoogleSignInExceptionCode.interrupted =>
          'Google Sign-in was interrupted. '
              'Please try again.',

        GoogleSignInExceptionCode.clientConfigurationError =>
          'Google Sign-in configuration is invalid. '
              'Please contact support.',

        GoogleSignInExceptionCode.providerConfigurationError =>
          'Google authentication is currently unavailable.',

        GoogleSignInExceptionCode.uiUnavailable =>
          'Unable to open the Google account selector.',

        _ =>
          'Unable to sign in with Google. '
              'Please try again.',
      };

      throw AuthFailure(message);

      // ==================================================
      // HANDLE FIREBASE AUTHENTICATION ERRORS
      // ==================================================
    } on FirebaseAuthException catch (error) {
      throw FirebaseAuthErrorMapper.map(error);
    }
  }

  // ==================================================
  // GOOGLE SIGN OUT
  // ==================================================

  static Future<void> signOut() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return;
    }

    await _initialize();

    await _googleSignIn.signOut();
  }
}
