import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/auth_repository_impl.dart';
import '../../domain/auth_repository.dart';

// ==================================================
// AUTH REPOSITORY PROVIDER
// ==================================================

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepositoryImpl();
});

// ==================================================
// AUTH CONTROLLER PROVIDER
// ==================================================

final authProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);

// ==================================================
// AUTHENTICATION STATE
// ==================================================

class AuthState {
  final bool isLoading;
  final String? error;
  final String? operation;

  const AuthState({this.isLoading = false, this.error, this.operation});

  bool get isGoogleLoading => isLoading && operation == 'google';

  bool get isLoginLoading => isLoading && operation == 'login';

  bool get isRegisterLoading => isLoading && operation == 'register';

  bool get isResetPasswordLoading => isLoading && operation == 'resetPassword';

  bool get isLogoutLoading => isLoading && operation == 'logout';
}

// ==================================================
// AUTHENTICATION CONTROLLER
// ==================================================

class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() {
    return const AuthState();
  }

  AuthRepository get _repository => ref.read(authRepositoryProvider);

  // ==================================================
  // COMMON EXECUTION HANDLER
  // ==================================================

  Future<bool> _execute(
    Future<void> Function() action, {
    required String operation,
  }) async {
    // Prevent duplicate authentication requests.

    if (state.isLoading) {
      return false;
    }

    state = AuthState(isLoading: true, operation: operation);

    try {
      await action();

      if (ref.mounted) {
        state = const AuthState();
      }

      return true;
    } on AuthFailure catch (error) {
      if (ref.mounted) {
        state = AuthState(error: error.message);
      }

      return false;
    } catch (_) {
      if (ref.mounted) {
        state = const AuthState(
          error: 'Something went wrong. Please try again.',
        );
      }

      return false;
    }
  }

  // ==================================================
  // EMAIL AND PASSWORD SIGN IN
  // ==================================================

  Future<bool> signIn({required String email, required String password}) {
    return _execute(
      () => _repository.signIn(email: email.trim(), password: password),
      operation: 'login',
    );
  }

  // ==================================================
  // GOOGLE SIGN IN
  // ==================================================

  Future<bool> signInWithGoogle() {
    return _execute(_repository.signInWithGoogle, operation: 'google');
  }

  // ==================================================
  // REGISTER NEW ACCOUNT
  // ==================================================

  Future<bool> register({
    required String name,
    required String email,
    required String password,
  }) {
    return _execute(
      () => _repository.register(
        name: name.trim(),
        email: email.trim(),
        password: password,
      ),
      operation: 'register',
    );
  }

  // ==================================================
  // RESET PASSWORD
  // ==================================================

  Future<bool> resetPassword({required String email}) {
    return _execute(
      () => _repository.resetPassword(email: email.trim()),
      operation: 'resetPassword',
    );
  }

  // ==================================================
  // SIGN OUT
  // ==================================================

  Future<bool> signOut() {
    return _execute(_repository.signOut, operation: 'logout');
  }

  // ==================================================
  // CLEAR AUTHENTICATION ERROR
  // ==================================================

  void clearError() {
    if (!state.isLoading) {
      state = const AuthState();
    }
  }
}
