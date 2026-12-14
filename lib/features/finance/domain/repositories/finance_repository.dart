import '../../data/models/financial_account.dart';
import '../../data/models/financial_transaction.dart';
import '../../data/models/transaction_category.dart';
import '../enums/transaction_type.dart';

abstract class FinanceRepository {
  Stream<List<FinancialAccount>> watchAccounts(String organizationId);

  Stream<List<FinancialTransaction>> watchTransactions(
    String organizationId, {
    int limit = 50,
  });

  Stream<List<TransactionCategory>> watchCategories(String organizationId);

  Future<FinancialAccount?> getAccount({
    required String organizationId,
    required String accountId,
  });

  Future<void> createAccount(FinancialAccount account);

  Future<void> renameAccount({
    required FinancialAccount account,
    required String name,
    required String requestId,
  });

  Future<void> setDefaultAccount({
    required FinancialAccount account,
    required String requestId,
  });

  Future<void> createTransaction(FinancialTransaction transaction);

  Future<bool> resolveTransactionAttempt({
    required String organizationId,
    required String transactionId,
  });

  Future<void> initializeCategories(String organizationId);

  Future<void> addCategory({
    required String organizationId,
    required String requestId,
    required String name,
    required TransactionType type,
  });

  Future<void> setCategoryArchived({
    required String organizationId,
    required String requestId,
    required String categoryId,
    required bool archived,
  });

  Future<void> archiveAccount({
    required String organizationId,
    required String accountId,
  });

  Future<void> reverseTransaction({
    required String organizationId,
    required String transactionId,
    required String reason,
  });
}
