import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nexu/core/database/models/user_profile.dart';
import 'package:nexu/features/auth/domain/auth_user.dart';

void main() {
  const profile = UserProfile(
    uid: 'user001',
    displayName: 'Anand Sharma',
    email: 'anand@example.com',
  );

  group('UserProfile', () {
    test('creates profile with default preferences', () {
      expect(profile.locale, 'en_IN');
      expect(profile.currency, 'INR');
      expect(profile.schemaVersion, 1);
    });

    test('generates first name', () {
      expect(profile.firstName, 'Anand');
    });

    test('generates initials', () {
      expect(profile.initials, 'AS');
    });

    test('handles single name', () {
      final updated = profile.copyWith(displayName: 'Anand');

      expect(updated.initials, 'A');
    });

    test('handles extra spaces in name', () {
      final updated = profile.copyWith(displayName: '  Anand   Sharma  ');

      expect(updated.initials, 'AS');
    });

    test('handles empty name', () {
      final updated = profile.copyWith(displayName: '');

      expect(updated.initials, 'NU');
      expect(updated.firstName, 'User');
    });

    test('detects missing organization', () {
      expect(profile.hasOrganization, isFalse);
    });

    test('detects selected organization', () {
      final updated = profile.copyWith(defaultOrganizationId: 'org001');

      expect(updated.hasOrganization, isTrue);
    });

    test('clears selected organization', () {
      final updated = profile
          .copyWith(defaultOrganizationId: 'org001')
          .copyWith(clearDefaultOrganization: true);

      expect(updated.defaultOrganizationId, isNull);
      expect(updated.hasOrganization, isFalse);
    });

    test('creates profile from authenticated user', () {
      const authUser = AuthUser(
        uid: 'user002',
        email: 'user@example.com',
        displayName: 'Test User',
        photoUrl: null,
        emailVerified: true,
      );

      final result = UserProfile.fromAuthUser(authUser);

      expect(result.uid, 'user002');
      expect(result.displayName, 'Test User');
      expect(result.email, 'user@example.com');
    });

    test('creates profile from map', () {
      final result = UserProfile.fromMap('user001', {
        'uid': 'user001',
        'displayName': 'Anand Sharma',
        'email': 'anand@example.com',
        'locale': 'en_IN',
        'currency': 'INR',
      });

      expect(result.uid, 'user001');
      expect(result.displayName, 'Anand Sharma');
    });

    test('rejects mismatched UID', () {
      expect(
        () => UserProfile.fromMap('user001', {
          'uid': 'user002',
          'displayName': 'Test User',
        }),
        throwsFormatException,
      );
    });

    test('parses Firestore timestamp', () {
      final date = DateTime.utc(2026, 12, 6);

      final result = UserProfile.fromMap('user001', {
        'uid': 'user001',
        'displayName': 'Test User',
        'createdAt': Timestamp.fromDate(date),
      });

      expect(result.createdAt?.toUtc(), date);
    });

    test('uses server timestamps on creation', () {
      final data = profile.toCreateMap();

      expect(data['uid'], 'user001');

      expect(data['createdAt'], isA<FieldValue>());

      expect(data['updatedAt'], isA<FieldValue>());
    });

    test('profile update excludes immutable fields', () {
      final data = profile.toUpdateMap();

      expect(data.containsKey('uid'), isFalse);
      expect(data.containsKey('email'), isFalse);
      expect(data.containsKey('createdAt'), isFalse);
      expect(data.containsKey('schemaVersion'), isFalse);

      expect(data.containsKey('defaultOrganizationId'), isFalse);
    });

    test('copyWith preserves original UID', () {
      final updated = profile.copyWith(displayName: 'Updated Name');

      expect(updated.uid, profile.uid);
      expect(updated.displayName, 'Updated Name');
      expect(profile.displayName, 'Anand Sharma');
    });

    test('clears profile photo', () {
      final updated = profile
          .copyWith(photoUrl: 'https://example.com/photo.png')
          .copyWith(clearPhotoUrl: true);

      expect(updated.photoUrl, isNull);
      expect(updated.hasProfilePhoto, isFalse);
    });

    test('updates organization separately', () {
      final updated = profile.copyWith(defaultOrganizationId: 'org001');

      final data = updated.toOrganizationUpdateMap();

      expect(data['defaultOrganizationId'], 'org001');

      expect(data.length, 2);
    });
  });
}
