import '../../features/auth/domain/auth_user.dart';
import '../../features/workspace/domain/models/organization.dart';
import '../../features/workspace/domain/models/organization_member.dart';
import '../../features/workspace/domain/models/organization_role.dart';

import 'app_permission.dart';
import 'role_permissions.dart';

class PermissionService {
  PermissionService._();

  // ==================================================
  // VALIDATE ACCESS CONTEXT
  // ==================================================

  static bool hasValidAccess({
    required AuthUser? user,
    required Organization? organization,
    required OrganizationMember? member,
  }) {
    // User must be authenticated.

    if (user == null) {
      return false;
    }

    // User must have verified email.

    if (!user.emailVerified) {
      return false;
    }

    // Organization and membership must exist.

    if (organization == null || member == null) {
      return false;
    }

    // Organization must be active.

    if (!organization.isActive) {
      return false;
    }

    // Membership must be active.

    if (!member.isActive) {
      return false;
    }

    // Membership must belong to current user.

    if (member.userId != user.uid) {
      return false;
    }

    // Membership must belong to current organization.

    if (member.organizationId != organization.id) {
      return false;
    }

    // Owner role must match actual organization owner.

    final isActualOwner = organization.ownerId == user.uid;

    if (member.isOwner != isActualOwner) {
      return false;
    }

    return true;
  }

  // ==================================================
  // CHECK SINGLE PERMISSION
  // ==================================================

  static bool can({
    required AuthUser? user,
    required Organization? organization,
    required OrganizationMember? member,
    required AppPermission permission,
  }) {
    if (!hasValidAccess(
      user: user,
      organization: organization,
      member: member,
    )) {
      return false;
    }

    return RolePermissions.hasPermission(member!.role, permission);
  }

  // ==================================================
  // CHECK ALL PERMISSIONS
  // ==================================================

  static bool canAll({
    required AuthUser? user,
    required Organization? organization,
    required OrganizationMember? member,
    required Iterable<AppPermission> permissions,
  }) {
    if (!hasValidAccess(
      user: user,
      organization: organization,
      member: member,
    )) {
      return false;
    }

    final allowed = RolePermissions.forRole(member!.role);

    return permissions.every(allowed.contains);
  }

  // ==================================================
  // CHECK ANY PERMISSION
  // ==================================================

  static bool canAny({
    required AuthUser? user,
    required Organization? organization,
    required OrganizationMember? member,
    required Iterable<AppPermission> permissions,
  }) {
    if (!hasValidAccess(
      user: user,
      organization: organization,
      member: member,
    )) {
      return false;
    }

    final allowed = RolePermissions.forRole(member!.role);

    return permissions.any(allowed.contains);
  }

  // ==================================================
  // GET ALL AVAILABLE PERMISSIONS
  // ==================================================

  static Set<AppPermission> getPermissions({
    required AuthUser? user,
    required Organization? organization,
    required OrganizationMember? member,
  }) {
    if (!hasValidAccess(
      user: user,
      organization: organization,
      member: member,
    )) {
      return const <AppPermission>{};
    }

    return RolePermissions.forRole(member!.role);
  }

  // ==================================================
  // CHECK TEAM MANAGEMENT ACCESS
  // ==================================================

  static bool canManageMember({
    required AuthUser? user,
    required Organization? organization,
    required OrganizationMember? actor,
    required OrganizationMember target,
    required AppPermission permission,
  }) {
    // Only member-specific management permissions
    // are accepted by this method.

    const supportedPermissions = {
      AppPermission.editMemberRoles,
      AppPermission.suspendMembers,
      AppPermission.removeMembers,
    };

    if (!supportedPermissions.contains(permission)) {
      return false;
    }

    if (!can(
      user: user,
      organization: organization,
      member: actor,
      permission: permission,
    )) {
      return false;
    }

    // Prevent cross-organization operations.

    if (target.organizationId != organization!.id) {
      return false;
    }

    // Prevent self-management.

    if (actor!.userId == target.userId) {
      return false;
    }

    // Owner cannot be modified through normal
    // member management operations.

    if (target.isOwner || target.userId == organization.ownerId) {
      return false;
    }

    // Removed memberships require a separate
    // invitation or restoration flow.

    if (target.status.value == 'removed') {
      return false;
    }

    // Owner can manage non-owner members.

    if (actor.isOwner) {
      return true;
    }

    // Admin can manage managers and employees only.

    if (actor.isAdmin) {
      return target.isManager || target.isEmployee;
    }

    return false;
  }

  // ==================================================
  // CHECK ROLE ASSIGNMENT
  // ==================================================

  static bool canAssignRole({
    required AuthUser? user,
    required Organization? organization,
    required OrganizationMember? actor,
    required OrganizationMember target,
    required OrganizationRole newRole,
  }) {
    if (!canManageMember(
      user: user,
      organization: organization,
      actor: actor,
      target: target,
      permission: AppPermission.editMemberRoles,
    )) {
      return false;
    }

    // Ownership requires a dedicated transfer flow.

    if (newRole == OrganizationRole.owner) {
      return false;
    }

    if (actor!.isOwner) {
      return true;
    }

    if (actor.isAdmin) {
      return newRole == OrganizationRole.manager ||
          newRole == OrganizationRole.employee;
    }

    return false;
  }

  // ==================================================
  // CHECK INVITATION ROLE
  // ==================================================

  static bool canInviteRole({
    required AuthUser? user,
    required Organization? organization,
    required OrganizationMember? actor,
    required OrganizationRole invitedRole,
  }) {
    if (!can(
      user: user,
      organization: organization,
      member: actor,
      permission: AppPermission.inviteMembers,
    )) {
      return false;
    }

    if (invitedRole == OrganizationRole.owner) {
      return false;
    }

    if (actor!.isOwner) {
      return true;
    }

    if (actor.isAdmin) {
      return invitedRole == OrganizationRole.manager ||
          invitedRole == OrganizationRole.employee;
    }

    return false;
  }
}
