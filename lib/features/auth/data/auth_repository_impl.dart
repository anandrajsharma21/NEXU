import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/services/firebase_environment.dart';

import '../domain/auth_repository.dart';
import '../domain/auth_user.dart';

import 'firebase_auth_error_mapper.dart';
import 'google_auth_service.dart';

class AuthRepositoryImpl implements AuthRepository {
  final FirebaseAuth _firebaseAuth;

  AuthRepositoryImpl({FirebaseAuth? firebaseAuth})
    : _firebaseAuth = firebaseAuth ?? FirebaseEnvironment.auth;

  // ==================================================
  // MAP FIREBASE USER
  // ==================================================

  AuthUser? _mapUser(User? user) {
    if (user == null) return null;

    return AuthUser(
      uid: user.uid,
      email: user.email,
      displayName: user.displayName,
      photoUrl: user.photoURL,
      emailVerified: user.emailVerified,
      hasPasswordProvider: user.providerData.any(
        (provider) => provider.providerId == 'password',
      ),
      createdAt: user.metadata.creationTime,
      lastSignInAt: user.metadata.lastSignInTime,
    );
  }

  // ==================================================
  // CURRENT USER
  // ==================================================

  @override
  AuthUser? get currentUser {
    return _mapUser(_firebaseAuth.currentUser);
  }

  // ==================================================
  // AUTHENTICATION STATE
  // ==================================================

  @override
  Stream<AuthUser?> get authStateChanges {
    return _firebaseAuth.authStateChanges().map(_mapUser);
  }

  // ==================================================
  // USER PROFILE CHANGES
  // ==================================================

  @override
  Stream<AuthUser?> get userChanges {
    return _firebaseAuth.userChanges().map(_mapUser);
  }

  // ==================================================
  // EMAIL AND PASSWORD SIGN IN
  // ==================================================

  @override
  Future<void> signIn({required String email, required String password}) async {
    try {
      await _firebaseAuth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } on FirebaseAuthException catch (error) {
      throw FirebaseAuthErrorMapper.map(error);
    }
  }

  // ==================================================
  // GOOGLE SIGN IN
  // ==================================================

  @override
  Future<void> signInWithGoogle() async {
    await GoogleAuthService.signIn(firebaseAuth: _firebaseAuth);
  }

  // ==================================================
  // REGISTER NEW ACCOUNT
  // ==================================================

  @override
  Future<void> register({
    required String name,
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _firebaseAuth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      final user = credential.user;

      if (user == null) {
        throw const AuthFailure('Unable to create your account.');
      }

      // UPDATE DISPLAY NAME

      try {
        await user.updateDisplayName(name.trim());
      } on FirebaseAuthException {
        // Profile can be updated later.
      }

      // SEND EMAIL VERIFICATION

      try {
        await user.sendEmailVerification();
      } on FirebaseAuthException {
        // Verification email can be resent
        // from the verification screen.
      }
    } on FirebaseAuthException catch (error) {
      throw FirebaseAuthErrorMapper.map(error);
    }
  }

  // ==================================================
  // RESET PASSWORD
  // ==================================================

  @override
  Future<void> resetPassword({required String email}) async {
    try {
      await _firebaseAuth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (error) {
      if (error.code == 'user-not-found') {
        return;
      }

      throw FirebaseAuthErrorMapper.map(error);
    }
  }

  // ==================================================
  // PASSWORD CHANGE
  @override
  Future<void> changePassword({
    required String uid,
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = _firebaseAuth.currentUser;
    final email = user?.email;
    if (user == null || user.uid != uid || email == null ||
        !user.providerData.any((provider) => provider.providerId == 'password')) {
      throw const AuthFailure('Sign in with your email and password first.');
    }
    if (newPassword.length < 8 || newPassword.length > 4096 ||
        newPassword == currentPassword) {
      throw const AuthFailure('Choose a different password with at least 8 characters.');
    }
    try {
      await user.reauthenticateWithCredential(EmailAuthProvider.credential(
        email: email, password: currentPassword,
      ));
      if (_firebaseAuth.currentUser?.uid != uid) {
        throw const AuthFailure('Your session changed. Please sign in again.');
      }
      await user.updatePassword(newPassword);
    } on FirebaseAuthException catch (error) {
      throw FirebaseAuthErrorMapper.map(error);
    }
  }

  // SECURE SIGN OUT
  // ==================================================

  @override
  Future<void> signOut() async {
    try {
      final user = _firebaseAuth.currentUser;

      final usedGoogle =
          user?.providerData.any(
            (provider) => provider.providerId == 'google.com',
          ) ??
          false;

      // CLEAR FIREBASE SESSION FIRST

      await _firebaseAuth.signOut();

      // CLEAR NATIVE GOOGLE SESSION

      if (usedGoogle) {
        try {
          await GoogleAuthService.signOut();
        } catch (_) {
          // Google cleanup failure must not
          // prevent Firebase logout.
        }
      }
    } on FirebaseAuthException catch (error) {
      throw FirebaseAuthErrorMapper.map(error);
    }
  }
}
