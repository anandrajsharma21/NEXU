import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/models/database_failure.dart';
import '../../../../core/database/models/user_profile.dart';
import '../../../../core/security/app_permission.dart';
import '../../../../core/security/permission_service.dart';

import '../../../auth/presentation/providers/auth_session_provider.dart';

import '../../domain/models/organization.dart';
import '../../domain/models/organization_member.dart';
import '../../domain/models/workspace_access.dart';

import 'workspace_repository_provider.dart';

// ==================================================
// PROFILE INITIALIZATION
// ==================================================

final profileInitializationProvider = FutureProvider.autoDispose<void>((
  ref,
) async {
  final user = ref.watch(currentUserProvider);

  if (user == null || !user.emailVerified) {
    return;
  }

  final repository = ref.watch(userProfileRepositoryProvider);

  await repository.ensureProfile(user);
});

// ==================================================
// CURRENT USER PROFILE
// ==================================================

final userProfileProvider = StreamProvider.autoDispose<UserProfile?>((ref) {
  final user = ref.watch(currentUserProvider);

  if (user == null || !user.emailVerified) {
    return Stream<UserProfile?>.value(null);
  }

  final repository = ref.watch(userProfileRepositoryProvider);

  final initialization = ref.watch(profileInitializationProvider);

  return initialization.when(
    loading: () => const Stream<UserProfile?>.empty(),
    error: (error, stackTrace) => Stream<UserProfile?>.error(error, stackTrace),
    data: (_) => repository.watchProfile(user.uid),
  );
});
// ==================================================
// WORKSPACE REFERENCES
// ==================================================

final workspaceIdsProvider = StreamProvider.autoDispose<List<String>>((ref) {
  final user = ref.watch(currentUserProvider);

  if (user == null || !user.emailVerified) {
    return Stream.value(<String>[]);
  }

  return ref.watch(membershipRepositoryProvider).watchWorkspaceIds(user.uid);
});

// ==================================================
// AVAILABLE WORKSPACES
// ==================================================

final availableWorkspacesProvider =
    FutureProvider.autoDispose<List<WorkspaceAccess>>((ref) async {
      final user = ref.watch(currentUserProvider);

      if (user == null || !user.emailVerified) {
        return <WorkspaceAccess>[];
      }

      final repository = ref.watch(membershipRepositoryProvider);

      final ids = await ref.watch(workspaceIdsProvider.future).timeout(
        const Duration(seconds: 15),
        onTimeout: () => throw const DatabaseFailure(
          type: DatabaseFailureType.unavailable,
          message: 'Connect to the internet to load your businesses.',
        ),
      );
      if (!ref.mounted) return <WorkspaceAccess>[];
      return repository.getWorkspaces(user.uid, ids);
    });

// ==================================================
// SELECTED ORGANIZATION ID
// ==================================================

final selectedOrganizationIdProvider = Provider.autoDispose<String?>((ref) {
  final profile = ref.watch(userProfileProvider);

  if (profile.isLoading || profile.hasError) {
    return null;
  }

  return profile.asData?.value?.defaultOrganizationId;
});

// ==================================================
// CURRENT ORGANIZATION
// ==================================================

final currentOrganizationProvider = StreamProvider.autoDispose<Organization?>((
  ref,
) {
  final organizationId = ref.watch(selectedOrganizationIdProvider);

  if (organizationId == null) {
    return Stream.value(null);
  }

  return ref
      .watch(organizationRepositoryProvider)
      .watchOrganization(organizationId);
});

// ==================================================
// CURRENT MEMBERSHIP
// ==================================================

final currentMembershipProvider =
    StreamProvider.autoDispose<OrganizationMember?>((ref) {
      final user = ref.watch(currentUserProvider);

      final organizationId = ref.watch(selectedOrganizationIdProvider);

      if (user == null || !user.emailVerified || organizationId == null) {
        return Stream.value(null);
      }

      return ref
          .watch(membershipRepositoryProvider)
          .watchMembership(organizationId: organizationId, uid: user.uid);
    });

// ==================================================
// CURRENT WORKSPACE
// ==================================================

final currentWorkspaceProvider = Provider.autoDispose<WorkspaceAccess?>((ref) {
  final user = ref.watch(currentUserProvider);

  final organizationState = ref.watch(currentOrganizationProvider);

  final membershipState = ref.watch(currentMembershipProvider);

  if (organizationState.isLoading ||
      organizationState.hasError ||
      membershipState.isLoading ||
      membershipState.hasError) {
    return null;
  }

  final organization = organizationState.asData?.value;

  final member = membershipState.asData?.value;

  if (!PermissionService.hasValidAccess(
    user: user,
    organization: organization,
    member: member,
  )) {
    return null;
  }

  return WorkspaceAccess(organization: organization!, member: member!);
});

// ==================================================
// CURRENT PERMISSIONS
// ==================================================

final currentPermissionsProvider = Provider.autoDispose<Set<AppPermission>>((
  ref,
) {
  final user = ref.watch(currentUserProvider);

  final workspace = ref.watch(currentWorkspaceProvider);

  return PermissionService.getPermissions(
    user: user,
    organization: workspace?.organization,
    member: workspace?.member,
  );
});

// ==================================================
// CHECK INDIVIDUAL PERMISSION
// ==================================================

final hasPermissionProvider = Provider.autoDispose.family<bool, AppPermission>((
  ref,
  permission,
) {
  final permissions = ref.watch(currentPermissionsProvider);

  return permissions.contains(permission);
});
