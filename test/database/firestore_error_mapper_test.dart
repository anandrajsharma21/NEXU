import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nexu/core/database/models/database_failure.dart';
import 'package:nexu/core/database/services/firestore_error_mapper.dart';

void main() {
  DatabaseFailure mapError(String code) {
    return FirestoreErrorMapper.map(
      FirebaseException(
        plugin: 'cloud_firestore',
        code: code,
        message: 'Internal Firebase error details',
      ),
    );
  }

  group('FirestoreErrorMapper', () {
    test('maps permission denied', () {
      final failure = mapError('permission-denied');

      expect(failure.type, DatabaseFailureType.permissionDenied);

      expect(failure.isPermissionDenied, isTrue);
      expect(failure.isRetryable, isFalse);
    });

    test('maps unauthenticated', () {
      final failure = mapError('unauthenticated');

      expect(failure.isUnauthenticated, isTrue);
    });

    test('maps missing document', () {
      final failure = mapError('not-found');

      expect(failure.isNotFound, isTrue);
    });

    test('maps duplicate document', () {
      final failure = mapError('already-exists');

      expect(failure.type, DatabaseFailureType.alreadyExists);
    });

    test('maps unavailable service', () {
      final failure = mapError('unavailable');

      expect(failure.type, DatabaseFailureType.unavailable);

      expect(failure.isRetryable, isTrue);
    });

    test('maps timeout', () {
      final failure = mapError('deadline-exceeded');

      expect(failure.type, DatabaseFailureType.timeout);

      expect(failure.isRetryable, isTrue);
    });

    test('maps invalid argument', () {
      final failure = mapError('invalid-argument');

      expect(failure.type, DatabaseFailureType.invalidArgument);
    });

    test('maps resource exhausted', () {
      final failure = mapError('resource-exhausted');

      expect(failure.type, DatabaseFailureType.resourceExhausted);
    });

    test('maps transaction conflict', () {
      final failure = mapError('aborted');

      expect(failure.isConflict, isTrue);
      expect(failure.isRetryable, isTrue);
    });

    test('maps failed precondition', () {
      final failure = mapError('failed-precondition');

      expect(failure.type, DatabaseFailureType.failedPrecondition);
    });

    test('maps cancelled operation', () {
      final failure = mapError('cancelled');

      expect(failure.type, DatabaseFailureType.cancelled);
    });

    test('maps unknown errors safely', () {
      final failure = mapError('unknown-error');

      expect(failure.type, DatabaseFailureType.unknown);
    });

    test('does not expose internal Firebase message', () {
      final failure = mapError('permission-denied');

      expect(
        failure.message,
        isNot(contains('Internal Firebase error details')),
      );
    });

    test('preserves original error code', () {
      final failure = mapError('permission-denied');

      expect(failure.code, 'permission-denied');
    });

    test('toString returns friendly message', () {
      final failure = mapError('unavailable');

      expect(failure.toString(), failure.message);
    });
  });
}
