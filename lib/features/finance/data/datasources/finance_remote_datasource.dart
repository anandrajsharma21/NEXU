import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/services/firebase_callable_client.dart';
import '../../domain/enums/transaction_type.dart';

import '../constants/finance_firestore_paths.dart';
import '../models/financial_account.dart';
import '../models/financial_transaction.dart';
import '../models/transaction_category.dart';

class FinanceRemoteDataSource {
  final FirebaseFirestore firestore;
  final FirebaseCallableClient functions;

  FinanceRemoteDataSource({required this.firestore, required this.functions});

  Stream<List<FinancialAccount>> watchAccounts(String organizationId) {
    return firestore
        .collection(FinanceFirestorePaths.accounts(organizationId))
        .orderBy('createdAt', descending: true)
        .snapshots(includeMetadataChanges: true)
        .where((snapshot) => !snapshot.metadata.isFromCache)
        .map(
          (snapshot) => snapshot.docs
              .map(FinancialAccount.fromFirestore)
              .toList(growable: false),
        );
  }

  Stream<List<FinancialTransaction>> watchTransactions(
    String organizationId, {
    int limit = 50,
  }) {
    if (limit < 1 || limit > 500) {
      throw ArgumentError('Invalid transaction limit');
    }

    return firestore
        .collection(FinanceFirestorePaths.transactions(organizationId))
        .orderBy('transactionDate', descending: true)
        .limit(limit)
        .snapshots(includeMetadataChanges: true)
        .where((snapshot) => !snapshot.metadata.isFromCache)
        .map(
          (snapshot) => snapshot.docs
              .map(FinancialTransaction.fromFirestore)
              .toList(growable: false),
        );
  }

  Stream<List<TransactionCategory>> watchCategories(String organizationId) {
    return firestore
        .collection(FinanceFirestorePaths.categories(organizationId))
        .orderBy('name')
        .snapshots(includeMetadataChanges: true)
        .where((snapshot) => !snapshot.metadata.isFromCache)
        .map(
          (snapshot) => snapshot.docs
              .map(TransactionCategory.fromFirestore)
              .toList(growable: false),
        );
  }

  Future<FinancialAccount?> getAccount({
    required String organizationId,
    required String accountId,
  }) async {
    final document = await firestore
        .doc(FinanceFirestorePaths.account(organizationId, accountId))
        .get(const GetOptions(source: Source.server));

    if (!document.exists) {
      return null;
    }

    return FinancialAccount.fromFirestore(document);
  }

  Future<void> createAccount(FinancialAccount account) async {
    await functions.call('financeCreateAccount', {
      'accountId': account.id,
      'organizationId': account.organizationId,
      'name': account.name,
      'type': account.type.name,
      'currency': account.currency,
      'openingBalanceMinor': account.openingBalanceMinor,
      'institutionName': account.institutionName,
      'lastFourDigits': account.lastFourDigits,
      'description': account.description,
      'iconKey': account.iconKey,
      'colorValue': account.colorValue,
    });
  }

  Future<void> createTransaction(FinancialTransaction transaction) async {
    transaction.validate();

    await functions.call('financeCreateTransaction', {
      'transactionId': transaction.id,
      'organizationId': transaction.organizationId,
      'accountId': transaction.accountId,
      'destinationAccountId': transaction.destinationAccountId,
      'categoryId': transaction.categoryId,
      'type': transaction.type.name,
      'amountMinor': transaction.amountMinor,
      'currency': transaction.currency,
      'title': transaction.title,
      'description': transaction.description,
      'referenceNumber': transaction.referenceNumber,
      'transactionDate': transaction.transactionDate.millisecondsSinceEpoch,
    });
  }

  Future<bool> resolveTransactionAttempt({
    required String organizationId,
    required String transactionId,
  }) async {
    final response = await functions.call('financeResolveTransaction', {
      'organizationId': organizationId,
      'transactionId': transactionId,
    });
    return switch (response) {
      {'status': 'recorded'} => true,
      {'status': 'closed'} => false,
      _ => throw StateError('Posting status is unavailable.'),
    };
  }

  Future<void> initializeCategories(String organizationId) async {
    await functions.call('financeInitializeCategories', {
      'organizationId': organizationId,
    });
  }

  Future<void> addCategory({
    required String organizationId,
    required String requestId,
    required String name,
    required TransactionType type,
  }) async {
    await functions.call('financeAddCategory', {
      'organizationId': organizationId,
      'requestId': requestId,
      'name': name,
      'type': type.name,
    });
  }

  Future<void> setCategoryArchived({
    required String organizationId,
    required String requestId,
    required String categoryId,
    required bool archived,
  }) async {
    await functions.call(
      archived ? 'financeArchiveCategory' : 'financeRestoreCategory',
      {
        'organizationId': organizationId,
        'requestId': requestId,
        'categoryId': categoryId,
      },
    );
  }

  Future<void> renameAccount({
    required FinancialAccount account,
    required String name,
    required String requestId,
  }) async {
    await functions.call('financeRenameAccount', {
      'organizationId': account.organizationId,
      'accountId': account.id,
      'name': name,
      'nameRevision': account.nameRevision,
      'requestId': requestId,
    });
  }

  Future<void> setDefaultAccount({
    required FinancialAccount account,
    required String requestId,
  }) async {
    await functions.call('financeSetDefaultAccount', {
      'organizationId': account.organizationId,
      'accountId': account.id,
      'requestId': requestId,
    });
  }

  Future<void> archiveAccount({
    required String organizationId,
    required String accountId,
  }) async {
    await functions.call('financeArchiveAccount', {
      'organizationId': organizationId,
      'accountId': accountId,
    });
  }

  Future<void> reverseTransaction({
    required String organizationId,
    required String transactionId,
    required String reason,
  }) async {
    await functions.call('financeReverseTransaction', {
      'organizationId': organizationId,
      'transactionId': transactionId,
      'reason': reason,
    });
  }
}
