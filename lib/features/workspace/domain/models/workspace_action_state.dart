enum WorkspaceOperation { none, creating, selecting, clearing }

class WorkspaceActionState {
  final WorkspaceOperation operation;
  final String? error;

  const WorkspaceActionState({
    this.operation = WorkspaceOperation.none,
    this.error,
  });

  bool get isLoading => operation != WorkspaceOperation.none;

  bool get isCreating => operation == WorkspaceOperation.creating;

  bool get isSelecting => operation == WorkspaceOperation.selecting;

  bool get isClearing => operation == WorkspaceOperation.clearing;

  bool get hasError => error != null;
}
