import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/models/database_failure.dart';

import '../../../auth/presentation/providers/auth_session_provider.dart';

import '../../domain/models/workspace_initialization_state.dart';
import '../../domain/models/workspace_resolver.dart';

import 'workspace_provider.dart';

final workspaceInitializationProvider =
    Provider.autoDispose<WorkspaceInitializationState>((ref) {
      final session = ref.watch(authSessionProvider);

      return session.when(
        skipLoadingOnRefresh: false,
        skipLoadingOnReload: false,

        loading: () => WorkspaceInitializationState.loading(),

        error: (error, stackTrace) => WorkspaceInitializationState.error(
          'Unable to restore your session.',
        ),

        data: (user) {
          if (user == null) {
            return WorkspaceInitializationState.unauthenticated();
          }

          if (!user.emailVerified) {
            return WorkspaceInitializationState.verificationRequired();
          }

          final profileAsync = ref.watch(userProfileProvider);

          final workspacesAsync = ref.watch(availableWorkspacesProvider);

          if (profileAsync.hasError) {
            return WorkspaceInitializationState.error(
              _errorMessage(profileAsync.error),
            );
          }

          if (workspacesAsync.hasError) {
            return WorkspaceInitializationState.error(
              _errorMessage(workspacesAsync.error),
            );
          }

          if (profileAsync.isLoading || workspacesAsync.isLoading) {
            return WorkspaceInitializationState.loading();
          }

          final profile = profileAsync.asData?.value;
          final workspaces = workspacesAsync.asData?.value;

          if (profile == null || workspaces == null) {
            return WorkspaceInitializationState.error(
              'Unable to load your business profile.',
            );
          }

          final result = WorkspaceResolver.resolve(
            workspaces: workspaces,
            defaultOrganizationId: profile.defaultOrganizationId,
          );

          if (!result.isReady) {
            return result;
          }

          // Check asynchronous organization and membership
          // providers before reading the resolved workspace.

          final organizationAsync = ref.watch(currentOrganizationProvider);

          final membershipAsync = ref.watch(currentMembershipProvider);

          final accessWasRevoked = [
            organizationAsync.error,
            membershipAsync.error,
          ].whereType<DatabaseFailure>().any(
            (failure) => failure.isPermissionDenied || failure.isNotFound,
          );
          if (accessWasRevoked) {
            final remaining = workspaces.where(
              (entry) => entry.organizationId != result.organizationId,
            ).toList();
            return WorkspaceResolver.resolve(
              workspaces: remaining,
              defaultOrganizationId: null,
            );
          }

          if (organizationAsync.hasError) {
            return WorkspaceInitializationState.error(
              _errorMessage(organizationAsync.error),
            );
          }

          if (membershipAsync.hasError) {
            return WorkspaceInitializationState.error(
              _errorMessage(membershipAsync.error),
            );
          }

          if (organizationAsync.isLoading || membershipAsync.isLoading) {
            return WorkspaceInitializationState.loading();
          }

          // This provider returns WorkspaceAccess?,
          // not AsyncValue<WorkspaceAccess?>.

          final selected = ref.watch(currentWorkspaceProvider);

          if (selected == null ||
              !selected.isAccessible ||
              selected.member.userId != user.uid ||
              selected.organizationId != result.organizationId) {
            final remainingWorkspaces = result.workspaces
                .where(
                  (workspace) =>
                      workspace.organizationId != result.organizationId,
                )
                .toList();

            if (remainingWorkspaces.isEmpty) {
              return WorkspaceInitializationState.noWorkspace();
            }

            return WorkspaceInitializationState.selectionRequired(
              remainingWorkspaces,
            );
          }

          return WorkspaceInitializationState.ready(
            workspace: selected,
            workspaces: result.workspaces,
          );
        },
      );
    });

String _errorMessage(Object? error) {
  if (error is DatabaseFailure) {
    return error.message;
  }

  return 'Unable to load your workspace. '
      'Please try again.';
}
