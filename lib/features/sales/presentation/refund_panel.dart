import 'finance_post_button.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/security/app_permission.dart';
import '../../finance/domain/utils/money_utils.dart';
import '../../inventory/data/inventory_repository.dart';
import '../../inventory/presentation/inventory_provider.dart';
import '../../workspace/presentation/providers/workspace_provider.dart';

class RefundPanel extends ConsumerStatefulWidget {
  const RefundPanel({super.key, required this.scope});
  final InventoryScope scope;

  @override
  ConsumerState<RefundPanel> createState() => _RefundPanelState();
}

class _RefundPanelState extends ConsumerState<RefundPanel> {
  bool busy = false;

  Future<void> confirm(String id) async {
    String reference = '';
    final approved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('Record external refund'),
        content: TextField(
          decoration: const InputDecoration(
            labelText: 'Completed payment reference',
            helperText: 'Only confirm money already returned.',
            helperMaxLines: 3,
          ),
          onChanged: (value) => reference = value.trim(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Back'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (!mounted ||
        approved != true ||
        reference.isEmpty ||
        busy ||
        ref.read(inventoryScopeProvider) != widget.scope ||
        !ref.read(hasPermissionProvider(AppPermission.processRefund))) {
      return;
    }
    setState(() => busy = true);
    try {
      await ref.read(inventoryRepositoryProvider).mutate(
        widget.scope,
        'salesConfirmRefund',
        {'returnId': id, 'paymentReference': reference},
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('External refund recorded.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Refund confirmation unavailable.')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(hasPermissionProvider(AppPermission.processRefund))) {
      return const SizedBox.shrink();
    }
    final key = (scope: widget.scope, collection: 'saleReturns');
    return ref
        .watch(inventoryItemsProvider(key))
        .when(
          loading: () => const LinearProgressIndicator(),
          error: (_, _) => TextButton(
            onPressed: () => ref.invalidate(inventoryItemsProvider(key)),
            child: const Text('Retry loading refunds'),
          ),
          data: (items) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Returns and refunds',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (items.isEmpty) const Text('No returns recorded.'),
              for (final item in items)
                ListTile(
                  title: Text('Return ${item['quantity']} units'),
                  subtitle: Text(
                    [
                      switch (item['refundStatus']) {
                        'notRequired' => 'No cash refund due',
                        'externallyConfirmed' => 'Refund confirmed',
                        _ => 'Refund pending',
                      },
                      if (item['receivableAppliedMinor'] case final num amount
                          when amount > 0)
                        'Applied to balance ${MoneyUtils.format(amount.toInt())}',
                      if (item['refundMinor'] case final num amount
                          when amount > 0)
                        'Cash refund ${MoneyUtils.format(amount.toInt())}',
                      if (item['creditNoteNumber'] != null)
                        "Credit note ${item['creditNoteNumber']}",
                    ].join('\n'),
                  ),
                  trailing: item['refundStatus'] == 'pending'
                      ? TextButton(
                          onPressed: busy
                              ? null
                              : () => confirm(item['id'] as String),
                          child: const Text('Confirm refund'),
                        )
                      : item['financeStatus'] == 'unposted'
                      ? FinancePostButton(
                          scope: widget.scope,
                          sourceId: item['id'] as String,
                          kind: 'refund',
                        )
                      : null,
                ),
            ],
          ),
        );
  }
}
