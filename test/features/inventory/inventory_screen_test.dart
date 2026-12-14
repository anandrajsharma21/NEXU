import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexu/core/security/app_permission.dart';
import 'package:nexu/features/inventory/presentation/inventory_provider.dart';
import 'package:nexu/features/inventory/presentation/inventory_screen.dart';
import 'package:nexu/features/workspace/presentation/providers/workspace_provider.dart';

void main() {
  testWidgets('stock valuation includes default and named warehouse balances', (
    tester,
  ) async {
    const scope = (organizationId: 'workspace', userId: 'owner');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          inventoryScopeProvider.overrideWithValue(scope),
          hasPermissionProvider.overrideWith(
            (ref, permission) =>
                permission == AppPermission.viewInventoryValuation,
          ),
          inventoryItemsProvider.overrideWith((_, _) => Stream.value([])),
          inventoryBrowserProvider.overrideWith((ref, key) {
            expect(key.collection, 'products');
            return Stream.value([
              for (final named in [false, true])
                {
                  'id': named.toString(),
                  'name': 'Stock',
                  'sku': 'SKU',
                  'stockQuantity': 2,
                  'lowStockThreshold': 0,
                  'purchasePriceMinor': 100,
                  'isArchived': false,
                  if (named) 'warehouseBalances': {'west': 3},
                },
            ]);
          }),
        ],
        child: const MaterialApp(home: InventoryScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Loaded stock cost estimate'), findsOneWidget);
    expect(find.text('₹7.00'), findsOneWidget);
  });
  testWidgets('loads the next catalogue page on a narrow, scaled display', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const scope = (organizationId: 'workspace', userId: 'manager');
    final limits = <int>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          inventoryScopeProvider.overrideWithValue(scope),
          inventoryItemsProvider.overrideWith((_, _) => Stream.value([])),
          for (final permission in [
            AppPermission.viewInventoryValuation,
            AppPermission.createProduct,
            AppPermission.editProduct,
            AppPermission.deleteProduct,
            AppPermission.adjustStock,
          ])
            hasPermissionProvider(permission).overrideWithValue(false),
          inventoryBrowserProvider.overrideWith((ref, key) {
            expect(key.scope, scope);
            expect(key.collection, 'productCatalogue');
            limits.add(key.limit);
            return Stream.value([
              for (var index = 0; index < key.limit && index < 51; index++)
                {
                  'name': 'Stock item $index',
                  'sku': 'SKU-$index',
                  'stockQuantity': 10,
                  'lowStockThreshold': 1,
                  'isArchived': false,
                },
            ]);
          }),
        ],
        child: MaterialApp(
          theme: ThemeData.dark(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.5)),
            child: child!,
          ),
          home: const InventoryScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final scroll = tester.state<ScrollableState>(
      find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.scrollUntilVisible(
      find.text('50 records loaded').hitTestable(),
      150,
      scrollable: find.byWidget(scroll.widget),
    );
    expect(find.text('50 records loaded'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Load more').hitTestable(),
      600,
      scrollable: find.byWidget(scroll.widget),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Load more').hitTestable());
    await tester.pumpAndSettle();
    expect(limits, [51, 101]);
    expect(find.text('Load more'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
