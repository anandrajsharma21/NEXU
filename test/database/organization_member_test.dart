import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nexu/features/workspace/domain/models/membership_status.dart';
import 'package:nexu/features/workspace/domain/models/organization_member.dart';
import 'package:nexu/features/workspace/domain/models/organization_role.dart';

void main() {
  group('OrganizationMember', () {
    test('creates initial owner membership', () {
      final member = OrganizationMember.owner(
        userId: 'user001',
        organizationId: 'org001',
      );

      expect(member.isOwner, isTrue);
      expect(member.isActive, isTrue);
      expect(member.hasActiveMembership, isTrue);
    });

    test('active employee membership', () {
      const member = OrganizationMember(
        userId: 'user002',
        organizationId: 'org001',
        role: OrganizationRole.employee,
        status: MembershipStatus.active,
      );

      expect(member.isEmployee, isTrue);
      expect(member.hasActiveMembership, isTrue);
      expect(member.isOwner, isFalse);
    });

    test('inactive memberships are denied', () {
      for (final status in [
        MembershipStatus.invited,
        MembershipStatus.suspended,
        MembershipStatus.removed,
      ]) {
        final member = OrganizationMember(
          userId: 'user002',
          organizationId: 'org001',
          role: OrganizationRole.admin,
          status: status,
        );

        expect(member.hasActiveMembership, isFalse);
      }
    });

    test('serializes owner membership', () {
      final member = OrganizationMember.owner(
        userId: 'user001',
        organizationId: 'org001',
      );

      final data = member.toCreateMap();

      expect(data['userId'], 'user001');
      expect(data['organizationId'], 'org001');
      expect(data['role'], 'owner');
      expect(data['status'], 'active');
      expect(data['joinedAt'], isA<FieldValue>());
    });

    test('invited membership has no joined timestamp', () {
      const member = OrganizationMember(
        userId: 'user002',
        organizationId: 'org001',
        role: OrganizationRole.employee,
        status: MembershipStatus.invited,
      );

      expect(member.toCreateMap()['joinedAt'], isNull);
    });

    test('creates membership from map', () {
      final member = OrganizationMember.fromMap(
        organizationId: 'org001',
        userId: 'user002',
        data: {
          'userId': 'user002',
          'organizationId': 'org001',
          'role': 'manager',
          'status': 'active',
        },
      );

      expect(member.isManager, isTrue);
      expect(member.isActive, isTrue);
    });

    test('rejects mismatched user ID', () {
      expect(
        () => OrganizationMember.fromMap(
          organizationId: 'org001',
          userId: 'user001',
          data: {
            'userId': 'user002',
            'organizationId': 'org001',
            'role': 'owner',
            'status': 'active',
          },
        ),
        throwsFormatException,
      );
    });

    test('rejects mismatched organization ID', () {
      expect(
        () => OrganizationMember.fromMap(
          organizationId: 'org001',
          userId: 'user001',
          data: {
            'userId': 'user001',
            'organizationId': 'org002',
            'role': 'owner',
            'status': 'active',
          },
        ),
        throwsFormatException,
      );
    });

    test('rejects unknown role', () {
      expect(
        () => OrganizationRole.fromValue('superadmin'),
        throwsFormatException,
      );
    });

    test('rejects unknown membership status', () {
      expect(
        () => MembershipStatus.fromValue('unknown'),
        throwsFormatException,
      );
    });

    test('all roles support serialization', () {
      for (final role in OrganizationRole.values) {
        expect(OrganizationRole.fromValue(role.value), role);
      }
    });

    test('all statuses support serialization', () {
      for (final status in MembershipStatus.values) {
        expect(MembershipStatus.fromValue(status.value), status);
      }
    });
  });
}
