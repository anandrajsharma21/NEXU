import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexu/core/security/app_permission.dart';
import 'package:nexu/core/services/local_attempt_ids.dart';
import 'package:nexu/features/inventory/data/inventory_repository.dart';
import 'package:nexu/features/inventory/presentation/inventory_provider.dart';
import 'package:nexu/features/sales/presentation/credit_collection_button.dart';
import 'package:nexu/features/workspace/presentation/providers/workspace_provider.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class _CollectionRepository extends InventoryRepository {
  String? checked;

  @override
  Future<bool> resolveCreditCollection(InventoryScope scope, String id) async {
    checked = id;
    return true;
  }
}

void main() {
  testWidgets(
    'pending customer payments can be resolved after reopening Sales',
    (tester) async {
      final previous = SharedPreferencesAsyncPlatform.instance;
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      addTearDown(() => SharedPreferencesAsyncPlatform.instance = previous);
      const scope = (organizationId: 'demo', userId: 'owner');
      final store = LocalAttemptIds(
        'sales-collection',
        scope.organizationId,
        scope.userId,
      );
      await store.remember('pending-collection');
      final repository = _CollectionRepository();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            inventoryScopeProvider.overrideWithValue(scope),
            inventoryRepositoryProvider.overrideWithValue(repository),
            currentPermissionsProvider.overrideWithValue({
              AppPermission.processRefund,
            }),
            inventoryItemsProvider.overrideWith(
              (_, _) => Stream.value([
                {
                  'id': 'cash',
                  'name': 'Till',
                  'type': 'cash',
                  'currency': 'INR',
                  'isArchived': false,
                },
              ]),
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  CreditCollectionRecovery(scope: scope),
                  CreditCollectionButton(
                    scope: scope,
                    saleId: 'sale',
                    outstanding: 500,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final collect = find.widgetWithText(
        TextButton,
        'Collect customer payment',
      );
      expect(tester.widget<TextButton>(collect).onPressed, isNull);
      await tester.tap(find.text('Check pending customer payment'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Check payment'));
      await tester.pumpAndSettle();
      expect(repository.checked, 'pending-collection');
      expect(await store.read(), isEmpty);
      expect(tester.widget<TextButton>(collect).onPressed, isNotNull);
    },
  );
}
