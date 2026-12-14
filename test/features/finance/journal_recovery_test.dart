import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexu/core/services/firebase_callable_client.dart';
import 'package:nexu/features/finance/presentation/journal_screen.dart';
import 'package:nexu/features/finance/presentation/providers/finance_provider.dart';
import 'package:nexu/features/inventory/data/inventory_repository.dart';
import 'package:nexu/features/inventory/presentation/inventory_provider.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class _Posting extends InventoryRepository {
  Map<String, Object?>? attempt;

  @override
  String newId(InventoryScope scope) => 'journal-01';

  @override
  Future<void> mutate(
    InventoryScope scope,
    String function,
    Map<String, Object?> payload,
  ) async {
    expect(function, 'accountingPostJournal');
    attempt = payload;
    throw StateError('Connection interrupted');
  }
}

class _Recovery extends FirebaseCallableClient {
  Map<String, Object?>? attempt;

  @override
  Future<Object?> call(String name, Map<String, Object?> data) async {
    expect(name, 'accountingResolveJournal');
    attempt = data;
    return {'status': 'closed'};
  }
}

class _PeriodReport extends FirebaseCallableClient {
  @override
  Future<Object?> call(String name, Map<String, Object?> data) async {
    expect(name, 'accountingPeriod');
    expect(data['organizationId'], 'workspace');
    return {
      'count': 3,
      'accounts': [
        {'id': 'cash', 'type': 'Asset', 'debitMinor': 1500, 'creditMinor': 400},
      ],
      'cashFlowMinor': {
        'operating': 1200,
        'investing': -400,
        'financing': 0,
        'unclassified': 300,
      },
    };
  }
}

void main() {
  testWidgets(
    'date range report displays classified and net manual cash flow',
    (tester) async {
      const scope = (organizationId: 'workspace', userId: 'owner');
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            financeScopeProvider.overrideWithValue(scope),
            journalClientProvider.overrideWithValue(_PeriodReport()),
            journalAttemptsProvider(scope).overrideWith((_) async => []),
            journalOverviewProvider(scope)
                .overrideWith((_) async => {'accounts': [], 'journals': []}),
          ],
          child: const MaterialApp(home: JournalScreen()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Report by date range'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save').hitTestable());
      await tester.pumpAndSettle();
      expect(find.text('Operating cash flow'), findsOneWidget);
      expect(find.text('Unclassified cash flow'), findsOneWidget);
      expect(find.widgetWithText(ListTile, '-INR 4.00'), findsOneWidget);
      expect(find.widgetWithText(ListTile, 'INR 11.00'), findsOneWidget);
    },
  );

  testWidgets('unconfirmed journal survives reopening Accounting', (
    tester,
  ) async {
    final previousPreferences = SharedPreferencesAsyncPlatform.instance;
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    addTearDown(
      () => SharedPreferencesAsyncPlatform.instance = previousPreferences,
    );
    const scope = (organizationId: 'workspace', userId: 'owner');
    final posting = _Posting();
    final recovery = _Recovery();

    Widget app() => ProviderScope(
      overrides: [
        financeScopeProvider.overrideWithValue(scope),
        inventoryRepositoryProvider.overrideWithValue(posting),
        journalClientProvider.overrideWithValue(recovery),
        journalOverviewProvider(scope).overrideWith(
          (_) async => {
            'accounts': [
              {
                'id': 'cash',
                'name': 'Demo cash',
                'type': 'Asset',
                'debitMinor': 0,
                'creditMinor': 0,
              },
              {
                'id': 'revenue',
                'name': 'Demo revenue',
                'type': 'Revenue',
                'debitMinor': 0,
                'creditMinor': 0,
              },
            ],
            'journals': [],
          },
        ),
      ],
      child: const MaterialApp(home: JournalScreen()),
    );

    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    final add = find.widgetWithText(TextButton, 'Add journal entry');
    await tester.tap(add);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Memo'),
      'Test journal',
    );
    final cashFlow = find.widgetWithText(
      DropdownButtonFormField<String?>,
      'Cash flow type',
    );
    await tester.ensureVisible(cashFlow);
    await tester.pumpAndSettle();
    await tester.tap(cashFlow);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Operating').hitTestable().last);
    await tester.pumpAndSettle();
    final accounts = find.widgetWithText(
      DropdownButtonFormField<String>,
      'Ledger account',
    );
    final amounts = find.widgetWithText(TextFormField, 'Amount (INR)');
    for (final (index, name) in ['Demo cash', 'Demo revenue'].indexed) {
      await tester.ensureVisible(accounts.at(index));
      await tester.pumpAndSettle();
      await tester.tap(accounts.at(index));
      await tester.pumpAndSettle();
      await tester.tap(find.text(name).hitTestable().last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(amounts.at(index));
      await tester.enterText(amounts.at(index), '5.50');
    }
    await tester.tap(find.widgetWithText(FilledButton, 'Post journal'));
    await tester.pumpAndSettle();
    expect(posting.attempt?['id'], 'journal-01');
    expect(posting.attempt?['cashActivity'], 'operating');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(tester.widget<TextButton>(add).onPressed, isNull);
    await tester.tap(find.widgetWithText(TextButton, 'Check journal status'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Check status'));
    await tester.pumpAndSettle();

    expect(recovery.attempt, {
      'organizationId': 'workspace',
      'id': 'journal-01',
    });
    expect(tester.widget<TextButton>(add).onPressed, isNotNull);
    expect(
      find.text('Unposted journal closed. You can enter it again.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
