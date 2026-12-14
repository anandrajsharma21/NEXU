import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexu/features/finance/data/models/financial_transaction.dart';
import 'package:nexu/features/finance/domain/enums/transaction_status.dart';
import 'package:nexu/features/finance/domain/enums/transaction_type.dart';
import 'package:nexu/features/finance/presentation/finance_screen.dart';
import 'package:nexu/features/finance/presentation/providers/finance_provider.dart';
import 'package:nexu/features/workspace/presentation/providers/workspace_provider.dart';

void main() {
  testWidgets(
    'older finance activity loads without repeating or losing recent entries',
    (tester) async {
      const scope = (organizationId: 'demo', userId: 'owner');
      final date = DateTime.utc(2025, 12, 1);
      final nextPage = StreamController<List<FinancialTransaction>>();
      addTearDown(nextPage.close);
      final textScale = ValueNotifier(1.0);
      addTearDown(textScale.dispose);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final items = List.generate(
        51,
        (index) => FinancialTransaction(
          id: 'transaction-$index',
          organizationId: scope.organizationId,
          accountId: 'till',
          type: index == 50 ? TransactionType.expense : TransactionType.income,
          status: index == 50
              ? TransactionStatus.completed
              : TransactionStatus.pending,
          amountMinor: 500,
          title: 'Transaction $index',
          referenceNumber: index == 50 ? 'Bill-FINAL-050' : null,
          transactionDate: date,
          createdBy: scope.userId,
          createdAt: date,
          updatedAt: date,
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            financeScopeProvider.overrideWithValue(scope),
            currentPermissionsProvider.overrideWithValue({}),
            financialAccountsProvider(scope)
                .overrideWith((_) => Stream.value([])),
            financialTransactionsProvider(scope)
                .overrideWith((_) => Stream.value(items.take(50).toList())),
            financialHistoryProvider((scope: scope, limit: 100))
                .overrideWith((_) => nextPage.stream),
          ],
          child: MaterialApp(
            darkTheme: ThemeData.dark(),
            builder: (context, child) => ValueListenableBuilder(
              valueListenable: textScale,
              builder: (context, scale, _) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
            ),
            home: const FinanceScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Transaction 50'), findsNothing);
      final more = find.text('Load older transactions');
      final listScroll = find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(more, 300, scrollable: listScroll);
      await tester.pumpAndSettle();
      await tester.tap(more);
      await tester.pump();
      expect(find.text('Transaction 0'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Loading older transactions'),
        findsOneWidget,
      );
      nextPage.add(items);
      await tester.pumpAndSettle();
      expect(find.text('Transaction 0'), findsOneWidget);
      expect(find.text('Transaction 50'), findsOneWidget);
      expect(more, findsNothing);

      final search = find.widgetWithText(TextField, 'Search transactions');
      await tester.ensureVisible(search);
      await tester.enterText(search, 'bill-final');
      await tester.pumpAndSettle();
      expect(find.text('Transaction 50'), findsOneWidget);
      expect(find.text('Transaction 0'), findsNothing);

      await tester.enterText(search, '');
      final status = find.widgetWithText(
        DropdownButtonFormField<TransactionStatus?>,
        'Status',
      );
      await tester.ensureVisible(status);
      await tester.tap(status);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Completed').hitTestable().last);
      await tester.pumpAndSettle();
      expect(find.text('Transaction 50'), findsOneWidget);
      expect(find.text('Transaction 0'), findsNothing);

      final type = find.widgetWithText(
        DropdownButtonFormField<TransactionType?>,
        'Type',
      );
      await tester.ensureVisible(type);
      await tester.tap(type);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Income').hitTestable().last);
      await tester.pumpAndSettle();
      expect(find.text('No matching transactions'), findsOneWidget);

      tester.view.devicePixelRatio = 1;
      for (final theme in Brightness.values) {
        tester.platformDispatcher.platformBrightnessTestValue = theme;
        for (final scale in [1.0, 1.5, 2.0]) {
          textScale.value = scale;
          for (final width in [
            320,
            360,
            390,
            600,
            768,
            1024,
            1280,
            1440,
            1920,
          ]) {
            tester.view.physicalSize = Size(width.toDouble(), 800);
            tester.state<ScrollableState>(listScroll).position.jumpTo(0);
            await tester.pumpAndSettle();
            await tester.scrollUntilVisible(
              search.hitTestable(),
              100,
              scrollable: listScroll,
            );
            await tester.pumpAndSettle();
            expect(search.hitTestable(), findsOneWidget);
            expect(
              tester.takeException(),
              isNull,
              reason: '$theme $scale $width',
            );
          }
        }
      }
    },
  );
}
