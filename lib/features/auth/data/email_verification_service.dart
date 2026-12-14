import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/services/firebase_environment.dart';

import '../domain/auth_repository.dart';
import 'firebase_auth_error_mapper.dart';

class EmailVerificationService {
  final FirebaseAuth _auth;

  EmailVerificationService({FirebaseAuth? auth})
    : _auth = auth ?? FirebaseEnvironment.auth;

  // SEND VERIFICATION EMAIL

  Future<void> sendVerificationEmail() async {
    final user = _auth.currentUser;

    if (user == null) {
      throw const AuthFailure('Please sign in again.');
    }

    if (user.emailVerified) return;

    try {
      await user.sendEmailVerification();
    } on FirebaseAuthException catch (error) {
      throw FirebaseAuthErrorMapper.map(error);
    }
  }

  // REFRESH VERIFICATION STATUS

  Future<bool> checkVerification() async {
    final user = _auth.currentUser;

    if (user == null) {
      return false;
    }

    try {
      await user.reload();

      final refreshedUser = _auth.currentUser;

      if (refreshedUser == null || refreshedUser.uid != user.uid) {
        return false;
      }

      final verified = refreshedUser.emailVerified;

      if (verified) {
        await refreshedUser.getIdToken(true);
      }

      return verified;
    } on FirebaseAuthException catch (error) {
      throw FirebaseAuthErrorMapper.map(error);
    }
  }
}
