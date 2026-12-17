import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexu/core/services/firebase_callable_client.dart';
import 'package:nexu/core/utils/india_business_time.dart';
import 'package:nexu/features/finance/data/models/transaction_category.dart';
import 'package:nexu/features/finance/domain/enums/transaction_type.dart';
import 'package:nexu/features/finance/domain/utils/money_utils.dart';
import 'package:nexu/features/finance/presentation/monthly_activity_screen.dart';
import 'package:nexu/features/finance/presentation/providers/finance_provider.dart';

class _BudgetClient extends FirebaseCallableClient {
  Map<String, Object?>? update;

  @override
  Future<Object?> call(String name, Map<String, Object?> data) async {
    expect(data['categoryId'], 'office');
    if (name == 'financeSetExpenseBudget') {
      update = data;
      return {'success': true};
    }
    expect(name, 'financeMonthlyActivity');
    return {
      'expense': 1200,
      'budgetMinor': update?['amountMinor'] ?? 2500,
      'budgetRevision': 2,
    };
  }
}

void main() {
  testWidgets(
    'current outstanding balances open separately from monthly activity',
    (tester) async {
      const scope = (organizationId: 'workspace', userId: 'owner');
      final month = IndiaBusinessTime.calendarTime(DateTime.now());
      String? filename;
      String? downloaded;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            financeScopeProvider.overrideWithValue(scope),
            reportFileSaverProvider.overrideWithValue((name, csv) async {
              filename = name;
              downloaded = csv;
              return null;
            }),
            monthlyActivityProvider((
              scope: scope,
              year: month.year,
              month: month.month,
            )).overrideWith(
              (_) async => {'income': 100, 'expense': 200, 'transfer': 0},
            ),
            outstandingBalancesProvider(scope).overrideWith(
              (_) async => {
                'receivablesMinor': 12500,
                'payablesMinor': 50000,
                'supplierRefundsDueMinor': 2000,
                'ledgerReceivablesMinor': 14500,
                'ledgerPayablesMinor': 50000,
                'receivablesDifferenceMinor': -2000,
                'payablesDifferenceMinor': 0,
              },
            ),
          ],
          child: const MaterialApp(home: MonthlyActivityScreen()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Outstanding balances'));
      await tester.pumpAndSettle();
      expect(
        find.widgetWithText(ListTile, 'Customer receivables'),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(ListTile, 'Supplier payables'),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(ListTile, 'Supplier refunds due'),
        findsOneWidget,
      );
      final download = find.text('Download balances CSV');
      expect(
        find.widgetWithText(ListTile, MoneyUtils.format(-2000)),
        findsOneWidget,
      );
      await tester.ensureVisible(download);
      await tester.pumpAndSettle();
      expect(download.hitTestable(), findsOneWidget);
      await tester.tap(download);
      await tester.pumpAndSettle();
      expect(filename, startsWith('NEXU-outstanding-balances-'));
      expect(downloaded, contains('Customer receivables,INR,12500'));
      expect(downloaded, contains('Supplier payables,INR,50000'));
      expect(downloaded, contains('Supplier refunds due,INR,2000'));
      expect(downloaded, contains('Receivables difference,INR,-2000'));
      expect(downloaded, contains('Payables difference,INR,0'));
    },
  );

  testWidgets('reports edit an individual expense category budget', (
    tester,
  ) async {
    const scope = (organizationId: 'workspace', userId: 'owner');
    final month = IndiaBusinessTime.calendarTime(DateTime.now());
    final client = _BudgetClient();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          financeScopeProvider.overrideWithValue(scope),
          monthlyFinanceClientProvider.overrideWithValue(client),
          monthlyActivityProvider((
            scope: scope,
            year: month.year,
            month: month.month,
          )).overrideWith(
            (_) async => {'income': 0, 'expense': 2400, 'transfer': 0},
          ),
          transactionCategoriesProvider(scope).overrideWith(
            (_) => Stream.value([
              TransactionCategory(
                id: 'office',
                organizationId: scope.organizationId,
                name: 'Office supplies',
                type: TransactionType.expense,
                createdAt: month,
                updatedAt: month,
              ),
            ]),
          ),
        ],
        child: const MaterialApp(home: MonthlyActivityScreen()),
      ),
    );
    await tester.pumpAndSettle();
    final section = find.text('Category budgets').hitTestable();
    await tester.scrollUntilVisible(section, 150);
    await tester.pumpAndSettle();
    await tester.tap(section);
    await tester.pumpAndSettle();
    final select = find.widgetWithText(
      DropdownButtonFormField<String>,
      'Expense category',
    );
    await tester.ensureVisible(select);
    await tester.pumpAndSettle();
    await tester.tap(select);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Office supplies').hitTestable().last);
    await tester.pumpAndSettle();
    final edit = find.text('Edit category budget');
    await tester.ensureVisible(edit);
    await tester.pumpAndSettle();
    await tester.tap(edit);
    await tester.pumpAndSettle();
    expect(find.text('Budget for Office supplies'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), '30.50');
    await tester.tap(find.text('Save budget'));
    await tester.pumpAndSettle();
    expect(client.update?['amountMinor'], 3050);
    expect(client.update?['revision'], 2);
    expect(find.text('Category budget remaining'), findsOneWidget);
    expect(find.text(MoneyUtils.format(1850)), findsOneWidget);
  });

  testWidgets(
    'over-budget spending and the budget editor fit a narrow screen',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      const scope = (organizationId: 'workspace', userId: 'owner');
      final today = IndiaBusinessTime.calendarTime(DateTime.now());
      final key = (scope: scope, year: today.year, month: today.month);
      String? filename;
      String? downloaded;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            financeScopeProvider.overrideWithValue(scope),
            reportFileSaverProvider.overrideWithValue((name, csv) async {
              filename = name;
              downloaded = csv;
              return null;
            }),
            monthlyActivityProvider(key).overrideWith(
              (_) async => {
                'income': 10000,
                'expense': 14500,
                'transfer': 0,
                'budgetMinor': 12000,
                'budgetRevision': 1,
              },
            ),
          ],
          child: MaterialApp(
            theme: ThemeData.dark(),
            home: const MonthlyActivityScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(MoneyUtils.format(-2500)), findsOneWidget);
      await tester.drag(find.byType(ListView), const Offset(0, -480));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit budget'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), '-1');
      await tester.tap(find.text('Save budget'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Enter a non-negative amount'),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      String? clipboard;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboard = (call.arguments as Map)['text'] as String;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await tester.drag(find.byType(ListView), const Offset(0, -480));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Copy report as CSV'));
      await tester.pumpAndSettle();
      expect(clipboard, contains('Asia/Kolkata,Budget remaining,INR,-2500'));
      final download = find.text('Download monthly CSV');
      await tester.ensureVisible(download);
      await tester.tap(download);
      await tester.pumpAndSettle();
      expect(filename, startsWith('NEXU-monthly-activity-'));
      expect(downloaded, clipboard);
      expect(tester.takeException(), isNull);
    },
  );
}
