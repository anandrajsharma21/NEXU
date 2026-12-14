enum DatabaseFailureType {
  permissionDenied,
  unauthenticated,
  notFound,
  alreadyExists,
  unavailable,
  timeout,
  invalidArgument,
  resourceExhausted,
  conflict,
  failedPrecondition,
  cancelled,
  unknown,
}

class DatabaseFailure implements Exception {
  final DatabaseFailureType type;
  final String message;
  final String? code;
  final bool isRetryable;

  const DatabaseFailure({
    required this.type,
    required this.message,
    this.code,
    this.isRetryable = false,
  });

  bool get isPermissionDenied => type == DatabaseFailureType.permissionDenied;

  bool get isUnauthenticated => type == DatabaseFailureType.unauthenticated;

  bool get isNotFound => type == DatabaseFailureType.notFound;

  bool get isConflict => type == DatabaseFailureType.conflict;

  @override
  String toString() => message;
}
