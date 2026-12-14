import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexu/core/security/app_permission.dart';
import 'package:nexu/features/inventory/presentation/inventory_provider.dart';
import 'package:nexu/features/invoices/presentation/invoice_screen.dart';
import 'package:nexu/features/workspace/presentation/providers/workspace_provider.dart';

void main() {
  const scope = (organizationId: 'demo', userId: 'owner');
  for (final mode in Brightness.values) {
    for (final scale in [1.0, 1.5, 2.0]) {
      testWidgets('invoice confirmation fits in ${mode.name} at ${scale}x', (
        tester,
      ) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(320, 600);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              inventoryScopeProvider.overrideWithValue(scope),
              hasPermissionProvider(AppPermission.cancelInvoice)
                  .overrideWithValue(true),
              invoiceHistoryProvider(scope).overrideWith(
                (_) async => [
                  {
                    'draftNumber': 'Draft RAD 1',
                    'status': 'draft',
                    'reference': 'North depot',
                    'paymentTerms': 'Due within 15 days',
                    'totalMinor': 25000,
                    'taxMinor': 0,
                    'lines': [
                      {
                        'productName': 'Very long product description for invoice layout testing',
                        'quantity': 1,
                      },
                    ],
                  },
                  {
                    'invoiceNumber': 'INV/2026/000042',
                    'status': 'issued',
                    'reference': 'South depot',
                    'totalMinor': 90000,
                    'taxMinor': 1000,
                    'creditNoteCount': 1,
                    'creditedMinor': 15000,
                    'lines': [],
                  },
                ],
              ),
            ],
            child: MaterialApp(
              theme: ThemeData(brightness: mode),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: const InvoiceScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextFormField), 'North depot');
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        expect(find.text('INV/2026/000042'), findsNothing);
        final list = find.byType(ListView);
        final scrollable = find
            .descendant(of: list, matching: find.byType(Scrollable))
            .first;
        final draft = find.text('Draft RAD 1');
        await tester.scrollUntilVisible(draft, 180, scrollable: scrollable);
        await tester.tap(draft);
        await tester.pumpAndSettle();
        final issue = find.text('Issue invoice');
        await tester.scrollUntilVisible(issue, 180, scrollable: scrollable);
        await tester.pumpAndSettle();
        await tester.ensureVisible(issue);
        await tester.pumpAndSettle();
        await tester.tap(issue);
        await tester.pumpAndSettle();
        for (final width in [
          320.0,
          360.0,
          390.0,
          600.0,
          768.0,
          1024.0,
          1280.0,
          1440.0,
          1920.0,
        ]) {
          tester.view.physicalSize = Size(width, 600);
          await tester.pumpAndSettle();
          expect(
            find.widgetWithText(FilledButton, 'Issue invoice').hitTestable(),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull, reason: 'width $width');
        }
        await tester.tap(find.widgetWithText(TextButton, 'Back'));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
      });
    }
  }
}
