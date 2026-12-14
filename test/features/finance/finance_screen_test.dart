import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexu/core/security/app_permission.dart';
import 'package:nexu/features/finance/data/models/financial_account.dart';
import 'package:nexu/features/finance/data/models/financial_transaction.dart';
import 'package:nexu/features/finance/domain/enums/financial_account_type.dart';
import 'package:nexu/features/finance/domain/enums/transaction_type.dart';
import 'package:nexu/features/finance/domain/repositories/finance_repository.dart';
import 'package:nexu/features/finance/presentation/finance_screen.dart';
import 'package:nexu/features/finance/presentation/providers/finance_provider.dart';
import 'package:nexu/features/workspace/presentation/providers/workspace_provider.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class _FinanceRepository implements FinanceRepository {
  String? categoryName;
  TransactionType? categoryType;

  @override
  Future<void> addCategory({
    required String organizationId,
    required String requestId,
    required String name,
    required TransactionType type,
  }) async {
    categoryName = name;
    categoryType = type;
  }

  FinancialTransaction? posted;
  String? resolved;

  @override
  Future<void> createTransaction(FinancialTransaction transaction) async {
    posted = transaction;
    throw FirebaseFunctionsException(
      code: 'unavailable',
      message: 'No response',
    );
  }

  @override
  Future<bool> resolveTransactionAttempt({
    required String organizationId,
    required String transactionId,
  }) async {
    resolved = transactionId;
    return true;
  }

  final requests = <FinancialAccount>[];
  final renames =
      <({FinancialAccount account, String name, String requestId})>[];

  @override
  Future<void> renameAccount({
    required FinancialAccount account,
    required String name,
    required String requestId,
  }) async {
    renames.add((account: account, name: name, requestId: requestId));
    if (renames.length == 1) {
      throw FirebaseFunctionsException(
        code: 'unavailable',
        message: 'No response',
      );
    }
  }

  @override
  Future<void> createAccount(FinancialAccount account) async {
    requests.add(account);
    if (requests.length == 1) {
      throw FirebaseFunctionsException(
        code: 'unavailable',
        message: 'No response',
      );
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  const scope = (organizationId: 'org-a', userId: 'owner');

  testWidgets(
    'two category dialogs fit a phone and create an income category',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 630);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final repository = _FinanceRepository();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            financeScopeProvider.overrideWithValue(scope),
            financeRepositoryProvider.overrideWithValue(repository),
            currentPermissionsProvider.overrideWithValue({
              AppPermission.manageAccounts,
            }),
            financialAccountsProvider(scope)
                .overrideWith((_) => Stream.value([])),
            financialTransactionsProvider(scope)
                .overrideWith((_) => Stream.value([])),
            transactionCategoriesProvider(scope)
                .overrideWith((_) => Stream.value([])),
          ],
          child: MaterialApp(
            theme: ThemeData.dark(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: const FinanceScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final manage = find.text('Manage categories');
      await tester.scrollUntilVisible(manage, 220);
      await tester.pumpAndSettle();
      await tester.tap(manage);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add category'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), 'Wholesale services');
      await tester.tap(find.widgetWithText(FilledButton, 'Add category').last);
      await tester.pumpAndSettle();
      expect(repository.categoryName, 'Wholesale services');
      expect(repository.categoryType, TransactionType.income);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('an unconfirmed posting is recovered after recreating the app', (
    tester,
  ) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final repository = _FinanceRepository();
    final account = FinancialAccount.create(
      id: 'till',
      organizationId: scope.organizationId,
      name: 'Till',
      type: FinancialAccountType.cash,
      createdBy: scope.userId,
    ).copyWith(isDefault: true);
    Widget app() => ProviderScope(
      overrides: [
        financeScopeProvider.overrideWithValue(scope),
        financeRepositoryProvider.overrideWithValue(repository),
        hasPermissionProvider(AppPermission.manageAccounts)
            .overrideWithValue(false),
        hasPermissionProvider(AppPermission.createTransaction)
            .overrideWithValue(true),
        hasPermissionProvider(AppPermission.reverseTransaction)
            .overrideWithValue(false),
        financialAccountsProvider(scope)
            .overrideWith((_) => Stream.value([account])),
        financialTransactionsProvider(scope)
            .overrideWith((_) => Stream.value([])),
        transactionCategoriesProvider(scope)
            .overrideWith((_) => Stream.value([])),
      ],
      child: const MaterialApp(home: FinanceScreen()),
    );
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Record transaction'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Title'),
      'Recovered posting',
    );
    final amount = find.widgetWithText(TextFormField, 'Amount (INR)');
    await tester.ensureVisible(amount);
    await tester.enterText(amount, '12.50');
    final post = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.widgetWithText(FilledButton, 'Record transaction'),
    );
    await tester.tap(post);
    await tester.pumpAndSettle();
    expect(repository.posted?.amountMinor, 1250);
    expect(repository.posted?.accountId, 'till');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.text('Record transaction'), findsNothing);
    await tester.tap(find.text('Check pending posting'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Check status'));
    await tester.pumpAndSettle();
    expect(repository.resolved, repository.posted?.id);
    expect(find.text('Record transaction'), findsOneWidget);
    expect(find.text('Check pending posting'), findsNothing);
  });

  testWidgets('rename retries the same account revision from a narrow dialog', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final repository = _FinanceRepository();
    final account = FinancialAccount(
      id: 'cash',
      organizationId: scope.organizationId,
      name: 'Cash in the drawer',
      nameRevision: 3,
      type: FinancialAccountType.cash,
      currentBalanceMinor: 100,
      createdBy: scope.userId,
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          financeScopeProvider.overrideWithValue(scope),
          financeRepositoryProvider.overrideWithValue(repository),
          hasPermissionProvider(AppPermission.manageAccounts)
              .overrideWithValue(true),
          hasPermissionProvider(AppPermission.createTransaction)
              .overrideWithValue(false),
          hasPermissionProvider(AppPermission.reverseTransaction)
              .overrideWithValue(false),
          financialAccountsProvider(scope)
              .overrideWith((_) => Stream.value([account])),
          financialTransactionsProvider(scope)
              .overrideWith((_) => Stream.value([])),
        ],
        child: MaterialApp(
          theme: ThemeData.dark(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: const FinanceScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final menu = find.byTooltip('Actions for Cash in the drawer');
    await tester.scrollUntilVisible(menu, 220);
    await tester.pumpAndSettle();
    await tester.tap(menu);
    await tester.pumpAndSettle();
    expect(find.text('Archive account'), findsNothing);
    await tester.tap(find.text('Rename account'));
    await tester.pumpAndSettle();
    expect(find.byType(TextFormField), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'Petty cash');
    await tester.tap(find.widgetWithText(FilledButton, 'Rename account'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Retry'));
    await tester.pumpAndSettle();
    expect(repository.renames.length, 2);
    expect(repository.renames.first, repository.renames.last);
    expect(repository.renames.last.account.nameRevision, 3);
    expect(repository.renames.last.name, 'Petty cash');
    expect(tester.takeException(), isNull);
  });

  testWidgets('account retry keeps its request ID and waits for confirmation', (
    tester,
  ) async {
    final repository = _FinanceRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          financeScopeProvider.overrideWithValue(scope),
          financeRepositoryProvider.overrideWithValue(repository),
          hasPermissionProvider(AppPermission.manageAccounts)
              .overrideWithValue(true),
          hasPermissionProvider(AppPermission.createTransaction)
              .overrideWithValue(false),
          hasPermissionProvider(AppPermission.reverseTransaction)
              .overrideWithValue(false),
          financialAccountsProvider(scope)
              .overrideWith((_) => Stream.value([])),
          financialTransactionsProvider(scope)
              .overrideWith((_) => Stream.value([])),
        ],
        child: const MaterialApp(home: FinanceScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Add account'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Cash drawer');
    await tester.enterText(find.byType(TextFormField).last, '125.25');
    await tester.tap(find.widgetWithText(FilledButton, 'Add account').last);
    await tester.pumpAndSettle();
    expect(find.text('Account created'), findsNothing);
    expect(repository.requests.single.openingBalanceMinor, 12525);
    await tester.tap(find.widgetWithText(FilledButton, 'Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Account created'), findsOneWidget);
    expect(repository.requests, hasLength(2));
    expect(repository.requests.first.id, repository.requests.last.id);
    expect(repository.requests.last.organizationId, scope.organizationId);
  });

  testWidgets('a user without finance access sees no account actions', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [financeScopeProvider.overrideWithValue(null)],
        child: const MaterialApp(home: FinanceScreen()),
      ),
    );
    expect(find.text('Finance access is required.'), findsOneWidget);
    expect(find.text('Add account'), findsNothing);
  });
}
