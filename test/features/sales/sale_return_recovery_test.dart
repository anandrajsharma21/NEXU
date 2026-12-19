import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexu/core/security/app_permission.dart';
import 'package:nexu/core/services/local_attempt_ids.dart';
import 'package:nexu/features/inventory/data/inventory_repository.dart';
import 'package:nexu/features/inventory/presentation/inventory_provider.dart';
import 'package:nexu/features/sales/presentation/sales_screen.dart';
import 'package:nexu/features/workspace/domain/models/business_type.dart';
import 'package:nexu/features/workspace/domain/models/organization.dart';
import 'package:nexu/features/workspace/domain/models/organization_member.dart';
import 'package:nexu/features/workspace/domain/models/workspace_access.dart';
import 'package:nexu/features/workspace/presentation/providers/workspace_provider.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class _ReturnRepository extends InventoryRepository {
  String? checked;

  @override
  Future<bool> resolveSaleReturn(InventoryScope scope, String id) async {
    checked = id;
    return true;
  }
}

void main() {
  testWidgets('reopened Sales can resolve a return with an empty sales view', (
    tester,
  ) async {
    final previous = SharedPreferencesAsyncPlatform.instance;
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    addTearDown(() => SharedPreferencesAsyncPlatform.instance = previous);
    const scope = (organizationId: 'demo', userId: 'owner');
    final attempts = LocalAttemptIds(
      'sales-return',
      scope.organizationId,
      scope.userId,
    );
    await attempts.remember('pending-return');
    final repository = _ReturnRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentWorkspaceProvider.overrideWithValue(
            WorkspaceAccess(
              organization: Organization(
                id: 'demo',
                ownerId: 'owner',
                name: 'Demo',
                businessType: BusinessType.retail,
              ),
              member: OrganizationMember.owner(
                userId: 'owner',
                organizationId: 'demo',
              ),
            ),
          ),
          inventoryScopeProvider.overrideWithValue(scope),
          inventoryRepositoryProvider.overrideWithValue(repository),
          currentPermissionsProvider.overrideWithValue({
            AppPermission.viewSales,
            AppPermission.processRefund,
          }),
          inventoryItemsProvider.overrideWith((_, _) => Stream.value([])),
        ],
        child: const MaterialApp(home: SalesScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No sales yet'), findsOneWidget);
    await tester.tap(find.text('Check pending return'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Check return'));
    await tester.pumpAndSettle();
    expect(repository.checked, 'pending-return');
    expect(await attempts.read(), isEmpty);
    expect(find.text('Check pending return'), findsNothing);
  });
}
