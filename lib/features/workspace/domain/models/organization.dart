import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/database/constants/firestore_fields.dart';
import '../../../../core/database/models/database_failure.dart';
import 'business_type.dart';

enum OrganizationStatus {
  active,
  suspended,
  archived;

  String get value => name;

  static OrganizationStatus fromValue(String value) {
    return OrganizationStatus.values.firstWhere(
      (status) => status.value == value,
      orElse: () => throw const FormatException('Invalid organization status.'),
    );
  }
}

class Organization {
  // IDENTIFICATION

  final String id;
  final String ownerId;

  // BUSINESS INFORMATION

  final String name;
  final String? legalName;
  final BusinessType businessType;

  // CONTACT INFORMATION

  final String? email;
  final String? phone;
  final String? address;

  // TAX INFORMATION

  final String? gstin;

  // BUSINESS PREFERENCES

  final String currency;
  final String country;
  final String timezone;

  // STATUS

  final OrganizationStatus status;

  // TIMESTAMPS

  final DateTime? createdAt;
  final DateTime? updatedAt;

  // DATABASE VERSION

  final int schemaVersion;

  const Organization({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.businessType,
    this.legalName,
    this.email,
    this.phone,
    this.address,
    this.gstin,
    this.currency = 'INR',
    this.country = 'IN',
    this.timezone = 'Asia/Kolkata',
    this.status = OrganizationStatus.active,
    this.createdAt,
    this.updatedAt,
    this.schemaVersion = 1,
  });

  // ==================================================
  // FIRESTORE DOCUMENT
  // ==================================================

  factory Organization.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();

    if (data == null) {
      throw StateError('Organization does not exist.');
    }

    return Organization.fromMap(document.id, data);
  }

  // ==================================================
  // MAP DESERIALIZATION
  // ==================================================

  factory Organization.fromMap(String documentId, Map<String, dynamic> data) {
    final name = data[FirestoreFields.name] as String;

    final ownerId = data[FirestoreFields.ownerId] as String;

    if (documentId.trim().isEmpty ||
        name.trim().isEmpty ||
        ownerId.trim().isEmpty) {
      throw const FormatException('Invalid organization information.');
    }

    return Organization(
      id: documentId,

      ownerId: ownerId,

      name: name,

      legalName: data[FirestoreFields.legalName] as String?,

      businessType: BusinessType.fromValue(
        data[FirestoreFields.businessType] as String,
      ),

      email: data[FirestoreFields.email] as String?,

      phone: data[FirestoreFields.phone] as String?,

      address: data[FirestoreFields.address] as String?,

      gstin: data[FirestoreFields.gstin] as String?,

      currency: data[FirestoreFields.currency] as String? ?? 'INR',

      country: data[FirestoreFields.country] as String? ?? 'IN',

      timezone: data[FirestoreFields.timezone] as String? ?? 'Asia/Kolkata',

      status: OrganizationStatus.fromValue(
        data[FirestoreFields.status] as String,
      ),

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

    throw const FormatException('Invalid organization timestamp.');
  }

  // ==================================================
  // CREATE ORGANIZATION
  // ==================================================

  Map<String, dynamic> toCreateMap() {
    return {
      FirestoreFields.ownerId: ownerId,

      FirestoreFields.name: name.trim(),

      FirestoreFields.legalName: legalName,

      FirestoreFields.businessType: businessType.value,

      FirestoreFields.email: email,

      FirestoreFields.phone: phone,

      FirestoreFields.address: address,

      FirestoreFields.gstin: gstin?.trim().toUpperCase(),

      FirestoreFields.currency: currency,

      FirestoreFields.country: country,

      FirestoreFields.timezone: timezone,

      FirestoreFields.status: OrganizationStatus.active.value,

      FirestoreFields.schemaVersion: schemaVersion,

      FirestoreFields.createdAt: FieldValue.serverTimestamp(),

      FirestoreFields.updatedAt: FieldValue.serverTimestamp(),
    };
  }

  // ==================================================
  // UPDATE BUSINESS INFORMATION
  // ==================================================

  Map<String, dynamic> get _editableFields {
    return {
      FirestoreFields.name: name.trim(),

      FirestoreFields.legalName: legalName,

      FirestoreFields.businessType: businessType.value,

      FirestoreFields.email: email,

      FirestoreFields.phone: phone,

      FirestoreFields.address: address,

      FirestoreFields.gstin: gstin?.trim().toUpperCase(),
    };
  }

  Map<String, dynamic> toUpdateMap() => {
    ..._editableFields,
    FirestoreFields.updatedAt: FieldValue.serverTimestamp(),
  };

  Map<String, dynamic> changesSince({
    required Organization original,
    required Organization latest,
  }) {
    if (id != original.id || id != latest.id) {
      throw ArgumentError('Cannot merge different organizations.');
    }

    final before = original._editableFields;
    final remote = latest._editableFields;
    final patch = <String, dynamic>{};

    for (final entry in _editableFields.entries) {
      final key = entry.key;
      if (entry.value == before[key] || entry.value == remote[key]) continue;
      if (remote[key] != before[key]) {
        throw const DatabaseFailure(
          type: DatabaseFailureType.conflict,
          message: 'Someone else edited the same field. Reopen business '
              'settings to review the latest details.',
        );
      }
      patch[key] = entry.value;
    }

    if (patch.isNotEmpty) {
      patch[FirestoreFields.updatedAt] = FieldValue.serverTimestamp();
    }
    return patch;
  }

  // ==================================================
  // COPY ORGANIZATION
  // ==================================================

  Organization copyWith({
    String? name,
    String? legalName,
    BusinessType? businessType,
    String? email,
    String? phone,
    String? address,
    String? gstin,
    bool clearLegalName = false,
    bool clearEmail = false,
    bool clearPhone = false,
    bool clearAddress = false,
    bool clearGstin = false,
  }) {
    return Organization(
      id: id,

      ownerId: ownerId,

      name: name ?? this.name,

      legalName: clearLegalName ? null : legalName ?? this.legalName,

      businessType: businessType ?? this.businessType,

      email: clearEmail ? null : email ?? this.email,

      phone: clearPhone ? null : phone ?? this.phone,

      address: clearAddress ? null : address ?? this.address,

      gstin: clearGstin ? null : gstin ?? this.gstin,

      currency: currency,

      country: country,

      timezone: timezone,

      status: status,

      createdAt: createdAt,

      updatedAt: updatedAt,

      schemaVersion: schemaVersion,
    );
  }

  // ==================================================
  // COMPUTED PROPERTIES
  // ==================================================

  bool get isActive => status == OrganizationStatus.active;

  bool get isSuspended => status == OrganizationStatus.suspended;

  bool get isArchived => status == OrganizationStatus.archived;

  bool get hasGstin => gstin != null && gstin!.trim().isNotEmpty;

  String get displayName => name.trim();

  String get initials {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();

    if (parts.isEmpty) {
      return 'NB';
    }

    final first = String.fromCharCode(parts.first.runes.first);

    if (parts.length == 1) {
      return first.toUpperCase();
    }

    final last = String.fromCharCode(parts.last.runes.first);

    return '$first$last'.toUpperCase();
  }
}
