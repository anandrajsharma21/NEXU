import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/enums/financial_account_type.dart';
import '../../domain/utils/money_utils.dart';

class FinancialAccount {
  final String id;
  final String organizationId;

  final String name;
  final int nameRevision;
  final FinancialAccountType type;
  final String currency;

  final int openingBalanceMinor;
  final int currentBalanceMinor;

  final String? institutionName;
  final String? lastFourDigits;
  final String? description;

  final String iconKey;
  final int colorValue;

  final bool isArchived;
  final bool isDefault;

  final String createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;

  const FinancialAccount({
    required this.id,
    required this.organizationId,
    required this.name,
    this.nameRevision = 0,
    required this.type,
    this.currency = MoneyUtils.defaultCurrency,
    this.openingBalanceMinor = 0,
    this.currentBalanceMinor = 0,
    this.institutionName,
    this.lastFourDigits,
    this.description,
    this.iconKey = 'wallet',
    this.colorValue = 0xFF0D9488,
    this.isArchived = false,
    this.isDefault = false,
    required this.createdBy,
    required this.createdAt,
    required this.updatedAt,
  });

  factory FinancialAccount.create({
    required String id,
    required String organizationId,
    required String name,
    required FinancialAccountType type,
    required String createdBy,
    int openingBalanceMinor = 0,
    String currency = MoneyUtils.defaultCurrency,
  }) {
    if (name.trim().isEmpty) {
      throw ArgumentError('Account name is required');
    }

    final now = DateTime.now().toUtc();

    return FinancialAccount(
      id: id,
      organizationId: organizationId,
      name: name.trim(),
      type: type,
      currency: currency,
      openingBalanceMinor: openingBalanceMinor,
      currentBalanceMinor: openingBalanceMinor,
      createdBy: createdBy,
      createdAt: now,
      updatedAt: now,
    );
  }

  bool get isActive => !isArchived;

  bool get isLiability => type.isLiability;

  String get formattedBalance =>
      MoneyUtils.format(currentBalanceMinor, currency: currency);

  String get formattedOpeningBalance =>
      MoneyUtils.format(openingBalanceMinor, currency: currency);

  factory FinancialAccount.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();

    if (data == null) {
      throw StateError('Financial account does not exist');
    }

    return FinancialAccount.fromMap(document.id, data);
  }

  factory FinancialAccount.fromMap(String id, Map<String, dynamic> data) {
    return FinancialAccount(
      id: id,
      organizationId: data['organizationId'] as String,
      name: data['name'] as String,
      nameRevision: data['nameRevision'] as int? ?? 0,
      type: FinancialAccountType.fromValue(data['type'] as String),
      currency: data['currency'] as String? ?? 'INR',
      openingBalanceMinor: data['openingBalanceMinor'] as int,
      currentBalanceMinor: data['currentBalanceMinor'] as int,
      institutionName: data['institutionName'] as String?,
      lastFourDigits: data['lastFourDigits'] as String?,
      description: data['description'] as String?,
      iconKey: data['iconKey'] as String? ?? 'wallet',
      colorValue: data['colorValue'] as int? ?? 0xFF0D9488,
      isArchived: data['isArchived'] as bool? ?? false,
      isDefault: data['isDefault'] as bool? ?? false,
      createdBy: data['createdBy'] as String,
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      updatedAt: (data['updatedAt'] as Timestamp).toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'organizationId': organizationId,
      'name': name,
      'nameRevision': nameRevision,
      'type': type.name,
      'currency': currency,
      'openingBalanceMinor': openingBalanceMinor,
      'currentBalanceMinor': currentBalanceMinor,
      'institutionName': institutionName,
      'lastFourDigits': lastFourDigits,
      'description': description,
      'iconKey': iconKey,
      'colorValue': colorValue,
      'isArchived': isArchived,
      'isDefault': isDefault,
      'createdBy': createdBy,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  FinancialAccount copyWith({
    String? name,
    String? description,
    String? iconKey,
    int? colorValue,
    bool? isArchived,
    bool? isDefault,
    DateTime? updatedAt,
  }) {
    return FinancialAccount(
      id: id,
      organizationId: organizationId,
      name: name ?? this.name,
      nameRevision: nameRevision,
      type: type,
      currency: currency,
      openingBalanceMinor: openingBalanceMinor,
      currentBalanceMinor: currentBalanceMinor,
      institutionName: institutionName,
      lastFourDigits: lastFourDigits,
      description: description ?? this.description,
      iconKey: iconKey ?? this.iconKey,
      colorValue: colorValue ?? this.colorValue,
      isArchived: isArchived ?? this.isArchived,
      isDefault: isDefault ?? this.isDefault,
      createdBy: createdBy,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
