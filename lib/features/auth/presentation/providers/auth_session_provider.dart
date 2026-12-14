import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/auth_user.dart';
import 'auth_provider.dart';

final authSessionProvider = StreamProvider<AuthUser?>((ref) {
  final repository = ref.watch(authRepositoryProvider);

  return repository.userChanges;
});

final authUserProvider = Provider<AsyncValue<AuthUser?>>((ref) {
  return ref.watch(authSessionProvider);
});

final currentUserProvider = Provider<AuthUser?>((ref) {
  return ref.watch(authUserProvider).asData?.value;
});

enum AuthSessionStatus { loading, authenticated, unauthenticated, error }

final authSessionStatusProvider = Provider<AuthSessionStatus>((ref) {
  final session = ref.watch(authSessionProvider);

  return session.when(
    data: (user) {
      return user == null
          ? AuthSessionStatus.unauthenticated
          : AuthSessionStatus.authenticated;
    },

    loading: () {
      return AuthSessionStatus.loading;
    },

    error: (error, stackTrace) {
      return AuthSessionStatus.error;
    },
  );
});

final isEmailVerifiedProvider = Provider<bool>((ref) {
  final user = ref.watch(currentUserProvider);

  return user?.emailVerified ?? false;
});
