import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/database/constants/firestore_fields.dart';
import '../../../core/database/constants/firestore_paths.dart';
import '../../../core/database/models/database_failure.dart';
import '../../../core/database/models/user_profile.dart';
import '../../../core/database/services/firestore_service.dart';

import '../../auth/domain/auth_user.dart';

import '../domain/models/business_type.dart';
import '../domain/models/organization.dart';
import '../domain/models/organization_member.dart';
import '../domain/organization_repository.dart';

class OrganizationRepositoryImpl implements OrganizationRepository {
  final FirestoreService _service;

  OrganizationRepositoryImpl({required this._service});

  @override
  Future<Organization?> getOrganization(String organizationId) {
    return _service.getModel<Organization>(
      path: FirestorePaths.organization(organizationId),
      fromFirestore: Organization.fromFirestore,
      options: const GetOptions(source: Source.server),
    );
  }

  @override
  Stream<Organization?> watchOrganization(String organizationId) {
    return _service.watchModel<Organization>(
      path: FirestorePaths.organization(organizationId),
      fromFirestore: Organization.fromFirestore,
    );
  }

  // ==================================================
  // CREATE BUSINESS WORKSPACE
  // ==================================================

  @override
  Future<String> createOrganization({
    required AuthUser owner,
    required String name,
    required BusinessType businessType,
    String? legalName,
    String? email,
    String? phone,
    String? address,
    String? gstin,
  }) async {
    if (!owner.emailVerified) {
      throw const DatabaseFailure(
        type: DatabaseFailureType.permissionDenied,
        message: 'Please verify your email first.',
      );
    }

    final businessName = name.trim();

    if (businessName.length < 2 || businessName.length > 100) {
      throw const DatabaseFailure(
        type: DatabaseFailureType.invalidArgument,
        message: 'Business name must contain 2 to 100 characters.',
      );
    }

    final normalizedGstin = _normalize(gstin)?.toUpperCase();

    if (normalizedGstin != null &&
        !RegExp(r'^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]$')
            .hasMatch(normalizedGstin)) {
      throw const DatabaseFailure(
        type: DatabaseFailureType.invalidArgument,
        message: 'Please enter a valid GSTIN format.',
      );
    }

    final organizationId = _service.generateId(FirestorePaths.organizations);

    final organization = Organization(
      id: organizationId,
      ownerId: owner.uid,
      name: businessName,
      businessType: businessType,
      legalName: _normalize(legalName),
      email: _normalize(email),
      phone: _normalize(phone),
      address: _normalize(address),
      gstin: normalizedGstin,
    );

    final membership = OrganizationMember.owner(
      userId: owner.uid,
      organizationId: organizationId,
    );

    final organizationReference = _service.document(
      FirestorePaths.organization(organizationId),
    );

    final memberReference = _service.document(
      FirestorePaths.member(organizationId, owner.uid),
    );

    final membershipReference = _service.document(
      FirestorePaths.userMembership(owner.uid, organizationId),
    );

    final userReference = _service.document(FirestorePaths.user(owner.uid));

    await _service.runTransaction<void>((transaction) async {
      final userSnapshot = await transaction.get(userReference);

      if (!userSnapshot.exists) {
        throw const DatabaseFailure(
          type: DatabaseFailureType.failedPrecondition,
          message: 'Your profile is not ready. Please try again.',
        );
      }

      final profile = UserProfile.fromFirestore(userSnapshot);

      // Create organization.

      transaction.set(organizationReference, organization.toCreateMap());

      // Create authoritative owner membership.

      transaction.set(memberReference, membership.toCreateMap());

      // Create user-side discovery reference.
      // This document does not grant permissions.

      transaction.set(membershipReference, {
        FirestoreFields.organizationId: organizationId,
        FirestoreFields.userId: owner.uid,
        FirestoreFields.createdAt: FieldValue.serverTimestamp(),
      });

      // Select first business automatically.
      // Preserve existing workspace selection.

      if (!profile.hasOrganization) {
        transaction.update(userReference, {
          FirestoreFields.defaultOrganizationId: organizationId,
          FirestoreFields.updatedAt: FieldValue.serverTimestamp(),
        });
      }
    });

    return organizationId;
  }

  // ==================================================
  // UPDATE BUSINESS INFORMATION
  // ==================================================

  @override
  Future<void> updateOrganization(
    Organization organization, {
    required Organization original,
  }) {
    final name = organization.name.trim();

    if (name.length < 2 || name.length > 100) {
      throw const DatabaseFailure(
        type: DatabaseFailureType.invalidArgument,
        message: 'Please enter a valid business name.',
      );
    }

    final gstin = _normalize(organization.gstin)?.toUpperCase();

    if (gstin != null &&
        !RegExp(r'^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]$')
            .hasMatch(gstin)) {
      throw const DatabaseFailure(
        type: DatabaseFailureType.invalidArgument,
        message: 'Please enter a valid GSTIN format.',
      );
    }

    final reference = _service.document(FirestorePaths.organization(organization.id));
    final edited = organization.copyWith(gstin: gstin, clearGstin: gstin == null);
    return _service.runTransaction<void>((transaction) async {
      final snapshot = await transaction.get(reference);
      if (!snapshot.exists) {
        throw const DatabaseFailure(
          type: DatabaseFailureType.notFound,
          message: 'This business no longer exists.',
        );
      }
      final patch = edited.changesSince(
        original: original,
        latest: Organization.fromFirestore(snapshot),
      );
      if (patch.isNotEmpty) transaction.update(reference, patch);
    });
  }

  static String? _normalize(String? value) {
    final result = value?.trim();

    if (result == null || result.isEmpty) {
      return null;
    }

    return result;
  }
}
