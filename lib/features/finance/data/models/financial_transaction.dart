import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/enums/transaction_status.dart';
import '../../domain/enums/transaction_type.dart';
import '../../domain/utils/money_utils.dart';

class FinancialTransaction {
  final String id;
  final String organizationId;

  final String accountId;
  final String? destinationAccountId;
  final String? categoryId;

  final TransactionType type;
  final TransactionStatus status;

  final int amountMinor;
  final String currency;

  final String title;
  final String? description;
  final String? referenceNumber;

  final String? sourceModule;
  final String? sourceId;

  final DateTime transactionDate;

  final String createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;

  const FinancialTransaction({
    required this.id,
    required this.organizationId,
    required this.accountId,
    this.destinationAccountId,
    this.categoryId,
    required this.type,
    this.status = TransactionStatus.pending,
    required this.amountMinor,
    this.currency = MoneyUtils.defaultCurrency,
    required this.title,
    this.description,
    this.referenceNumber,
    this.sourceModule,
    this.sourceId,
    required this.transactionDate,
    required this.createdBy,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isIncome => type.isIncome;

  bool get isExpense => type.isExpense;

  bool get isTransfer => type.isTransfer;

  bool get isCompleted => status == TransactionStatus.completed;

  String get formattedAmount =>
      MoneyUtils.format(amountMinor, currency: currency);

  int get signedAmountMinor {
    if (isIncome) {
      return amountMinor;
    }

    if (isExpense) {
      return -amountMinor;
    }

    return 0;
  }

  void validate() {
    if (id.trim().isEmpty ||
        organizationId.trim().isEmpty ||
        accountId.trim().isEmpty ||
        createdBy.trim().isEmpty) {
      throw ArgumentError('Required transaction identifiers are missing');
    }

    if (title.trim().isEmpty) {
      throw ArgumentError('Transaction title is required');
    }

    if (!MoneyUtils.isValidAmount(amountMinor)) {
      throw ArgumentError('Transaction amount must be positive and valid');
    }

    if (!RegExp(r'^[A-Z]{3}$').hasMatch(currency)) {
      throw ArgumentError('Invalid currency code');
    }

    if (isTransfer) {
      if (destinationAccountId == null ||
          destinationAccountId!.trim().isEmpty) {
        throw ArgumentError('Destination account is required for transfers');
      }

      if (accountId == destinationAccountId) {
        throw ArgumentError('Cannot transfer money to the same account');
      }

      if (categoryId != null) {
        throw ArgumentError(
          'Transfers cannot have income or expense categories',
        );
      }
    } else if (destinationAccountId != null) {
      throw ArgumentError('Only transfers can have a destination account');
    }
  }

  factory FinancialTransaction.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();

    if (data == null) {
      throw StateError('Transaction does not exist');
    }

    return FinancialTransaction.fromMap(document.id, data);
  }

  factory FinancialTransaction.fromMap(String id, Map<String, dynamic> data) {
    return FinancialTransaction(
      id: id,
      organizationId: data['organizationId'] as String,
      accountId: data['accountId'] as String,
      destinationAccountId: data['destinationAccountId'] as String?,
      categoryId: data['categoryId'] as String?,
      type: TransactionType.fromValue(data['type'] as String),
      status: TransactionStatus.fromValue(data['status'] as String),
      amountMinor: data['amountMinor'] as int,
      currency: data['currency'] as String? ?? 'INR',
      title: data['title'] as String,
      description: data['description'] as String?,
      referenceNumber: data['referenceNumber'] as String?,
      sourceModule: data['sourceModule'] as String?,
      sourceId: data['sourceId'] as String?,
      transactionDate: (data['transactionDate'] as Timestamp).toDate(),
      createdBy: data['createdBy'] as String,
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      updatedAt: (data['updatedAt'] as Timestamp).toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    validate();

    return {
      'organizationId': organizationId,
      'accountId': accountId,
      'destinationAccountId': destinationAccountId,
      'categoryId': categoryId,
      'type': type.name,
      'status': status.name,
      'amountMinor': amountMinor,
      'currency': currency,
      'title': title,
      'description': description,
      'referenceNumber': referenceNumber,
      'sourceModule': sourceModule,
      'sourceId': sourceId,
      'transactionDate': Timestamp.fromDate(transactionDate),
      'createdBy': createdBy,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }
}
