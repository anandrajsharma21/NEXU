import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/firebase_environment.dart';

import '../../../../core/security/app_permission.dart';
import '../../../../core/services/firebase_callable_client.dart';
import '../../../../core/services/local_attempt_ids.dart';
import '../../../workspace/presentation/providers/workspace_provider.dart';
import '../../data/datasources/finance_remote_datasource.dart';
import '../../data/models/financial_account.dart';
import '../../data/models/financial_transaction.dart';
import '../../data/models/transaction_category.dart';
import '../../data/repositories/firebase_finance_repository.dart';
import '../../domain/repositories/finance_repository.dart';

final financeRemoteDataSourceProvider = Provider<FinanceRemoteDataSource>((
  ref,
) {
  return FinanceRemoteDataSource(
    firestore: FirebaseEnvironment.firestore,
    functions: FirebaseCallableClient(),
  );
});

final financeRepositoryProvider = Provider<FinanceRepository>((ref) {
  return FirebaseFinanceRepository(
    remoteDataSource: ref.watch(financeRemoteDataSourceProvider),
  );
});

typedef FinanceScope = ({String organizationId, String userId});

final financeAttemptStoreProvider = Provider.autoDispose
    .family<LocalAttemptIds, FinanceScope>(
      (ref, scope) =>
          LocalAttemptIds('finance-post', scope.organizationId, scope.userId),
    );

final financeAttemptsProvider = FutureProvider.autoDispose
    .family<List<String>, FinanceScope>(
      (ref, scope) => ref.watch(financeAttemptStoreProvider(scope)).read(),
    );

final financeScopeProvider = Provider.autoDispose<FinanceScope?>((ref) {
  final workspace = ref.watch(currentWorkspaceProvider);
  final canView = ref.watch(hasPermissionProvider(AppPermission.viewFinance));
  if (workspace == null || !canView) return null;
  return (
    organizationId: workspace.organizationId,
    userId: workspace.member.userId,
  );
});

// A change of user or workspace creates a distinct stream. Never show a
// previous tenant's snapshot while loading the next workspace.
final financialAccountsProvider = StreamProvider.autoDispose
    .family<List<FinancialAccount>, FinanceScope>((ref, scope) {
      return ref
          .watch(financeRepositoryProvider)
          .watchAccounts(scope.organizationId);
    });

final financialTransactionsProvider = StreamProvider.autoDispose
    .family<List<FinancialTransaction>, FinanceScope>((ref, scope) {
      return ref
          .watch(financeRepositoryProvider)
          .watchTransactions(scope.organizationId, limit: 50);
    });

final financialHistoryProvider = StreamProvider.autoDispose
    .family<List<FinancialTransaction>, ({FinanceScope scope, int limit})>(
      (ref, key) => ref
          .watch(financeRepositoryProvider)
          .watchTransactions(key.scope.organizationId, limit: key.limit),
    );

final transactionCategoriesProvider = StreamProvider.autoDispose
    .family<List<TransactionCategory>, FinanceScope>((ref, scope) {
      return ref
          .watch(financeRepositoryProvider)
          .watchCategories(scope.organizationId);
    });
