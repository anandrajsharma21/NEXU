import 'package:flutter_test/flutter_test.dart';

import 'package:nexu/features/workspace/domain/models/business_type.dart';
import 'package:nexu/features/workspace/domain/models/membership_status.dart';
import 'package:nexu/features/workspace/domain/models/organization.dart';
import 'package:nexu/features/workspace/domain/models/organization_member.dart';
import 'package:nexu/features/workspace/domain/models/organization_role.dart';
import 'package:nexu/features/workspace/domain/models/workspace_access.dart';
import 'package:nexu/features/workspace/domain/models/workspace_resolver.dart';
import 'package:nexu/features/workspace/domain/models/workspace_status.dart';

WorkspaceAccess makeWorkspace({
  String id = 'org001',
  String name = 'Test Business',
  MembershipStatus status = MembershipStatus.active,
  OrganizationStatus organizationStatus = OrganizationStatus.active,
}) {
  return WorkspaceAccess(
    organization: Organization(
      id: id,
      ownerId: 'user001',
      name: name,
      businessType: BusinessType.retail,
      status: organizationStatus,
    ),
    member: OrganizationMember(
      userId: 'user001',
      organizationId: id,
      role: OrganizationRole.owner,
      status: status,
    ),
  );
}

void main() {
  group('WorkspaceResolver', () {
    test('Empty list requires business creation', () {
      final result = WorkspaceResolver.resolve(
        workspaces: [],
        defaultOrganizationId: null,
      );

      expect(result.status, WorkspaceStatus.noWorkspace);
    });

    test('One business without default requires selection', () {
      final result = WorkspaceResolver.resolve(
        workspaces: [makeWorkspace()],
        defaultOrganizationId: null,
      );

      expect(result.status, WorkspaceStatus.selectionRequired);
    });

    test('Valid default restores workspace', () {
      final result = WorkspaceResolver.resolve(
        workspaces: [makeWorkspace()],
        defaultOrganizationId: 'org001',
      );

      expect(result.isReady, isTrue);
      expect(result.organizationId, 'org001');
    });

    test('Multiple businesses require selection', () {
      final result = WorkspaceResolver.resolve(
        workspaces: [
          makeWorkspace(id: 'org001'),
          makeWorkspace(id: 'org002'),
        ],
        defaultOrganizationId: null,
      );

      expect(result.status, WorkspaceStatus.selectionRequired);

      expect(result.workspaceCount, 2);
    });

    test('Correct default selected from multiple businesses', () {
      final result = WorkspaceResolver.resolve(
        workspaces: [
          makeWorkspace(id: 'org001'),
          makeWorkspace(id: 'org002'),
        ],
        defaultOrganizationId: 'org002',
      );

      expect(result.isReady, isTrue);
      expect(result.organizationId, 'org002');
    });

    test('Invalid default requires selection', () {
      final result = WorkspaceResolver.resolve(
        workspaces: [makeWorkspace()],
        defaultOrganizationId: 'unknown',
      );

      expect(result.status, WorkspaceStatus.selectionRequired);
    });

    test('Suspended membership is excluded', () {
      final result = WorkspaceResolver.resolve(
        workspaces: [makeWorkspace(status: MembershipStatus.suspended)],
        defaultOrganizationId: 'org001',
      );

      expect(result.status, WorkspaceStatus.noWorkspace);
    });

    test('Archived organization is excluded', () {
      final result = WorkspaceResolver.resolve(
        workspaces: [
          makeWorkspace(organizationStatus: OrganizationStatus.archived),
        ],
        defaultOrganizationId: 'org001',
      );

      expect(result.status, WorkspaceStatus.noWorkspace);
    });

    test('Duplicate organizations are removed', () {
      final result = WorkspaceResolver.resolve(
        workspaces: [makeWorkspace(), makeWorkspace()],
        defaultOrganizationId: null,
      );

      expect(result.workspaceCount, 1);
    });

    test('Businesses are sorted alphabetically', () {
      final result = WorkspaceResolver.resolve(
        workspaces: [
          makeWorkspace(id: 'org001', name: 'Zebra Business'),
          makeWorkspace(id: 'org002', name: 'Alpha Business'),
        ],
        defaultOrganizationId: null,
      );

      expect(result.workspaces.first.name, 'Alpha Business');
    });

    test('Workspace list is immutable', () {
      final result = WorkspaceResolver.resolve(
        workspaces: [makeWorkspace()],
        defaultOrganizationId: null,
      );

      expect(() => result.workspaces.clear(), throwsUnsupportedError);
    });

    test('Invalid default cannot restore suspended business', () {
      final result = WorkspaceResolver.resolve(
        workspaces: [
          makeWorkspace(id: 'org001', status: MembershipStatus.suspended),
          makeWorkspace(id: 'org002'),
        ],
        defaultOrganizationId: 'org001',
      );

      expect(result.isReady, isFalse);
      expect(result.workspaceCount, 1);

      expect(result.workspaces.first.organizationId, 'org002');
    });
  });
}
