import 'models/organization_member.dart';
import 'models/workspace_access.dart';

abstract class MembershipRepository {
  Future<OrganizationMember?> getMembership({
    required String organizationId,
    required String uid,
  });

  Stream<OrganizationMember?> watchMembership({
    required String organizationId,
    required String uid,
  });

  Future<List<WorkspaceAccess>> getWorkspaces(String uid, Iterable<String> organizationIds);

  Stream<List<String>> watchWorkspaceIds(String uid);
}
