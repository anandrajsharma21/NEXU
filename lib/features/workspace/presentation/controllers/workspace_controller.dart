import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/models/database_failure.dart';

import '../../../auth/presentation/providers/auth_session_provider.dart';

import '../../domain/models/business_type.dart';
import '../../domain/models/workspace_action_state.dart';

import '../providers/workspace_provider.dart';
import '../providers/workspace_repository_provider.dart';

final workspaceControllerProvider =
    NotifierProvider<WorkspaceController, WorkspaceActionState>(
      WorkspaceController.new,
    );

class WorkspaceController extends Notifier<WorkspaceActionState> {
  @override
  WorkspaceActionState build() {
    ref.watch(currentUserProvider.select((user) => user?.uid));

    return const WorkspaceActionState();
  }

  // ==========================================
  // CREATE BUSINESS
  // ==========================================

  Future<String?> createWorkspace({
    required String name,
    required BusinessType businessType,
    String? legalName,
    String? email,
    String? phone,
    String? address,
    String? gstin,
  }) async {
    if (state.isLoading) return null;

    final user = ref.read(currentUserProvider);

    if (user == null || !user.emailVerified) {
      state = const WorkspaceActionState(
        error: 'Please verify your account first.',
      );

      return null;
    }

    state = const WorkspaceActionState(operation: WorkspaceOperation.creating);

    try {
      final profileRepository = ref.read(userProfileRepositoryProvider);

      final organizationRepository = ref.read(organizationRepositoryProvider);

      await profileRepository.ensureProfile(user);

      if (!_isCurrentUser(user.uid)) {
        return null;
      }

      final organizationId = await organizationRepository.createOrganization(
        owner: user,
        name: name.trim(),
        businessType: businessType,
        legalName: legalName,
        email: email,
        phone: phone,
        address: address,
        gstin: gstin,
      );

      if (!_isCurrentUser(user.uid)) {
        return null;
      }

      _refreshWorkspaces();

      state = const WorkspaceActionState();

      return organizationId;
    } catch (error) {
      if (_isCurrentUser(user.uid)) {
        state = WorkspaceActionState(error: _message(error));
      }

      return null;
    }
  }

  // ==========================================
  // SELECT OR SWITCH BUSINESS
  // ==========================================

  Future<bool> selectWorkspace(String organizationId) async {
    if (state.isLoading) return false;

    final user = ref.read(currentUserProvider);

    if (user == null || !user.emailVerified) {
      state = const WorkspaceActionState(error: 'Authentication is required.');

      return false;
    }

    if (organizationId.trim().isEmpty) {
      state = const WorkspaceActionState(error: 'Invalid workspace.');

      return false;
    }

    state = const WorkspaceActionState(operation: WorkspaceOperation.selecting);

    try {
      final repository = ref.read(userProfileRepositoryProvider);

      await repository.setDefaultOrganization(
        uid: user.uid,
        organizationId: organizationId,
      );

      if (!_isCurrentUser(user.uid)) {
        return false;
      }

      _refreshWorkspaces();

      state = const WorkspaceActionState();

      return true;
    } catch (error) {
      if (_isCurrentUser(user.uid)) {
        state = WorkspaceActionState(error: _message(error));
      }

      return false;
    }
  }

  // ==========================================
  // CLEAR SELECTED BUSINESS
  // ==========================================

  Future<bool> clearSelection() async {
    if (state.isLoading) return false;

    final user = ref.read(currentUserProvider);

    if (user == null || !user.emailVerified) {
      return false;
    }

    state = const WorkspaceActionState(operation: WorkspaceOperation.clearing);

    try {
      final repository = ref.read(userProfileRepositoryProvider);

      await repository.clearDefaultOrganization(user.uid);

      if (!_isCurrentUser(user.uid)) {
        return false;
      }

      _refreshWorkspaces();

      state = const WorkspaceActionState();

      return true;
    } catch (error) {
      if (_isCurrentUser(user.uid)) {
        state = WorkspaceActionState(error: _message(error));
      }

      return false;
    }
  }

  // ==========================================
  // RETRY AND REFRESH
  // ==========================================

  void retry() {
    if (state.isLoading) return;

    state = const WorkspaceActionState();

    ref.invalidate(profileInitializationProvider);

    _refreshWorkspaces();
  }

  void clearError() {
    if (state.isLoading) return;

    state = const WorkspaceActionState();
  }

  void _refreshWorkspaces() {
    ref.invalidate(userProfileProvider);

    ref.invalidate(workspaceIdsProvider);

    ref.invalidate(availableWorkspacesProvider);

    ref.invalidate(currentOrganizationProvider);

    ref.invalidate(currentMembershipProvider);

    ref.invalidate(currentWorkspaceProvider);
  }

  bool _isCurrentUser(String uid) {
    return ref.mounted && ref.read(currentUserProvider)?.uid == uid;
  }

  String _message(Object error) {
    if (error is DatabaseFailure) {
      return error.message;
    }

    if (error is ArgumentError) {
      return 'Please check the business details.';
    }

    return 'Unable to complete the operation. '
        'Please try again.';
  }
}
