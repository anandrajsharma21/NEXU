import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/database/constants/firestore_fields.dart';
import '../../../core/database/constants/firestore_paths.dart';
import '../../../core/database/models/database_failure.dart';
import '../../../core/database/services/firestore_service.dart';

import '../domain/membership_repository.dart';
import '../domain/models/organization.dart';
import '../domain/models/organization_member.dart';
import '../domain/models/workspace_access.dart';

class MembershipRepositoryImpl implements MembershipRepository {
  final FirestoreService _service;

  MembershipRepositoryImpl({required this._service});

  @override
  Future<OrganizationMember?> getMembership({
    required String organizationId,
    required String uid,
  }) {
    return _service.getModel<OrganizationMember>(
      path: FirestorePaths.member(organizationId, uid),
      fromFirestore: OrganizationMember.fromFirestore,
      options: const GetOptions(source: Source.server),
    );
  }

  @override
  Stream<OrganizationMember?> watchMembership({
    required String organizationId,
    required String uid,
  }) {
    return _service.watchModel<OrganizationMember>(
      path: FirestorePaths.member(organizationId, uid),
      fromFirestore: OrganizationMember.fromFirestore,
    );
  }

  // ==================================================
  // DISCOVER USER WORKSPACES
  // ==================================================

  @override
  Future<List<WorkspaceAccess>> getWorkspaces(
    String uid,
    Iterable<String> organizationIds,
  ) async {
    final workspaces = <WorkspaceAccess>[];
    final ids = organizationIds.toSet().toList(growable: false);
    const batchSize = 8;
    for (var start = 0; start < ids.length; start += batchSize) {
      final batch = ids.skip(start).take(batchSize);
      final results = await Future.wait(batch.map((id) => _access(uid, id)));
      workspaces.addAll(results.whereType<WorkspaceAccess>());
    }

    workspaces.sort(
      (first, second) =>
          first.name.toLowerCase().compareTo(second.name.toLowerCase()),
    );
    return List<WorkspaceAccess>.unmodifiable(workspaces);
  }

  Future<WorkspaceAccess?> _access(String uid, String organizationId) async {
    try {
      final member = await getMembership(organizationId: organizationId, uid: uid);
      if (member == null || !member.isActive || member.userId != uid) {
        return null;
      }
      final organization = await _service.getModel<Organization>(
        path: FirestorePaths.organization(organizationId),
        fromFirestore: Organization.fromFirestore,
        options: const GetOptions(source: Source.server),
      );
      if (organization == null) return null;
      final workspace = WorkspaceAccess(organization: organization, member: member);
      return workspace.isAccessible ? workspace : null;
    } on DatabaseFailure catch (error) {
      if (error.isPermissionDenied || error.isNotFound) return null;
      rethrow;
    }
  }

  // ==================================================
  // WATCH USER WORKSPACE REFERENCES
  // ==================================================

  @override
  Stream<List<String>> watchWorkspaceIds(String uid) {
    final reference = _service.collection(FirestorePaths.userMemberships(uid));

    return _service.watchQuery(reference, includeMetadataChanges: true)
        .where((snapshot) => !snapshot.metadata.isFromCache)
        .map((snapshot) {
      final ids =
          snapshot.docs
              .where((document) {
                final data = document.data();

                return data[FirestoreFields.userId] == uid &&
                    data[FirestoreFields.organizationId] == document.id;
              })
              .map((document) => document.id)
              .toSet()
              .toList()
            ..sort();

      return List<String>.unmodifiable(ids);
    });
  }
}
