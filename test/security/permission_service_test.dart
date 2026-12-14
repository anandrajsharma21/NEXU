import 'package:flutter_test/flutter_test.dart';

import 'package:nexu/core/security/app_permission.dart';
import 'package:nexu/core/security/permission_service.dart';
import 'package:nexu/core/security/role_permissions.dart';

import 'package:nexu/features/auth/domain/auth_user.dart';

import 'package:nexu/features/workspace/domain/models/business_type.dart';
import 'package:nexu/features/workspace/domain/models/membership_status.dart';
import 'package:nexu/features/workspace/domain/models/organization.dart';
import 'package:nexu/features/workspace/domain/models/organization_member.dart';
import 'package:nexu/features/workspace/domain/models/organization_role.dart';

void main() {
  const organization = Organization(
    id: 'org001',
    ownerId: 'owner001',
    name: 'NEXU Business',
    businessType: BusinessType.retail,
  );

  AuthUser createUser(String uid, {bool verified = true}) {
    return AuthUser(
      uid: uid,
      email: 'test@example.com',
      displayName: 'Test User',
      photoUrl: null,
      emailVerified: verified,
    );
  }

  OrganizationMember createMember({
    required String userId,
    required OrganizationRole role,
    String organizationId = 'org001',
    MembershipStatus status = MembershipStatus.active,
  }) {
    return OrganizationMember(
      userId: userId,
      organizationId: organizationId,
      role: role,
      status: status,
    );
  }

  final owner = createMember(userId: 'owner001', role: OrganizationRole.owner);

  final admin = createMember(userId: 'admin001', role: OrganizationRole.admin);

  final manager = createMember(
    userId: 'manager001',
    role: OrganizationRole.manager,
  );

  final employee = createMember(
    userId: 'employee001',
    role: OrganizationRole.employee,
  );

  group('Role permissions', () {
    test('owner has all declared permissions', () {
      expect(
        RolePermissions.forRole(OrganizationRole.owner),
        containsAll(AppPermission.values),
      );
    });

    test('admin cannot transfer ownership', () {
      expect(
        RolePermissions.hasPermission(
          OrganizationRole.admin,
          AppPermission.transferOwnership,
        ),
        isFalse,
      );
    });

    test('admin cannot delete workspace', () {
      expect(
        RolePermissions.hasPermission(
          OrganizationRole.admin,
          AppPermission.deleteWorkspace,
        ),
        isFalse,
      );
    });

    test('manager can manage stock', () {
      expect(
        RolePermissions.hasPermission(
          OrganizationRole.manager,
          AppPermission.adjustStock,
        ),
        isTrue,
      );
    });

    test('employee can create sale', () {
      expect(
        RolePermissions.hasPermission(
          OrganizationRole.employee,
          AppPermission.createSale,
        ),
        isTrue,
      );
    });

    test('employee cannot view profit', () {
      expect(
        RolePermissions.hasPermission(
          OrganizationRole.employee,
          AppPermission.viewProfit,
        ),
        isFalse,
      );
    });

    test('employee cannot view bank balances', () {
      expect(
        RolePermissions.hasPermission(
          OrganizationRole.employee,
          AppPermission.viewBalances,
        ),
        isFalse,
      );
    });

    test('employee cannot manage subscription', () {
      expect(
        RolePermissions.hasPermission(
          OrganizationRole.employee,
          AppPermission.manageSubscription,
        ),
        isFalse,
      );
    });

    test('permission sets cannot be modified', () {
      expect(
        () =>
            RolePermissions.forRole(OrganizationRole.employee)
                .add(AppPermission.deleteWorkspace),
        throwsUnsupportedError,
      );
    });

    test('unknown permission is rejected', () {
      expect(() => AppPermission.fromValue('unknown'), throwsFormatException);
    });
  });

  group('Access validation', () {
    test('valid owner can access workspace', () {
      expect(
        PermissionService.can(
          user: createUser('owner001'),
          organization: organization,
          member: owner,
          permission: AppPermission.viewWorkspace,
        ),
        isTrue,
      );
    });

    test('unauthenticated user is denied', () {
      expect(
        PermissionService.can(
          user: null,
          organization: organization,
          member: owner,
          permission: AppPermission.viewWorkspace,
        ),
        isFalse,
      );
    });

    test('unverified user is denied', () {
      expect(
        PermissionService.can(
          user: createUser('owner001', verified: false),
          organization: organization,
          member: owner,
          permission: AppPermission.viewWorkspace,
        ),
        isFalse,
      );
    });

    test('missing organization is denied', () {
      expect(
        PermissionService.can(
          user: createUser('owner001'),
          organization: null,
          member: owner,
          permission: AppPermission.viewWorkspace,
        ),
        isFalse,
      );
    });

    test('missing membership is denied', () {
      expect(
        PermissionService.can(
          user: createUser('owner001'),
          organization: organization,
          member: null,
          permission: AppPermission.viewWorkspace,
        ),
        isFalse,
      );
    });

    test('inactive memberships are denied', () {
      for (final status in [
        MembershipStatus.invited,
        MembershipStatus.suspended,
        MembershipStatus.removed,
      ]) {
        final member = createMember(
          userId: 'employee001',
          role: OrganizationRole.employee,
          status: status,
        );

        expect(
          PermissionService.can(
            user: createUser('employee001'),
            organization: organization,
            member: member,
            permission: AppPermission.createSale,
          ),
          isFalse,
        );
      }
    });

    test('inactive organizations are denied', () {
      for (final status in [
        OrganizationStatus.suspended,
        OrganizationStatus.archived,
      ]) {
        final inactive = Organization(
          id: 'org001',
          ownerId: 'owner001',
          name: 'Inactive Business',
          businessType: BusinessType.retail,
          status: status,
        );

        expect(
          PermissionService.can(
            user: createUser('owner001'),
            organization: inactive,
            member: owner,
            permission: AppPermission.viewWorkspace,
          ),
          isFalse,
        );
      }
    });

    test('cross-organization access is denied', () {
      final wrongMember = createMember(
        userId: 'employee001',
        role: OrganizationRole.employee,
        organizationId: 'org002',
      );

      expect(
        PermissionService.can(
          user: createUser('employee001'),
          organization: organization,
          member: wrongMember,
          permission: AppPermission.createSale,
        ),
        isFalse,
      );
    });

    test('another user membership is denied', () {
      expect(
        PermissionService.can(
          user: createUser('attacker001'),
          organization: organization,
          member: owner,
          permission: AppPermission.viewWorkspace,
        ),
        isFalse,
      );
    });

    test('fake owner role is denied', () {
      final fakeOwner = createMember(
        userId: 'employee001',
        role: OrganizationRole.owner,
      );

      expect(
        PermissionService.can(
          user: createUser('employee001'),
          organization: organization,
          member: fakeOwner,
          permission: AppPermission.deleteWorkspace,
        ),
        isFalse,
      );
    });

    test('owner with inconsistent role is denied', () {
      final invalidOwner = createMember(
        userId: 'owner001',
        role: OrganizationRole.admin,
      );

      expect(
        PermissionService.hasValidAccess(
          user: createUser('owner001'),
          organization: organization,
          member: invalidOwner,
        ),
        isFalse,
      );
    });

    test('employee can create sale with valid access', () {
      expect(
        PermissionService.can(
          user: createUser('employee001'),
          organization: organization,
          member: employee,
          permission: AppPermission.createSale,
        ),
        isTrue,
      );
    });

    test('canAll requires every permission', () {
      expect(
        PermissionService.canAll(
          user: createUser('employee001'),
          organization: organization,
          member: employee,
          permissions: [AppPermission.createSale, AppPermission.viewProfit],
        ),
        isFalse,
      );
    });

    test('canAny requires at least one permission', () {
      expect(
        PermissionService.canAny(
          user: createUser('employee001'),
          organization: organization,
          member: employee,
          permissions: [AppPermission.createSale, AppPermission.viewProfit],
        ),
        isTrue,
      );
    });

    test('invalid access returns no permissions', () {
      expect(
        PermissionService.getPermissions(
          user: null,
          organization: organization,
          member: owner,
        ),
        isEmpty,
      );
    });
  });

  group('Privilege escalation prevention', () {
    test('admin cannot remove owner', () {
      expect(
        PermissionService.canManageMember(
          user: createUser('admin001'),
          organization: organization,
          actor: admin,
          target: owner,
          permission: AppPermission.removeMembers,
        ),
        isFalse,
      );
    });

    test('admin cannot suspend another admin', () {
      final otherAdmin = createMember(
        userId: 'admin002',
        role: OrganizationRole.admin,
      );

      expect(
        PermissionService.canManageMember(
          user: createUser('admin001'),
          organization: organization,
          actor: admin,
          target: otherAdmin,
          permission: AppPermission.suspendMembers,
        ),
        isFalse,
      );
    });

    test('admin can manage employee', () {
      expect(
        PermissionService.canManageMember(
          user: createUser('admin001'),
          organization: organization,
          actor: admin,
          target: employee,
          permission: AppPermission.suspendMembers,
        ),
        isTrue,
      );
    });

    test('admin cannot promote employee to admin', () {
      expect(
        PermissionService.canAssignRole(
          user: createUser('admin001'),
          organization: organization,
          actor: admin,
          target: employee,
          newRole: OrganizationRole.admin,
        ),
        isFalse,
      );
    });

    test('admin can promote employee to manager', () {
      expect(
        PermissionService.canAssignRole(
          user: createUser('admin001'),
          organization: organization,
          actor: admin,
          target: employee,
          newRole: OrganizationRole.manager,
        ),
        isTrue,
      );
    });

    test('owner can assign admin role', () {
      expect(
        PermissionService.canAssignRole(
          user: createUser('owner001'),
          organization: organization,
          actor: owner,
          target: manager,
          newRole: OrganizationRole.admin,
        ),
        isTrue,
      );
    });

    test('owner role cannot be directly assigned', () {
      expect(
        PermissionService.canAssignRole(
          user: createUser('owner001'),
          organization: organization,
          actor: owner,
          target: employee,
          newRole: OrganizationRole.owner,
        ),
        isFalse,
      );
    });

    test('admin cannot modify own membership', () {
      expect(
        PermissionService.canManageMember(
          user: createUser('admin001'),
          organization: organization,
          actor: admin,
          target: admin,
          permission: AppPermission.editMemberRoles,
        ),
        isFalse,
      );
    });

    test('cannot manage another organization member', () {
      final otherMember = createMember(
        userId: 'employee002',
        role: OrganizationRole.employee,
        organizationId: 'org002',
      );

      expect(
        PermissionService.canManageMember(
          user: createUser('admin001'),
          organization: organization,
          actor: admin,
          target: otherMember,
          permission: AppPermission.removeMembers,
        ),
        isFalse,
      );
    });

    test('manager cannot manage employee roles', () {
      expect(
        PermissionService.canAssignRole(
          user: createUser('manager001'),
          organization: organization,
          actor: manager,
          target: employee,
          newRole: OrganizationRole.manager,
        ),
        isFalse,
      );
    });

    test('admin cannot invite another admin', () {
      expect(
        PermissionService.canInviteRole(
          user: createUser('admin001'),
          organization: organization,
          actor: admin,
          invitedRole: OrganizationRole.admin,
        ),
        isFalse,
      );
    });

    test('admin can invite employee', () {
      expect(
        PermissionService.canInviteRole(
          user: createUser('admin001'),
          organization: organization,
          actor: admin,
          invitedRole: OrganizationRole.employee,
        ),
        isTrue,
      );
    });

    test('owner cannot invite another owner', () {
      expect(
        PermissionService.canInviteRole(
          user: createUser('owner001'),
          organization: organization,
          actor: owner,
          invitedRole: OrganizationRole.owner,
        ),
        isFalse,
      );
    });
  });
}
