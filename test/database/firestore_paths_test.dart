import 'package:flutter_test/flutter_test.dart';

import 'package:nexu/core/database/constants/firestore_paths.dart';

void main() {
  group('FirestorePaths', () {
    test('generates user document path', () {
      expect(FirestorePaths.user('user001'), 'users/user001');
    });

    test('generates organization document path', () {
      expect(FirestorePaths.organization('org001'), 'organizations/org001');
    });

    test('generates membership document path', () {
      expect(
        FirestorePaths.member('org001', 'user001'),
        'organizations/org001/members/user001',
      );
    });

    test('generates user membership path', () {
      expect(
        FirestorePaths.userMembership('user001', 'org001'),
        'users/user001/memberships/org001',
      );
    });

    test('generates products collection path', () {
      expect(
        FirestorePaths.products('org001'),
        'organizations/org001/products',
      );
    });

    test('generates product document path', () {
      expect(
        FirestorePaths.product('org001', 'product001'),
        'organizations/org001/products/product001',
      );
    });

    test('different organizations use different paths', () {
      expect(
        FirestorePaths.products('org001'),
        isNot(FirestorePaths.products('org002')),
      );
    });

    test('rejects empty organization ID', () {
      expect(() => FirestorePaths.organization(''), throwsArgumentError);
    });

    test('rejects whitespace-only ID', () {
      expect(() => FirestorePaths.user('   '), throwsArgumentError);
    });

    test('rejects slash in document ID', () {
      expect(() => FirestorePaths.user('user/001'), throwsArgumentError);
    });

    test('rejects invalid collection segment', () {
      expect(
        () => FirestorePaths.organizationCollection('org001', 'products/items'),
        throwsArgumentError,
      );
    });

    test('rejects dot path segments', () {
      expect(() => FirestorePaths.organization('..'), throwsArgumentError);
    });
  });
}
