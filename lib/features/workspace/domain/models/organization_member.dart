import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/database/constants/firestore_fields.dart';
import 'membership_status.dart';
import 'organization_role.dart';

class OrganizationMember {
  // IDENTIFICATION

  final String userId;
  final String organizationId;

  // AUTHORIZATION

  final OrganizationRole role;
  final MembershipStatus status;

  // INVITATION INFORMATION

  final String? invitedBy;

  // TIMESTAMPS

  final DateTime? joinedAt;
  final DateTime? updatedAt;

  // DATABASE VERSION

  final int schemaVersion;

  const OrganizationMember({
    required this.userId,
    required this.organizationId,
    required this.role,
    required this.status,
    this.invitedBy,
    this.joinedAt,
    this.updatedAt,
    this.schemaVersion = 1,
  });

  // ==================================================
  // INITIAL OWNER MEMBERSHIP
  // ==================================================

  factory OrganizationMember.owner({
    required String userId,
    required String organizationId,
  }) {
    return OrganizationMember(
      userId: userId,
      organizationId: organizationId,
      role: OrganizationRole.owner,
      status: MembershipStatus.active,
    );
  }

  // ==================================================
  // FIRESTORE DOCUMENT
  // ==================================================

  factory OrganizationMember.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();

    if (data == null) {
      throw StateError('Organization membership does not exist.');
    }

    final organizationId = document.reference.parent.parent?.id;

    if (organizationId == null) {
      throw const FormatException('Invalid membership document path.');
    }

    return OrganizationMember.fromMap(
      organizationId: organizationId,
      userId: document.id,
      data: data,
    );
  }

  // ==================================================
  // MAP DESERIALIZATION
  // ==================================================

  factory OrganizationMember.fromMap({
    required String organizationId,
    required String userId,
    required Map<String, dynamic> data,
  }) {
    if (organizationId.trim().isEmpty ||
        userId.trim().isEmpty ||
        data[FirestoreFields.userId] != userId ||
        data[FirestoreFields.organizationId] != organizationId) {
      throw const FormatException('Invalid membership identity.');
    }

    return OrganizationMember(
      userId: userId,

      organizationId: organizationId,

      role: OrganizationRole.fromValue(data[FirestoreFields.role] as String),

      status: MembershipStatus.fromValue(
        data[FirestoreFields.status] as String,
      ),

      invitedBy: data[FirestoreFields.invitedBy] as String?,

      joinedAt: _parseTimestamp(data[FirestoreFields.joinedAt]),

      updatedAt: _parseTimestamp(data[FirestoreFields.updatedAt]),

      schemaVersion: data[FirestoreFields.schemaVersion] as int? ?? 1,
    );
  }

  // ==================================================
  // TIMESTAMP PARSER
  // ==================================================

  static DateTime? _parseTimestamp(Object? value) {
    if (value == null) {
      return null;
    }

    if (value is Timestamp) {
      return value.toDate();
    }

    if (value is DateTime) {
      return value;
    }

    throw const FormatException('Invalid membership timestamp.');
  }

  // ==================================================
  // CREATE MEMBERSHIP
  // ==================================================

  Map<String, dynamic> toCreateMap() {
    return {
      FirestoreFields.userId: userId,

      FirestoreFields.organizationId: organizationId,

      FirestoreFields.role: role.value,

      FirestoreFields.status: status.value,

      FirestoreFields.invitedBy: invitedBy,

      FirestoreFields.joinedAt: status == MembershipStatus.active
          ? FieldValue.serverTimestamp()
          : null,

      FirestoreFields.updatedAt: FieldValue.serverTimestamp(),

      FirestoreFields.schemaVersion: schemaVersion,
    };
  }

  // ==================================================
  // COMPUTED PROPERTIES
  // ==================================================

  bool get isActive => status == MembershipStatus.active;

  bool get isOwner => role == OrganizationRole.owner;

  bool get isAdmin => role == OrganizationRole.admin;

  bool get isManager => role == OrganizationRole.manager;

  bool get isEmployee => role == OrganizationRole.employee;

  bool get hasActiveMembership => isActive;

  String get roleLabel => role.label;

  String get statusLabel => status.label;
}
