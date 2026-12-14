import 'auth_user.dart';

// ==================================================
// AUTHENTICATION FAILURE
// ==================================================

class AuthFailure implements Exception {
  final String message;

  const AuthFailure(this.message);

  @override
  String toString() => message;
}

// ==================================================
// AUTHENTICATION REPOSITORY
// ==================================================

abstract class AuthRepository {
  // CURRENT USER

  AuthUser? get currentUser;

  // AUTHENTICATION STATE

  Stream<AuthUser?> get authStateChanges;

  // USER PROFILE CHANGES

  Stream<AuthUser?> get userChanges;

  // EMAIL AND PASSWORD SIGN IN

  Future<void> signIn({required String email, required String password});

  // GOOGLE SIGN IN

  Future<void> signInWithGoogle();

  // REGISTER ACCOUNT

  Future<void> register({
    required String name,
    required String email,
    required String password,
  });

  // RESET PASSWORD

  Future<void> resetPassword({required String email});

  Future<void> changePassword({
    required String uid,
    required String currentPassword,
    required String newPassword,
  });

  // SIGN OUT

  Future<void> signOut();
}
