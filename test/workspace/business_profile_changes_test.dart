import 'package:flutter_test/flutter_test.dart';
import 'package:nexu/core/database/constants/firestore_fields.dart';
import 'package:nexu/core/database/models/database_failure.dart';
import 'package:nexu/features/workspace/domain/models/business_type.dart';
import 'package:nexu/features/workspace/domain/models/organization.dart';

void main() {
  final original = Organization(
    id: 'business', ownerId: 'owner', name: 'Original business',
    businessType: BusinessType.values.first, phone: '1234567890',
    createdAt: DateTime.utc(2025), updatedAt: DateTime.utc(2025),
  );

  test('editing a name preserves a phone change made on another device', () {
    final edited = original.copyWith(name: 'Updated business');
    final latest = original.copyWith(phone: '9999999999');
    final patch = edited.changesSince(original: original, latest: latest);
    expect(patch[FirestoreFields.name], 'Updated business');
    expect(patch.containsKey(FirestoreFields.phone), isFalse);
  });

  test('concurrent edits to the same field surface a conflict', () {
    final edited = original.copyWith(name: 'Local name');
    final latest = original.copyWith(name: 'Remote name');
    expect(
      () => edited.changesSince(original: original, latest: latest),
      throwsA(isA<DatabaseFailure>().having(
        (failure) => failure.isConflict, 'conflict', isTrue,
      )),
    );
  });
}
