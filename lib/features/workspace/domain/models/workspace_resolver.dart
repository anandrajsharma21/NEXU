import 'workspace_access.dart';
import 'workspace_initialization_state.dart';

class WorkspaceResolver {
  const WorkspaceResolver._();

  static WorkspaceInitializationState resolve({
    required List<WorkspaceAccess> workspaces,
    required String? defaultOrganizationId,
  }) {
    final uniqueWorkspaces = <String, WorkspaceAccess>{};

    for (final workspace in workspaces) {
      if (workspace.isAccessible) {
        uniqueWorkspaces[workspace.organizationId] = workspace;
      }
    }

    final accessibleWorkspaces = uniqueWorkspaces.values.toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    if (accessibleWorkspaces.isEmpty) {
      return WorkspaceInitializationState.noWorkspace();
    }

    if (defaultOrganizationId != null) {
      final selected = uniqueWorkspaces[defaultOrganizationId];

      if (selected != null) {
        return WorkspaceInitializationState.ready(
          workspace: selected,
          workspaces: accessibleWorkspaces,
        );
      }
    }

    return WorkspaceInitializationState.selectionRequired(accessibleWorkspaces);
  }
}
