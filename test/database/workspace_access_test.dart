import 'package:flutter_test/flutter_test.dart';

import 'package:nexu/features/workspace/domain/models/business_type.dart';
import 'package:nexu/features/workspace/domain/models/membership_status.dart';
import 'package:nexu/features/workspace/domain/models/organization.dart';
import 'package:nexu/features/workspace/domain/models/organization_member.dart';
import 'package:nexu/features/workspace/domain/models/organization_role.dart';
import 'package:nexu/features/workspace/domain/models/workspace_access.dart';

void main() {
  const organization = Organization(
    id: 'org001',
    ownerId: 'owner001',
    name: 'NEXU Business',
    businessType: BusinessType.retail,
  );

  const owner = OrganizationMember(
    userId: 'owner001',
    organizationId: 'org001',
    role: OrganizationRole.owner,
    status: MembershipStatus.active,
  );

  const employee = OrganizationMember(
    userId: 'employee001',
    organizationId: 'org001',
    role: OrganizationRole.employee,
    status: MembershipStatus.active,
  );

  group('WorkspaceAccess', () {
    test('active owner can access workspace', () {
      const workspace = WorkspaceAccess(
        organization: organization,
        member: owner,
      );

      expect(workspace.isAccessible, isTrue);
      expect(workspace.isOwner, isTrue);
    });

    test('active employee can access workspace', () {
      const workspace = WorkspaceAccess(
        organization: organization,
        member: employee,
      );

      expect(workspace.isAccessible, isTrue);
      expect(workspace.isOwner, isFalse);
    });

    test('returns correct workspace information', () {
      const workspace = WorkspaceAccess(
        organization: organization,
        member: owner,
      );

      expect(workspace.organizationId, 'org001');
      expect(workspace.name, 'NEXU Business');
      expect(workspace.roleLabel, 'Owner');
    });

    test('rejects inactive membership statuses', () {
      for (final status in [
        MembershipStatus.invited,
        MembershipStatus.suspended,
        MembershipStatus.removed,
      ]) {
        final member = OrganizationMember(
          userId: 'employee001',
          organizationId: 'org001',
          role: OrganizationRole.employee,
          status: status,
        );

        final workspace = WorkspaceAccess(
          organization: organization,
          member: member,
        );

        expect(workspace.isAccessible, isFalse);
      }
    });

    test('rejects cross-organization membership', () {
      const member = OrganizationMember(
        userId: 'employee001',
        organizationId: 'org002',
        role: OrganizationRole.employee,
        status: MembershipStatus.active,
      );

      const workspace = WorkspaceAccess(
        organization: organization,
        member: member,
      );

      expect(workspace.isAccessible, isFalse);
    });

    test('rejects fake owner role', () {
      const member = OrganizationMember(
        userId: 'employee001',
        organizationId: 'org001',
        role: OrganizationRole.owner,
        status: MembershipStatus.active,
      );

      const workspace = WorkspaceAccess(
        organization: organization,
        member: member,
      );

      expect(workspace.isAccessible, isFalse);
      expect(workspace.isOwner, isFalse);
    });

    test('rejects inconsistent actual owner role', () {
      const member = OrganizationMember(
        userId: 'owner001',
        organizationId: 'org001',
        role: OrganizationRole.admin,
        status: MembershipStatus.active,
      );

      const workspace = WorkspaceAccess(
        organization: organization,
        member: member,
      );

      expect(workspace.isAccessible, isFalse);
    });

    test('rejects suspended organization', () {
      const inactiveOrganization = Organization(
        id: 'org001',
        ownerId: 'owner001',
        name: 'NEXU Business',
        businessType: BusinessType.retail,
        status: OrganizationStatus.suspended,
      );

      const workspace = WorkspaceAccess(
        organization: inactiveOrganization,
        member: owner,
      );

      expect(workspace.isAccessible, isFalse);
    });

    test('rejects archived organization', () {
      const archivedOrganization = Organization(
        id: 'org001',
        ownerId: 'owner001',
        name: 'NEXU Business',
        businessType: BusinessType.retail,
        status: OrganizationStatus.archived,
      );

      const workspace = WorkspaceAccess(
        organization: archivedOrganization,
        member: owner,
      );

      expect(workspace.isAccessible, isFalse);
    });
  });
}
