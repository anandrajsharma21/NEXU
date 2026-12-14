import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/security/app_permission.dart';
import '../../workspace/presentation/providers/workspace_provider.dart';
import '../data/inventory_repository.dart';

final inventoryRepositoryProvider = Provider((ref) => InventoryRepository());

final inventoryScopeProvider = Provider.autoDispose<InventoryScope?>((ref) {
  final workspace = ref.watch(currentWorkspaceProvider);
  if (workspace == null ||
      !ref.watch(hasPermissionProvider(AppPermission.viewInventory))) {
    return null;
  }
  return (
    organizationId: workspace.organizationId,
    userId: workspace.member.userId,
  );
});

final inventoryItemsProvider = StreamProvider.autoDispose
    .family<
      List<Map<String, dynamic>>,
      ({InventoryScope scope, String collection})
    >((ref, key) {
      if (ref.watch(inventoryScopeProvider) != key.scope) {
        return Stream.value([]);
      }
      return ref
          .watch(inventoryRepositoryProvider)
          .watch(key.scope, key.collection);
    });

final inventoryBrowserProvider = StreamProvider.autoDispose
    .family<
      List<Map<String, dynamic>>,
      ({InventoryScope scope, String collection, int limit})
    >((ref, key) {
      if (ref.watch(inventoryScopeProvider) != key.scope) {
        return Stream.value([]);
      }
      return ref
          .watch(inventoryRepositoryProvider)
          .watch(key.scope, key.collection, limit: key.limit);
    });
