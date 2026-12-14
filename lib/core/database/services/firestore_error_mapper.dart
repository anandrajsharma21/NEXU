import 'package:firebase_core/firebase_core.dart';

import '../models/database_failure.dart';

class FirestoreErrorMapper {
  FirestoreErrorMapper._();

  static DatabaseFailure map(FirebaseException exception) {
    final code = exception.code;

    return switch (code) {
      'permission-denied' => DatabaseFailure(
        type: DatabaseFailureType.permissionDenied,
        message: 'You do not have permission to perform this action.',
        code: code,
      ),

      'unauthenticated' => DatabaseFailure(
        type: DatabaseFailureType.unauthenticated,
        message: 'Your session has expired. Please sign in again.',
        code: code,
      ),

      'not-found' => DatabaseFailure(
        type: DatabaseFailureType.notFound,
        message: 'The requested information could not be found.',
        code: code,
      ),

      'already-exists' => DatabaseFailure(
        type: DatabaseFailureType.alreadyExists,
        message: 'This record already exists.',
        code: code,
      ),

      'unavailable' => DatabaseFailure(
        type: DatabaseFailureType.unavailable,
        message: 'Unable to connect to the database. Please try again.',
        code: code,
        isRetryable: true,
      ),

      'deadline-exceeded' => DatabaseFailure(
        type: DatabaseFailureType.timeout,
        message: 'The operation took too long. Please check its status.',
        code: code,
        isRetryable: true,
      ),

      'invalid-argument' => DatabaseFailure(
        type: DatabaseFailureType.invalidArgument,
        message: 'Some information is invalid.',
        code: code,
      ),

      'resource-exhausted' => DatabaseFailure(
        type: DatabaseFailureType.resourceExhausted,
        message: 'The service limit has been reached. Please try again later.',
        code: code,
      ),

      'aborted' => DatabaseFailure(
        type: DatabaseFailureType.conflict,
        message: 'The information was modified by another operation.',
        code: code,
        isRetryable: true,
      ),

      'failed-precondition' => DatabaseFailure(
        type: DatabaseFailureType.failedPrecondition,
        message: 'This operation cannot be completed right now.',
        code: code,
      ),

      'cancelled' => DatabaseFailure(
        type: DatabaseFailureType.cancelled,
        message: 'The operation was cancelled.',
        code: code,
      ),

      _ => DatabaseFailure(
        type: DatabaseFailureType.unknown,
        message: 'Something went wrong. Please try again.',
        code: code,
      ),
    };
  }
}
