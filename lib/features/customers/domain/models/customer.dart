import 'package:cloud_firestore/cloud_firestore.dart';

/// Customer master data. Financial balances must be derived from posted
/// receivable records; they are deliberately not writable customer fields.
class Customer {
  final String id;
  final String organizationId;
  final String name;
  final String? contactPerson;
  final String? email;
  final String? phone;
  final String? billingAddress;
  final String? gstin;
  final String? notes;
  final bool isArchived;
  final String createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int schemaVersion;
  final int version;

  const Customer({
    required this.id,
    required this.organizationId,
    required this.name,
    this.contactPerson,
    this.email,
    this.phone,
    this.billingAddress,
    this.gstin,
    this.notes,
    this.isArchived = false,
    required this.createdBy,
    required this.createdAt,
    required this.updatedAt,
    this.schemaVersion = 1,
    this.version = 1,
  });

  bool get isActive => !isArchived;

  factory Customer.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();
    if (data == null) {
      throw const FormatException('Customer document does not exist.');
    }
    return Customer.fromMap(document.id, data);
  }

  factory Customer.fromMap(String id, Map<String, dynamic> data) {
    final customer = Customer(
      id: id,
      organizationId: data['organizationId'] as String,
      name: data['name'] as String,
      contactPerson: data['contactPerson'] as String?,
      email: data['email'] as String?,
      phone: data['phone'] as String?,
      billingAddress: data['billingAddress'] as String?,
      gstin: data['gstin'] as String?,
      notes: data['notes'] as String?,
      isArchived: data['isArchived'] as bool? ?? false,
      createdBy: data['createdBy'] as String,
      createdAt: _date(data['createdAt']),
      updatedAt: _date(data['updatedAt']),
      schemaVersion: data['schemaVersion'] as int? ?? 1,
      version: data['version'] as int,
    );
    CustomerValidators.validate(customer);
    return customer;
  }

  static DateTime _date(Object? value) {
    if (value is Timestamp) return value.toDate().toUtc();
    if (value is DateTime) return value.toUtc();
    throw const FormatException('Invalid customer timestamp.');
  }

  Map<String, dynamic> toMap() {
    CustomerValidators.validate(this);
    return {
      'organizationId': organizationId,
      'name': name,
      'contactPerson': contactPerson,
      'email': email,
      'phone': phone,
      'billingAddress': billingAddress,
      'gstin': gstin,
      'notes': notes,
      'isArchived': isArchived,
      'createdBy': createdBy,
      'createdAt': Timestamp.fromDate(createdAt.toUtc()),
      'updatedAt': Timestamp.fromDate(updatedAt.toUtc()),
      'schemaVersion': schemaVersion,
      'version': version,
    };
  }
}

abstract final class CustomerValidators {
  static final RegExp _gstin = RegExp(
    r'^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]$',
  );
  static final RegExp _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  static String _required(String value, String label, int max) {
    final result = value.trim();
    if (result.isEmpty || result.length > max || result != value) {
      throw FormatException('Invalid $label.');
    }
    return result;
  }

  static void _optional(String? value, String label, int max) {
    if (value == null) return;
    if (value.trim().isEmpty ||
        value != value.trim() ||
        value.length > max) {
      throw FormatException('Invalid $label.');
    }
  }

  static void validate(Customer value) {
    _required(value.id, 'customer ID', 128);
    _required(value.organizationId, 'organization ID', 128);
    _required(value.createdBy, 'creator', 128);
    if (value.id.contains('/') || value.organizationId.contains('/')) {
      throw const FormatException('Invalid customer path.');
    }
    _required(value.name, 'customer name', 120);
    _optional(value.contactPerson, 'contact person', 120);
    _optional(value.email, 'email', 320);
    _optional(value.phone, 'phone', 30);
    _optional(value.billingAddress, 'billing address', 1000);
    _optional(value.gstin, 'GSTIN', 15);
    _optional(value.notes, 'notes', 2000);

    if (value.email != null && !_email.hasMatch(value.email!)) {
      throw const FormatException('Invalid customer email.');
    }
    if (value.gstin != null && !_gstin.hasMatch(value.gstin!)) {
      throw const FormatException('Invalid GSTIN format.');
    }
    if (value.version < 1 || value.version > 9007199254740991) {
      throw const FormatException('Invalid customer version.');
    }
    if (value.schemaVersion != 1) {
      throw const FormatException('Unsupported customer schema.');
    }
    if (value.updatedAt.isBefore(value.createdAt)) {
      throw const FormatException('Customer update precedes creation.');
    }
  }
}
