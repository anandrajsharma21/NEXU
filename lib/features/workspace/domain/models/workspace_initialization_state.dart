import 'workspace_access.dart';
import 'workspace_status.dart';

class WorkspaceInitializationState {
  final WorkspaceStatus status;

  final List<WorkspaceAccess> workspaces;

  final WorkspaceAccess? selectedWorkspace;

  final String? errorMessage;

  WorkspaceInitializationState({
    required this.status,
    List<WorkspaceAccess> workspaces = const [],
    this.selectedWorkspace,
    this.errorMessage,
  }) : workspaces = List.unmodifiable(workspaces);

  factory WorkspaceInitializationState.loading() {
    return WorkspaceInitializationState(status: WorkspaceStatus.loading);
  }

  factory WorkspaceInitializationState.unauthenticated() {
    return WorkspaceInitializationState(
      status: WorkspaceStatus.unauthenticated,
    );
  }

  factory WorkspaceInitializationState.verificationRequired() {
    return WorkspaceInitializationState(
      status: WorkspaceStatus.verificationRequired,
    );
  }

  factory WorkspaceInitializationState.noWorkspace() {
    return WorkspaceInitializationState(status: WorkspaceStatus.noWorkspace);
  }

  factory WorkspaceInitializationState.selectionRequired(
    List<WorkspaceAccess> workspaces,
  ) {
    return WorkspaceInitializationState(
      status: WorkspaceStatus.selectionRequired,
      workspaces: workspaces,
    );
  }

  factory WorkspaceInitializationState.ready({
    required WorkspaceAccess workspace,
    required List<WorkspaceAccess> workspaces,
  }) {
    return WorkspaceInitializationState(
      status: WorkspaceStatus.ready,
      selectedWorkspace: workspace,
      workspaces: workspaces,
    );
  }

  factory WorkspaceInitializationState.error(String message) {
    return WorkspaceInitializationState(
      status: WorkspaceStatus.error,
      errorMessage: message,
    );
  }

  bool get isLoading => status.isLoading;

  bool get isReady => status.isReady && selectedWorkspace != null;

  bool get hasError => status.hasError;

  bool get hasWorkspaces => workspaces.isNotEmpty;

  bool get hasMultipleWorkspaces => workspaces.length > 1;

  int get workspaceCount => workspaces.length;

  String? get organizationId => selectedWorkspace?.organizationId;

  String? get organizationName => selectedWorkspace?.name;
}
