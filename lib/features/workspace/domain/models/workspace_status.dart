enum WorkspaceStatus {
  unauthenticated,
  verificationRequired,
  loading,
  noWorkspace,
  selectionRequired,
  ready,
  error;

  bool get isLoading => this == WorkspaceStatus.loading;

  bool get isReady => this == WorkspaceStatus.ready;

  bool get hasError => this == WorkspaceStatus.error;

  bool get requiresCreation => this == WorkspaceStatus.noWorkspace;

  bool get requiresSelection => this == WorkspaceStatus.selectionRequired;

  bool get requiresAuthentication => this == WorkspaceStatus.unauthenticated;

  bool get requiresVerification => this == WorkspaceStatus.verificationRequired;
}
