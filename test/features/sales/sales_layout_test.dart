import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexu/core/security/app_permission.dart';
import 'package:nexu/features/inventory/presentation/inventory_provider.dart';
import 'package:nexu/features/sales/presentation/sales_screen.dart';
import 'package:nexu/features/workspace/domain/models/business_type.dart';
import 'package:nexu/features/workspace/domain/models/organization.dart';
import 'package:nexu/features/workspace/domain/models/organization_member.dart';
import 'package:nexu/features/workspace/domain/models/workspace_access.dart';
import 'package:nexu/features/workspace/presentation/providers/workspace_provider.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  const scope = (organizationId: 'demo', userId: 'owner');
  final workspace = WorkspaceAccess(
    organization: Organization(
      id: 'demo',
      ownerId: 'owner',
      name: 'Demo',
      businessType: BusinessType.retail,
    ),
    member: OrganizationMember.owner(userId: 'owner', organizationId: 'demo'),
  );

  testWidgets(
    'Sales searches invoice numbers and filters partially posted credit sales',
    (tester) async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1024, 800);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      const sales = (scope: scope, collection: 'sales');
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentWorkspaceProvider.overrideWithValue(workspace),
            currentPermissionsProvider.overrideWithValue({
              AppPermission.viewSales,
            }),
            inventoryItemsProvider(sales).overrideWith(
              (_) => Stream.value([
                {
                  'id': 'credit-sale',
                  'productName': 'Credit order',
                  'lines': [
                    {'productName': 'Copper cable'},
                  ],
                  'quantity': 1,
                  'totalMinor': 8000,
                  'invoiceNumber': 'T/2026/00000021',
                  'paymentMethod': 'credit',
                  'financeStatus': 'partiallyPosted',
                  'status': 'completed',
                },
                {
                  'id': 'cash-sale',
                  'productName': 'Cash order',
                  'quantity': 1,
                  'totalMinor': 4000,
                  'invoiceNumber': 'T/2026/00000022',
                  'paymentMethod': 'cash',
                  'financeStatus': 'posted',
                  'status': 'completed',
                },
              ]),
            ),
          ],
          child: const MaterialApp(home: SalesScreen()),
        ),
      );
      await tester.pumpAndSettle();
      final search = find.widgetWithText(TextFormField, 'Search sales');
      await tester.enterText(search, '  T/2026/00000021 copper ');
      await tester.pumpAndSettle();
      expect(find.text('Credit order'), findsOneWidget);
      expect(find.text('Cash order'), findsNothing);
      await tester.enterText(search, '');
      await tester.pumpAndSettle();
      FocusManager.instance.primaryFocus?.unfocus();
      final finance = find.byType(DropdownButtonFormField<String>).last;
      await tester.tap(finance);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Partially posted').last);
      await tester.pumpAndSettle();
      expect(find.text('Credit order'), findsOneWidget);
      expect(find.text('Cash order'), findsNothing);
      await tester.tap(find.widgetWithText(ChoiceChip, 'cancelled'));
      await tester.pumpAndSettle();
      expect(find.text('No matching sales'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final brightness in Brightness.values) {
    for (final scale in [1.0, 1.5, 2.0]) {
      testWidgets('Sales stays navigable in ${brightness.name} at ${scale}x', (
        tester,
      ) async {
        SharedPreferencesAsyncPlatform.instance =
            InMemorySharedPreferencesAsync.empty();
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetViewInsets);
        const products = (scope: scope, collection: 'productCatalogue');
        const customers = (scope: scope, collection: 'customers');
        const sales = (scope: scope, collection: 'sales');
        final longName = List.filled(9, 'Long product name').join(' ');
        tester.view.physicalSize = const Size(320, 700);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              currentWorkspaceProvider.overrideWithValue(workspace),
              currentPermissionsProvider.overrideWithValue({
                AppPermission.viewSales,
                AppPermission.createSale,
                AppPermission.applyDiscount,
              }),
              inventoryItemsProvider(products).overrideWith(
                (_) => Stream.value([
                  {
                    'id': 'p',
                    'name': longName,
                    'stockQuantity': 50,
                    'sellingPriceMinor': 8000,
                    'isArchived': false,
                  },
                ]),
              ),
              inventoryItemsProvider(customers)
                  .overrideWith((_) => Stream.value([])),
              inventoryItemsProvider(sales).overrideWith(
                (_) => Stream.value([
                  {
                    'id': 's',
                    'productName': longName,
                    'quantity': 1,
                    'totalMinor': 8000,
                    'paymentMethod': 'cash',
                    'financeStatus': 'posted',
                    'status': 'completed',
                  },
                ]),
              ),
            ],
            child: MaterialApp(
              theme: ThemeData(brightness: brightness),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: const SalesScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final checkout = find.text('Checkout cart');
        final quantity = find.widgetWithText(TextField, 'Quantity');
        await tester.ensureVisible(quantity);
        await tester.tap(quantity);
        tester.view.viewInsets = const FakeViewPadding(bottom: 275);
        await tester.pumpAndSettle();
        await tester.ensureVisible(checkout);
        await tester.pumpAndSettle();
        expect(checkout.hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
        FocusManager.instance.primaryFocus?.unfocus();
        tester.view.resetViewInsets();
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
          tester.view.physicalSize = Size(width, 700);
          final scroll = find.byType(CustomScrollView);
          final scrollable = find
              .descendant(of: scroll, matching: find.byType(Scrollable))
              .first;
          await tester.pumpAndSettle();
          await tester.scrollUntilVisible(
            find.text('Sales history'),
            280,
            scrollable: scrollable,
          );
          await tester.pumpAndSettle();
          expect(
            find.text('Sales history').hitTestable(),
            findsOneWidget,
            reason: 'width $width',
          );
          expect(tester.takeException(), isNull, reason: 'width $width');
          await tester.drag(scrollable, const Offset(0, 1800));
          await tester.pumpAndSettle();
        }
      });
    }
  }
}
