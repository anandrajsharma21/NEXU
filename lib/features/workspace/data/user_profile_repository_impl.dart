import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/database/constants/firestore_fields.dart';
import '../../../core/database/constants/firestore_paths.dart';
import '../../../core/database/models/database_failure.dart';
import '../../../core/database/models/user_profile.dart';
import '../../../core/database/services/firestore_service.dart';

import '../../auth/domain/auth_user.dart';

import '../domain/models/organization.dart';
import '../domain/models/organization_member.dart';
import '../domain/models/workspace_access.dart';
import '../domain/user_profile_repository.dart';

class UserProfileRepositoryImpl implements UserProfileRepository {
  final FirestoreService _service;

  UserProfileRepositoryImpl({required this._service});

  @override
  Future<UserProfile?> getProfile(String uid) {
    return _service.getModel<UserProfile>(
      path: FirestorePaths.user(uid),
      fromFirestore: UserProfile.fromFirestore,
      options: const GetOptions(source: Source.server),
    );
  }

  @override
  Stream<UserProfile?> watchProfile(String uid) {
    return _service.watchModel<UserProfile>(
      path: FirestorePaths.user(uid),
      fromFirestore: UserProfile.fromFirestore,
    );
  }

  // ==================================================
  // INITIALIZE USER PROFILE
  // ==================================================

  @override
  Future<void> ensureProfile(AuthUser user) async {
    if (!user.emailVerified) {
      throw const DatabaseFailure(
        type: DatabaseFailureType.permissionDenied,
        message: 'Please verify your email first.',
      );
    }

    final reference = _service.document(FirestorePaths.user(user.uid));

    await _service.runTransaction<void>((transaction) async {
      final snapshot = await transaction.get(reference);

      if (!snapshot.exists) {
        final profile = UserProfile.fromAuthUser(user);

        transaction.set(reference, profile.toCreateMap());

        return;
      }

      final profile = UserProfile.fromFirestore(snapshot);

      // Synchronize authenticated email only.
      // Preserve existing user preferences.

      if (profile.email != user.email) {
        transaction.update(reference, {
          FirestoreFields.email: user.email,
          FirestoreFields.updatedAt: FieldValue.serverTimestamp(),
        });
      }
    });
  }

  // ==================================================
  // UPDATE EDITABLE PROFILE
  // ==================================================

  @override
  Future<void> updateProfile(UserProfile profile) {
    if (profile.displayName.trim().isEmpty) {
      throw const DatabaseFailure(
        type: DatabaseFailureType.invalidArgument,
        message: 'Please enter your name.',
      );
    }

    return _service.updateDocument(
      path: FirestorePaths.user(profile.uid),
      data: profile.toUpdateMap(),
    );
  }

  // ==================================================
  @override
  Future<void> updateDisplayName({required String uid, required String name}) {
    final value = name.trim();
    if (value.isEmpty || value.length > 100) {
      throw const DatabaseFailure(
        type: DatabaseFailureType.invalidArgument,
        message: 'Enter a name of 1 to 100 characters.',
      );
    }
    return _service.updateDocument(
      path: FirestorePaths.user(uid),
      data: {
        FirestoreFields.displayName: value,
        FirestoreFields.updatedAt: FieldValue.serverTimestamp(),
      },
    );
  }

  // SELECT DEFAULT ORGANIZATION
  // ==================================================

  @override
  Future<void> setDefaultOrganization({
    required String uid,
    required String organizationId,
  }) async {
    final userReference = _service.document(FirestorePaths.user(uid));

    final organizationReference = _service.document(
      FirestorePaths.organization(organizationId),
    );

    final memberReference = _service.document(
      FirestorePaths.member(organizationId, uid),
    );

    await _service.runTransaction<void>((transaction) async {
      final organizationSnapshot = await transaction.get(organizationReference);

      final memberSnapshot = await transaction.get(memberReference);

      if (!organizationSnapshot.exists || !memberSnapshot.exists) {
        throw const DatabaseFailure(
          type: DatabaseFailureType.permissionDenied,
          message: 'You do not have access to this business.',
        );
      }

      final organization = Organization.fromFirestore(organizationSnapshot);

      final member = OrganizationMember.fromFirestore(memberSnapshot);

      final access = WorkspaceAccess(
        organization: organization,
        member: member,
      );

      if (!access.isAccessible || member.userId != uid) {
        throw const DatabaseFailure(
          type: DatabaseFailureType.permissionDenied,
          message: 'This business is not accessible.',
        );
      }

      transaction.update(userReference, {
        FirestoreFields.defaultOrganizationId: organizationId,
        FirestoreFields.updatedAt: FieldValue.serverTimestamp(),
      });
    });
  }

  // ==================================================
  // CLEAR DEFAULT ORGANIZATION
  // ==================================================

  @override
  Future<void> clearDefaultOrganization(String uid) {
    return _service.updateDocument(
      path: FirestorePaths.user(uid),
      data: {
        FirestoreFields.defaultOrganizationId: null,
        FirestoreFields.updatedAt: FieldValue.serverTimestamp(),
      },
    );
  }
}
