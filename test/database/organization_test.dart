import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nexu/features/workspace/domain/models/business_type.dart';
import 'package:nexu/features/workspace/domain/models/organization.dart';

void main() {
  const organization = Organization(
    id: 'org001',
    ownerId: 'user001',
    name: 'NEXU Retail',
    businessType: BusinessType.retail,
  );

  group('Organization', () {
    test('uses default business preferences', () {
      expect(organization.currency, 'INR');
      expect(organization.country, 'IN');
      expect(organization.timezone, 'Asia/Kolkata');
      expect(organization.schemaVersion, 1);
    });

    test('new organization is active', () {
      expect(organization.isActive, isTrue);
      expect(organization.isSuspended, isFalse);
    });

    test('generates business initials', () {
      expect(organization.initials, 'NR');
    });

    test('handles single word business name', () {
      final updated = organization.copyWith(name: 'NEXU');

      expect(updated.initials, 'N');
    });

    test('detects missing GSTIN', () {
      expect(organization.hasGstin, isFalse);
    });

    test('supports GSTIN removal', () {
      final updated = organization
          .copyWith(gstin: '06ABCDE1234F1Z5')
          .copyWith(clearGstin: true);

      expect(updated.gstin, isNull);
    });

    test('copyWith preserves identity', () {
      final updated = organization.copyWith(name: 'Updated Business');

      expect(updated.id, organization.id);
      expect(updated.ownerId, organization.ownerId);
      expect(updated.name, 'Updated Business');
      expect(organization.name, 'NEXU Retail');
    });

    test('serializes business type', () {
      final data = organization.toCreateMap();

      expect(data['businessType'], 'retail');
      expect(data['status'], 'active');
    });

    test('uses server timestamps', () {
      final data = organization.toCreateMap();

      expect(data['createdAt'], isA<FieldValue>());
      expect(data['updatedAt'], isA<FieldValue>());
    });

    test('normal update excludes protected fields', () {
      final data = organization.toUpdateMap();

      expect(data.containsKey('ownerId'), isFalse);
      expect(data.containsKey('status'), isFalse);
      expect(data.containsKey('currency'), isFalse);
      expect(data.containsKey('createdAt'), isFalse);
      expect(data.containsKey('schemaVersion'), isFalse);
    });

    test('creates organization from map', () {
      final result = Organization.fromMap('org001', {
        'ownerId': 'user001',
        'name': 'Test Business',
        'businessType': 'retail',
        'status': 'active',
      });

      expect(result.id, 'org001');
      expect(result.ownerId, 'user001');
      expect(result.businessType, BusinessType.retail);
    });

    test('rejects invalid organization status', () {
      expect(
        () => OrganizationStatus.fromValue('unknown'),
        throwsFormatException,
      );
    });

    test('unknown business type becomes other', () {
      expect(BusinessType.fromValue('unknown'), BusinessType.other);
    });

    test('all business types support serialization', () {
      for (final type in BusinessType.values) {
        expect(BusinessType.fromValue(type.value), type);
      }
    });
  });
}
