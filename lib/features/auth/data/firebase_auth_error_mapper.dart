import 'package:firebase_auth/firebase_auth.dart';

import '../domain/auth_repository.dart';

class FirebaseAuthErrorMapper {
  FirebaseAuthErrorMapper._();

  static AuthFailure map(FirebaseAuthException exception) {
    final message = switch (exception.code) {
      // ==============================================
      // EMAIL AND PASSWORD ERRORS
      // ==============================================

      'invalid-email' => 'Please enter a valid email address.',

      'user-not-found' ||
      'wrong-password' ||
      'invalid-credential' ||
      'invalid-login-credentials' => 'Incorrect email address or password.',

      'missing-email' => 'Please enter your email address.',

      'missing-password' => 'Please enter your password.',

      'weak-password' => 'Please choose a stronger password.',

      'email-already-in-use' =>
        'Unable to create this account. '
            'Try signing in or resetting your password.',

      // ==============================================
      // ACCOUNT ERRORS
      // ==============================================
      'user-disabled' =>
        'This account has been disabled. '
            'Please contact support.',

      'account-exists-with-different-credential' =>
        'An account already exists with this email. '
            'Please sign in using your original method.',

      'credential-already-in-use' =>
        'This credential is already connected '
            'to another account.',

      'provider-already-linked' =>
        'This sign-in method is already '
            'connected to your account.',

      'user-mismatch' =>
        'The selected account does not match '
            'your current account.',

      // ==============================================
      // GOOGLE SIGN-IN ERRORS
      // ==============================================
      'popup-closed-by-user' => 'Google Sign-in was cancelled.',

      'cancelled-popup-request' => 'Google Sign-in was cancelled.',

      'popup-blocked' =>
        'Please allow authentication popups '
            'in your browser and try again.',

      'unauthorized-domain' =>
        'This website is not authorized '
            'for Google Sign-in.',

      'web-context-canceled' => 'Authentication was cancelled.',

      'invalid-oauth-client-id' =>
        'Google Sign-in configuration is invalid. '
            'Please contact support.',

      'invalid-oauth-provider' =>
        'This authentication provider is unavailable.',

      'operation-not-supported-in-this-environment' =>
        'This sign-in method is not supported '
            'on your current device or browser.',

      // ==============================================
      // SESSION AND SECURITY ERRORS
      // ==============================================
      'requires-recent-login' =>
        'For your security, please sign in again '
            'before performing this action.',

      'user-token-expired' || 'invalid-user-token' =>
        'Your session has expired. '
            'Please sign in again.',

      'too-many-requests' =>
        'Too many attempts. Please wait '
            'a few minutes and try again.',

      // ==============================================
      // EMAIL VERIFICATION AND PASSWORD RESET
      // ==============================================
      'expired-action-code' =>
        'This link has expired. '
            'Please request a new link.',

      'invalid-action-code' => 'This link is invalid or has already been used.',

      'invalid-continue-uri' => 'Unable to open the authentication link.',

      'unauthorized-continue-uri' =>
        'This authentication link is not authorized.',

      // ==============================================
      // NETWORK ERRORS
      // ==============================================
      'network-request-failed' =>
        'Unable to connect. Please check '
            'your internet connection and try again.',

      'timeout' =>
        'The request took too long. '
            'Please try again.',

      // ==============================================
      // FIREBASE CONFIGURATION ERRORS
      // ==============================================
      'operation-not-allowed' =>
        'This sign-in method is currently unavailable.',

      'invalid-api-key' || 'app-not-authorized' || 'configuration-not-found' =>
        'Authentication is temporarily unavailable. '
            'Please contact support.',

      'internal-error' =>
        'An authentication service error occurred. '
            'Please try again later.',

      // ==============================================
      // DEFAULT ERROR
      // ==============================================
      _ => 'Authentication failed. Please try again.',
    };

    return AuthFailure(message);
  }
}
