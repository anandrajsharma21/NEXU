import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexu/features/inventory/data/inventory_repository.dart';
import 'package:nexu/features/inventory/presentation/inventory_provider.dart';
import 'package:nexu/features/notifications/data/notice_preferences.dart';
import 'package:nexu/features/notifications/domain/stock_notice.dart';
import 'package:nexu/features/notifications/presentation/stock_notifications_screen.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

const InventoryScope _scope = (
  organizationId: 'workspace-1',
  userId: 'member-1',
);

Map<String, dynamic> _product(
  int quantity, {
  int version = 1,
  bool archived = false,
}) => {
  'id': 'product-1',
  'name': 'Premium ceramic countertop storage set',
  'stockQuantity': quantity,
  'lowStockThreshold': 3,
  'version': version,
  'isArchived': archived,
};

void main() {
  setUp(() {
    final previous = SharedPreferencesAsyncPlatform.instance;
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    addTearDown(() => SharedPreferencesAsyncPlatform.instance = previous);
  });

  test('low and out-of-stock products raise alerts while archived and invalid records do not', () {
    expect(StockNotice.fromCatalogue(_product(4)), isNull);
    expect(StockNotice.fromCatalogue(_product(0, archived: true)), isNull);
    expect(
      StockNotice.fromCatalogue({..._product(0), 'stockQuantity': '0'}),
      isNull,
    );
    expect(StockNotice.fromCatalogue(_product(3))?.outOfStock, isFalse);
    expect(StockNotice.fromCatalogue(_product(0))?.outOfStock, isTrue);
  });

  test(
    'read revisions persist and are isolated by workspace and member',
    () async {
      final original = StockNotice.fromCatalogue(_product(1))!;
      final updated = StockNotice.fromCatalogue(_product(0, version: 2))!;
      final other = StockNotice.fromCatalogue({
        ..._product(0),
        'id': 'product-2',
      })!;
      await Future.wait([
        NoticePreferences(_scope).markRead([original]),
        NoticePreferences(_scope).markRead([other]),
      ]);
      final read = await NoticePreferences(_scope).load();
      expect(read[original.id], original.revision);
      expect(read[other.id], other.revision);
      expect(read[updated.id], isNot(updated.revision));
      expect(
        await NoticePreferences((
          organizationId: 'workspace-2',
          userId: 'member-1',
        )).load(),
        isEmpty,
      );
      expect(
        await NoticePreferences((
          organizationId: 'workspace-1',
          userId: 'member-2',
        )).load(),
        isEmpty,
      );
    },
  );

  testWidgets(
    'narrow inbox reads only the scoped catalogue and can mark an alert read',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            inventoryScopeProvider.overrideWithValue(_scope),
            inventoryBrowserProvider.overrideWith((ref, key) {
              expect(key.scope, _scope);
              expect(key.collection, 'productCatalogue');
              return Stream.value([_product(0)]);
            }),
          ],
          child: MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: const StockNotificationsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Out of stock'), findsOneWidget);
      final markRead = find.byTooltip('Mark as read');
      await tester.ensureVisible(markRead);
      await tester.pumpAndSettle();
      await tester.tap(markRead.hitTestable());
      await tester.pumpAndSettle();
      expect(find.byTooltip('Read'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('members without inventory access see a permission message', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          inventoryScopeProvider.overrideWithValue(null),
          inventoryBrowserProvider.overrideWith(
            (ref, key) => throw StateError('Unexpected catalogue read'),
          ),
        ],
        child: const MaterialApp(home: StockNotificationsScreen()),
      ),
    );
    expect(find.text('Inventory access required'), findsOneWidget);
  });
}
