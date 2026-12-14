import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/enums/transaction_type.dart';

class TransactionCategory {
  final String id;
  final String organizationId;
  final String name;

  final TransactionType type;

  final String iconKey;
  final int colorValue;

  final bool isSystem;
  final bool isArchived;

  final DateTime createdAt;
  final DateTime updatedAt;

  const TransactionCategory({
    required this.id,
    required this.organizationId,
    required this.name,
    required this.type,
    this.iconKey = 'tag',
    this.colorValue = 0xFF64748B,
    this.isSystem = false,
    this.isArchived = false,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isActive => !isArchived;

  void validate() {
    if (name.trim().isEmpty) {
      throw ArgumentError('Category name is required');
    }

    if (type == TransactionType.transfer) {
      throw ArgumentError('Transfer categories are not supported');
    }
  }

  factory TransactionCategory.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();

    if (data == null) {
      throw StateError('Category does not exist');
    }

    return TransactionCategory.fromMap(document.id, data);
  }

  factory TransactionCategory.fromMap(String id, Map<String, dynamic> data) {
    return TransactionCategory(
      id: id,
      organizationId: data['organizationId'] as String,
      name: data['name'] as String,
      type: TransactionType.fromValue(data['type'] as String),
      iconKey: data['iconKey'] as String? ?? 'tag',
      colorValue: data['colorValue'] as int? ?? 0xFF64748B,
      isSystem: data['isSystem'] as bool? ?? false,
      isArchived: data['isArchived'] as bool? ?? false,
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      updatedAt: (data['updatedAt'] as Timestamp).toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    validate();

    return {
      'organizationId': organizationId,
      'name': name,
      'type': type.name,
      'iconKey': iconKey,
      'colorValue': colorValue,
      'isSystem': isSystem,
      'isArchived': isArchived,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }
}
