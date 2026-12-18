import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexu/core/security/app_permission.dart';
import 'package:nexu/core/services/local_attempt_ids.dart';
import 'package:nexu/features/inventory/data/inventory_repository.dart';
import 'package:nexu/features/inventory/presentation/inventory_provider.dart';
import 'package:nexu/features/purchases/presentation/purchase_screen.dart';
import 'package:nexu/features/workspace/presentation/providers/workspace_provider.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class _PurchaseRepository extends InventoryRepository {
  String? resolved;
  bool? refund;
  @override
  Future<bool> resolvePurchaseReceipt(InventoryScope scope, String id) async {
    resolved = id;
    return false;
  }

  @override
  Future<bool> resolvePurchaseOrder(InventoryScope scope, String id) async {
    resolved = id;
    return true;
  }

  @override
  Future<bool> resolvePurchaseSettlement(
    InventoryScope scope,
    String id, {
    required bool refund,
  }) async {
    resolved = id;
    this.refund = refund;
    return false;
  }
}

void main() {
  testWidgets(
    'pending supplier payment blocks another payment after reopening',
    (tester) async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      const scope = (organizationId: 'demo', userId: 'owner');
      final store = LocalAttemptIds(
        'purchase-payment',
        scope.organizationId,
        scope.userId,
      );
      await store.remember('interrupted-payment');
      final repository = _PurchaseRepository();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            inventoryRepositoryProvider.overrideWithValue(repository),
            inventoryScopeProvider.overrideWithValue(scope),
            currentPermissionsProvider.overrideWithValue({
              AppPermission.viewPurchases,
              AppPermission.viewInventoryValuation,
            }),
            inventoryItemsProvider.overrideWith(
              (_, key) => Stream.value([
                if (key.collection == 'purchases')
                  {
                    'id': 'bill',
                    'reference': 'Demo bill',
                    'status': 'received',
                    'outstandingMinor': 100,
                  },
              ]),
            ),
          ],
          child: const MaterialApp(home: PurchaseScreen()),
        ),
      );
      await tester.pumpAndSettle();
      final pay = find.widgetWithText(TextButton, 'Pay supplier');
      expect(tester.widget<TextButton>(pay).onPressed, isNull);
      await tester.tap(find.text('Check pending payment'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Check payment'));
      await tester.pumpAndSettle();
      expect(repository.resolved, 'interrupted-payment');
      expect(repository.refund, isFalse);
      expect(await store.read(), isEmpty);
      expect(tester.widget<TextButton>(pay).onPressed, isNotNull);
    },
  );

  testWidgets('an unresolved purchase order can be confirmed after reopening', (
    tester,
  ) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    const scope = (organizationId: 'demo', userId: 'owner');
    final store = LocalAttemptIds(
      'purchase-order',
      scope.organizationId,
      scope.userId,
    );
    await store.remember('order-pending');
    final repository = _PurchaseRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          inventoryRepositoryProvider.overrideWithValue(repository),
          inventoryScopeProvider.overrideWithValue(scope),
          currentPermissionsProvider.overrideWithValue({
            AppPermission.viewPurchases,
            AppPermission.createPurchase,
            AppPermission.viewInventoryValuation,
          }),
          inventoryItemsProvider.overrideWith((_, _) => Stream.value([])),
        ],
        child: const MaterialApp(home: PurchaseScreen()),
      ),
    );
    await tester.pumpAndSettle();
    final toggle = find.widgetWithText(
      SwitchListTile,
      'Create a purchase order',
    );
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    final submit = find.widgetWithText(FilledButton, 'Place order');
    await tester.dragUntilVisible(
      submit,
      find.byType(CustomScrollView),
      const Offset(0, -300),
    );
    expect(tester.widget<FilledButton>(submit).onPressed, isNull);
    final recover = find.text('Check pending order');
    await tester.dragUntilVisible(
      recover,
      find.byType(CustomScrollView),
      const Offset(0, 300),
    );
    await tester.tap(recover);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Check order'));
    await tester.pumpAndSettle();
    expect(repository.resolved, 'order-pending');
    expect(await store.read(), isEmpty);
    await tester.dragUntilVisible(
      submit,
      find.byType(CustomScrollView),
      const Offset(0, -300),
    );
    expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);
  });

  testWidgets(
    'purchase payment, refund and return confirmations fit with large text',
    (tester) async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      const scope = (organizationId: 'demo', userId: 'owner');
      const accountName =
          'A regional business bank account with a very long name';
      const productName =
          'A product with a very long name in the supplier receipt';
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            inventoryScopeProvider.overrideWithValue(scope),
            currentPermissionsProvider.overrideWithValue({
              AppPermission.viewPurchases,
              AppPermission.viewInventoryValuation,
            }),
            inventoryItemsProvider.overrideWith(
              (_, key) => Stream.value([
                if (key.collection == 'purchases')
                  {
                    'id': 'purchase',
                    'reference': 'Demo supplier bill',
                    'status': 'received',
                    'outstandingMinor': 100,
                    'refundDueMinor': 100,
                    'lines': [
                      {'productId': 'product', 'name': productName},
                    ],
                  },
                if (key.collection == 'financialAccounts')
                  {
                    'id': 'bank',
                    'name': accountName,
                    'type': 'bank',
                    'currency': 'INR',
                    'isArchived': false,
                  },
              ]),
            ),
          ],
          child: MaterialApp(
            theme: ThemeData.dark(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: const PurchaseScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final (action, label, selected) in [
        ('Pay supplier', 'Payment account', accountName),
        ('Receive supplier refund', 'Payment account', accountName),
        ('Return product', 'Product to return', productName),
      ]) {
        final button = find.widgetWithText(TextButton, action);
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pumpAndSettle();
        final picker = find.widgetWithText(
          DropdownButtonFormField<String>,
          label,
        );
        await tester.ensureVisible(picker);
        await tester.pumpAndSettle();
        await tester.tap(picker);
        await tester.pumpAndSettle();
        final option = find.text(selected).hitTestable().last;
        expect(tester.getSize(option).height, greaterThan(40));
        await tester.tap(option);
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Confirm'));
        await tester.pumpAndSettle();
        expect(
          find.text(
            action == 'Return product'
                ? 'Enter a positive whole quantity.'
                : 'Enter a positive amount.',
          ),
          findsOneWidget,
        );
        for (final width in [320, 360, 390, 600, 768, 1024, 1280, 1440, 1920]) {
          tester.view.physicalSize = Size(width.toDouble(), 640);
          await tester.pumpAndSettle();
          expect(
            find.widgetWithText(FilledButton, 'Confirm').hitTestable(),
            findsOneWidget,
          );
          expect(
            tester.takeException(),
            isNull,
            reason: '$action at width $width',
          );
        }
        await tester.tap(find.widgetWithText(TextButton, 'Back'));
        await tester.pumpAndSettle();
        tester.view.physicalSize = const Size(320, 640);
        await tester.pumpAndSettle();
      }
    },
  );

  testWidgets(
    'a restored receipt blocks another receipt until its status is checked',
    (tester) async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      const scope = (organizationId: 'demo', userId: 'owner');
      final store = LocalAttemptIds(
        'purchase-receipt',
        scope.organizationId,
        scope.userId,
      );
      await store.remember('pending-1');
      final repository = _PurchaseRepository();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            inventoryRepositoryProvider.overrideWithValue(repository),
            inventoryScopeProvider.overrideWithValue(scope),
            currentPermissionsProvider.overrideWithValue({
              AppPermission.viewPurchases,
              AppPermission.createPurchase,
            }),
            for (final collection in [
              'suppliers',
              'purchaseCatalogue',
              'productCatalogue',
            ])
              inventoryItemsProvider((scope: scope, collection: collection))
                  .overrideWith((_) => Stream.value([])),
          ],
          child: const MaterialApp(home: PurchaseScreen()),
        ),
      );
      await tester.pumpAndSettle();
      final submit = find.widgetWithText(FilledButton, 'Receive purchase');
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      await tester.tap(find.text('Check pending receipt'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Check receipt'));
      await tester.pumpAndSettle();
      expect(repository.resolved, 'pending-1');
      expect(await store.read(), isEmpty);
      expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);
    },
  );
  testWidgets('purchase entry keeps rupee costs when resizing at large text', (
    tester,
  ) async {
    const scope = (organizationId: 'demo', userId: 'owner');
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 720);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          inventoryScopeProvider.overrideWithValue(scope),
          currentPermissionsProvider.overrideWithValue({
            AppPermission.viewPurchases,
            AppPermission.createPurchase,
          }),
          inventoryItemsProvider((scope: scope, collection: 'suppliers'))
              .overrideWith((_) => Stream.value([])),
          inventoryItemsProvider((
            scope: scope,
            collection: 'purchaseCatalogue',
          )).overrideWith((_) => Stream.value([])),
          inventoryItemsProvider((scope: scope, collection: 'productCatalogue'))
              .overrideWith(
                (_) => Stream.value([
                  {'id': 'product', 'name': 'Sample item', 'isArchived': false},
                ]),
              ),
        ],
        child: MaterialApp(
          theme: ThemeData.dark(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: const PurchaseScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(DropdownButtonFormField<String>, 'Product'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sample item').last);
    await tester.pumpAndSettle();
    final cost = find.widgetWithText(TextField, 'Unit cost before GST (₹)');
    await tester.ensureVisible(cost);
    await tester.enterText(cost, '12.05');
    final rate = find.widgetWithText(TextField, 'GST rate (%)');
    await tester.ensureVisible(rate);
    await tester.enterText(rate, '18.25');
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
      tester.view.physicalSize = Size(width, 720);
      await tester.pumpAndSettle();
      expect(find.text('12.05'), findsOneWidget);
      expect(find.text('18.25'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'width $width');
    }
    final add = find.text('Add product');
    await tester.ensureVisible(add);
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(find.textContaining('₹12.05'), findsOneWidget);
    expect(find.textContaining('18.25% GST'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
