import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/database_provider.dart';

import '../../data/user_profile_repository_impl.dart';
import '../../data/organization_repository_impl.dart';
import '../../data/membership_repository_impl.dart';

import '../../domain/user_profile_repository.dart';
import '../../domain/organization_repository.dart';
import '../../domain/membership_repository.dart';

final userProfileRepositoryProvider = Provider<UserProfileRepository>((ref) {
  return UserProfileRepositoryImpl(
    service: ref.watch(firestoreServiceProvider),
  );
});

final organizationRepositoryProvider = Provider<OrganizationRepository>((ref) {
  return OrganizationRepositoryImpl(
    service: ref.watch(firestoreServiceProvider),
  );
});

final membershipRepositoryProvider = Provider<MembershipRepository>((ref) {
  return MembershipRepositoryImpl(service: ref.watch(firestoreServiceProvider));
});
