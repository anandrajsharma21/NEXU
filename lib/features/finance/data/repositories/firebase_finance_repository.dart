import '../../domain/repositories/finance_repository.dart';
import '../../domain/enums/transaction_type.dart';

import '../datasources/finance_remote_datasource.dart';
import '../models/financial_account.dart';
import '../models/financial_transaction.dart';
import '../models/transaction_category.dart';

class FirebaseFinanceRepository implements FinanceRepository {
  final FinanceRemoteDataSource remoteDataSource;

  FirebaseFinanceRepository({required this.remoteDataSource});

  @override
  Stream<List<FinancialAccount>> watchAccounts(String organizationId) {
    return remoteDataSource.watchAccounts(organizationId);
  }

  @override
  Stream<List<FinancialTransaction>> watchTransactions(
    String organizationId, {
    int limit = 50,
  }) {
    return remoteDataSource.watchTransactions(organizationId, limit: limit);
  }

  @override
  Stream<List<TransactionCategory>> watchCategories(String organizationId) {
    return remoteDataSource.watchCategories(organizationId);
  }

  @override
  Future<FinancialAccount?> getAccount({
    required String organizationId,
    required String accountId,
  }) {
    return remoteDataSource.getAccount(
      organizationId: organizationId,
      accountId: accountId,
    );
  }

  @override
  Future<void> createAccount(FinancialAccount account) async {
    if (account.name.trim().isEmpty) {
      throw ArgumentError('Account name is required');
    }

    await remoteDataSource.createAccount(account);
  }

  @override
  Future<void> renameAccount({
    required FinancialAccount account,
    required String name,
    required String requestId,
  }) {
    return remoteDataSource.renameAccount(
      account: account,
      name: name,
      requestId: requestId,
    );
  }

  @override
  Future<void> setDefaultAccount({
    required FinancialAccount account,
    required String requestId,
  }) => remoteDataSource.setDefaultAccount(
    account: account,
    requestId: requestId,
  );

  @override
  Future<void> createTransaction(FinancialTransaction transaction) async {
    transaction.validate();

    await remoteDataSource.createTransaction(transaction);
  }

  @override
  Future<bool> resolveTransactionAttempt({
    required String organizationId,
    required String transactionId,
  }) => remoteDataSource.resolveTransactionAttempt(
    organizationId: organizationId,
    transactionId: transactionId,
  );

  @override
  Future<void> initializeCategories(String organizationId) {
    return remoteDataSource.initializeCategories(organizationId);
  }

  @override
  Future<void> addCategory({
    required String organizationId,
    required String requestId,
    required String name,
    required TransactionType type,
  }) => remoteDataSource.addCategory(
    organizationId: organizationId,
    requestId: requestId,
    name: name,
    type: type,
  );

  @override
  Future<void> setCategoryArchived({
    required String organizationId,
    required String requestId,
    required String categoryId,
    required bool archived,
  }) => remoteDataSource.setCategoryArchived(
    organizationId: organizationId,
    requestId: requestId,
    categoryId: categoryId,
    archived: archived,
  );

  @override
  Future<void> archiveAccount({
    required String organizationId,
    required String accountId,
  }) {
    return remoteDataSource.archiveAccount(
      organizationId: organizationId,
      accountId: accountId,
    );
  }

  @override
  Future<void> reverseTransaction({
    required String organizationId,
    required String transactionId,
    required String reason,
  }) async {
    if (reason.trim().isEmpty) {
      throw ArgumentError('Reversal reason is required');
    }

    await remoteDataSource.reverseTransaction(
      organizationId: organizationId,
      transactionId: transactionId,
      reason: reason.trim(),
    );
  }
}
