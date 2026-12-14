import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/security/app_permission.dart';
import '../../workspace/presentation/providers/workspace_provider.dart';
import '../../inventory/data/inventory_repository.dart';
import '../../inventory/presentation/inventory_provider.dart';

class FinancePostButton extends ConsumerStatefulWidget {
  const FinancePostButton({super.key, required this.scope,
    required this.sourceId, required this.kind});
  final InventoryScope scope;
  final String sourceId;
  final String kind;

  @override
  ConsumerState<FinancePostButton> createState() => _FinancePostButtonState();
}

class _FinancePostButtonState extends ConsumerState<FinancePostButton> {
  bool busy = false;

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(hasPermissionProvider(AppPermission.processRefund))) {
      return const SizedBox.shrink();
    }
    final accounts = ref.watch(inventoryItemsProvider(
      (scope: widget.scope, collection: 'financialAccounts')));
    return accounts.when(
      loading: () => const LinearProgressIndicator(),
      error: (_, _) => const Text('Finance accounts unavailable'),
      data: (items) => TextButton(
        onPressed: busy ? null : () async {
          String? selected;
          final account = await showDialog<String>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Select payment account'),
              content: DropdownButtonFormField<String>(
                items: [
                  for (final item in items)
                    if (item['isArchived'] == false &&
                        item['currency'] == 'INR' &&
                        ['cash', 'bank', 'upi', 'wallet'].contains(item['type']))
                      DropdownMenuItem(value: item['id'] as String,
                        child: Text(item['name'].toString())),
                ],
                onChanged: (value) => selected = value,
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx),
                  child: const Text('Back')),
                FilledButton(onPressed: () => Navigator.pop(ctx, selected),
                  child: const Text('Post')),
              ],
            ),
          );
          if (!mounted || account == null ||
              ref.read(inventoryScopeProvider) != widget.scope ||
              !ref.read(hasPermissionProvider(AppPermission.processRefund))) {
            return;
          }
          setState(() => busy = true);
          try {
            await ref.read(inventoryRepositoryProvider).mutate(
              widget.scope, 'salesPostFinance', {
                'sourceId': widget.sourceId,
                'kind': widget.kind,
                'accountId': account,
              });
          } catch (_) {
            if (mounted) {
              ScaffoldMessenger.of(this.context).showSnackBar(
                const SnackBar(content: Text('Posting not confirmed. Check account and retry.')));
            }
          } finally {
            if (mounted) {
              setState(() => busy = false);
            }
          }
        },
        child: const Text('Post to Finance'),
      ),
    );
  }
}
