import 'organization.dart';
import 'organization_member.dart';

class WorkspaceAccess {
  final Organization organization;
  final OrganizationMember member;

  const WorkspaceAccess({required this.organization, required this.member});

  String get organizationId => organization.id;

  String get name => organization.name;

  String get roleLabel => member.roleLabel;

  bool get isOwner => member.isOwner && member.userId == organization.ownerId;

  bool get isAccessible =>
      organization.isActive &&
      member.isActive &&
      member.organizationId == organization.id &&
      member.isOwner == (member.userId == organization.ownerId);
}
