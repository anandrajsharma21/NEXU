import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../features/auth/domain/auth_user.dart';
import '../constants/firestore_fields.dart';

class UserProfile {
  // ==================================================
  // PROFILE FIELDS
  // ==================================================

  final String uid;

  final String displayName;

  final String? email;

  final String? photoUrl;

  final String? phoneNumber;

  // BUSINESS PREFERENCES

  final String? defaultOrganizationId;

  final String locale;

  final String currency;

  // TIMESTAMPS

  final DateTime? createdAt;

  final DateTime? updatedAt;

  // DATABASE VERSION

  final int schemaVersion;

  // ==================================================
  // CONSTRUCTOR
  // ==================================================

  const UserProfile({
    required this.uid,
    required this.displayName,
    this.email,
    this.photoUrl,
    this.phoneNumber,
    this.defaultOrganizationId,
    this.locale = 'en_IN',
    this.currency = 'INR',
    this.createdAt,
    this.updatedAt,
    this.schemaVersion = 1,
  });

  // ==================================================
  // CREATE PROFILE FROM AUTHENTICATED USER
  // ==================================================

  factory UserProfile.fromAuthUser(AuthUser user) {
    return UserProfile(
      uid: user.uid,
      displayName: user.name,
      email: user.email,
      photoUrl: user.photoUrl,
    );
  }

  // ==================================================
  // CREATE PROFILE FROM FIRESTORE
  // ==================================================

  factory UserProfile.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();

    if (data == null) {
      throw StateError('User profile does not exist.');
    }

    return UserProfile.fromMap(document.id, data);
  }

  // ==================================================
  // CREATE PROFILE FROM MAP
  // ==================================================

  factory UserProfile.fromMap(String documentId, Map<String, dynamic> data) {
    final storedUid = data[FirestoreFields.uid];

    if (storedUid != documentId) {
      throw const FormatException('Invalid user profile UID.');
    }

    final name = data[FirestoreFields.displayName] as String?;

    return UserProfile(
      uid: documentId,

      displayName: name == null || name.trim().isEmpty ? 'NEXU User' : name,

      email: data[FirestoreFields.email] as String?,

      photoUrl: data[FirestoreFields.photoUrl] as String?,

      phoneNumber: data[FirestoreFields.phoneNumber] as String?,

      defaultOrganizationId:
          data[FirestoreFields.defaultOrganizationId] as String?,

      locale: data[FirestoreFields.locale] as String? ?? 'en_IN',

      currency: data[FirestoreFields.currency] as String? ?? 'INR',

      createdAt: _parseTimestamp(data[FirestoreFields.createdAt]),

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

    throw const FormatException('Invalid profile timestamp.');
  }

  // ==================================================
  // CREATE NEW FIRESTORE DOCUMENT
  // ==================================================

  Map<String, dynamic> toCreateMap() {
    return {
      FirestoreFields.uid: uid,

      FirestoreFields.displayName: displayName,

      FirestoreFields.email: email,

      FirestoreFields.photoUrl: photoUrl,

      FirestoreFields.phoneNumber: phoneNumber,

      FirestoreFields.defaultOrganizationId: defaultOrganizationId,

      FirestoreFields.locale: locale,

      FirestoreFields.currency: currency,

      FirestoreFields.schemaVersion: schemaVersion,

      FirestoreFields.createdAt: FieldValue.serverTimestamp(),

      FirestoreFields.updatedAt: FieldValue.serverTimestamp(),
    };
  }

  // ==================================================
  // UPDATE EDITABLE PROFILE FIELDS
  // ==================================================

  Map<String, dynamic> toUpdateMap() {
    return {
      FirestoreFields.displayName: displayName,

      FirestoreFields.photoUrl: photoUrl,

      FirestoreFields.phoneNumber: phoneNumber,

      FirestoreFields.locale: locale,

      FirestoreFields.currency: currency,

      FirestoreFields.updatedAt: FieldValue.serverTimestamp(),
    };
  }

  // ==================================================
  // UPDATE DEFAULT ORGANIZATION
  // ==================================================

  Map<String, dynamic> toOrganizationUpdateMap() {
    return {
      FirestoreFields.defaultOrganizationId: defaultOrganizationId,

      FirestoreFields.updatedAt: FieldValue.serverTimestamp(),
    };
  }

  // ==================================================
  // COPY PROFILE
  // ==================================================

  UserProfile copyWith({
    String? displayName,
    String? email,
    String? photoUrl,
    String? phoneNumber,
    String? defaultOrganizationId,
    String? locale,
    String? currency,
    DateTime? updatedAt,
    bool clearPhotoUrl = false,
    bool clearPhoneNumber = false,
    bool clearDefaultOrganization = false,
  }) {
    return UserProfile(
      uid: uid,

      displayName: displayName ?? this.displayName,

      email: email ?? this.email,

      photoUrl: clearPhotoUrl ? null : photoUrl ?? this.photoUrl,

      phoneNumber: clearPhoneNumber ? null : phoneNumber ?? this.phoneNumber,

      defaultOrganizationId: clearDefaultOrganization
          ? null
          : defaultOrganizationId ?? this.defaultOrganizationId,

      locale: locale ?? this.locale,

      currency: currency ?? this.currency,

      createdAt: createdAt,

      updatedAt: updatedAt ?? this.updatedAt,

      schemaVersion: schemaVersion,
    );
  }

  // ==================================================
  // COMPUTED PROPERTIES
  // ==================================================

  bool get hasOrganization =>
      defaultOrganizationId != null && defaultOrganizationId!.trim().isNotEmpty;

  bool get hasProfilePhoto => photoUrl != null && photoUrl!.trim().isNotEmpty;

  bool get hasPhoneNumber =>
      phoneNumber != null && phoneNumber!.trim().isNotEmpty;

  String get firstName {
    final name = displayName.trim();

    if (name.isEmpty) {
      return 'User';
    }

    return name.split(RegExp(r'\s+')).first;
  }

  String get initials {
    final parts = displayName
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();

    if (parts.isEmpty) {
      return 'NU';
    }

    final first = String.fromCharCode(parts.first.runes.first);

    if (parts.length == 1) {
      return first.toUpperCase();
    }

    final last = String.fromCharCode(parts.last.runes.first);

    return '$first$last'.toUpperCase();
  }
}
