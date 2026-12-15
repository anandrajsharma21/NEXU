import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/security/app_permission.dart';
import '../../../core/services/local_attempt_ids.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../finance/domain/utils/money_utils.dart';
import '../../inventory/data/inventory_repository.dart';
import '../../inventory/presentation/inventory_provider.dart';
import '../../workspace/presentation/providers/workspace_provider.dart';

LocalAttemptIds _collectionStore(InventoryScope scope) =>
    LocalAttemptIds('sales-collection', scope.organizationId, scope.userId);

final creditCollectionAttemptsProvider = FutureProvider.autoDispose
    .family<List<String>, InventoryScope>(
      (_, scope) => _collectionStore(scope).read(),
    );

class CreditCollectionRecovery extends ConsumerStatefulWidget {
  const CreditCollectionRecovery({
    super.key,
    required this.scope,
    this.onRecorded,
  });

  final InventoryScope scope;
  final VoidCallback? onRecorded;

  @override
  ConsumerState<CreditCollectionRecovery> createState() =>
      _CreditCollectionRecoveryState();
}

class _CreditCollectionRecoveryState
    extends ConsumerState<CreditCollectionRecovery> {
  bool _busy = false;

  Future<void> _check(String id) async {
    final confirmed = await AppDialog.confirm(
      context,
      title: 'Check customer payment?',
      message: 'An unrecorded payment attempt will be closed so it cannot post later.',
      confirmLabel: 'Check payment',
    );
    if (!mounted ||
        !confirmed ||
        _busy ||
        ref.read(inventoryScopeProvider) != widget.scope ||
        !ref.read(hasPermissionProvider(AppPermission.processRefund))) {
      return;
    }
    setState(() => _busy = true);
    try {
      final recorded = await ref
          .read(inventoryRepositoryProvider)
          .resolveCreditCollection(widget.scope, id);
      await _collectionStore(widget.scope).forget(id);
      if (mounted) {
        ref.invalidate(creditCollectionAttemptsProvider(widget.scope));
        AppSnackbar.info(
          context,
          recorded
              ? 'Customer payment already recorded. Check the sales history.'
              : 'Unrecorded payment attempt closed.',
        );
        if (recorded) widget.onRecorded?.call();
      }
    } catch (_) {
      if (mounted) {
        AppSnackbar.error(context, 'Could not check payment status.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(hasPermissionProvider(AppPermission.processRefund))) {
      return const SizedBox.shrink();
    }
    final provider = creditCollectionAttemptsProvider(widget.scope);
    return ref
        .watch(provider)
        .when(
          loading: () => const SizedBox.shrink(),
          error: (_, _) => TextButton(
            onPressed: () => ref.invalidate(provider),
            child: const Text(
              'Could not read pending customer payments. Retry',
            ),
          ),
          data: (ids) => ids.isEmpty
              ? const SizedBox.shrink()
              : AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Unconfirmed customer payments'),
                      for (final (index, id) in ids.indexed)
                        TextButton(
                          onPressed: _busy ? null : () => _check(id),
                          child: Text(
                            ids.length == 1
                                ? 'Check pending customer payment'
                                : 'Check pending customer payment ${index + 1}',
                          ),
                        ),
                    ],
                  ),
                ),
        );
  }
}

class CreditCollectionButton extends ConsumerStatefulWidget {
  const CreditCollectionButton({
    super.key,
    required this.scope,
    required this.saleId,
    required this.outstanding,
    this.onRecorded,
  });
  final InventoryScope scope;
  final String saleId;
  final int outstanding;
  final VoidCallback? onRecorded;

  @override
  ConsumerState<CreditCollectionButton> createState() =>
      _CreditCollectionButtonState();
}

class _CreditCollectionButtonState extends ConsumerState<CreditCollectionButton>
    with AutomaticKeepAliveClientMixin<CreditCollectionButton> {
  @override
  bool get wantKeepAlive => true;

  Map<String, Object?>? pending;
  bool busy = false;

  Future<void> collect(List<Map<String, dynamic>> accounts) async {
    if (busy) return;
    final attempts = creditCollectionAttemptsProvider(widget.scope);
    if (pending == null) {
      if (ref.read(attempts).asData?.value.isEmpty != true) return;
      String? account;
      String amount = '';
      String reference = '';
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Record customer payment'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Account'),
                  items: [
                    for (final a in accounts)
                      DropdownMenuItem(
                        value: a['id'] as String,
                        child: Text(
                          a['name'].toString(),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (v) => account = v,
                ),
                TextField(
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Amount (₹)'),
                  onChanged: (v) => amount = v,
                ),
                TextField(
                  decoration: const InputDecoration(
                    labelText: 'Payment reference',
                  ),
                  onChanged: (v) => reference = v.trim(),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Back'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Record payment'),
            ),
          ],
        ),
      );
      final minor = MoneyUtils.tryFromMajorUnits(amount);
      if (!mounted ||
          ok != true ||
          account == null ||
          minor == null ||
          minor <= 0 ||
          minor > widget.outstanding ||
          reference.isEmpty ||
          ref.read(attempts).asData?.value.isEmpty != true ||
          ref.read(inventoryScopeProvider) != widget.scope ||
          !ref.read(hasPermissionProvider(AppPermission.processRefund))) {
        return;
      }
      pending = {
        'saleId': widget.saleId,
        'accountId': account,
        'amountMinor': minor,
        'reference': reference,
        'requestId': ref.read(inventoryRepositoryProvider).newId(widget.scope),
      };
    }
    if (!mounted ||
        ref.read(inventoryScopeProvider) != widget.scope ||
        !ref.read(hasPermissionProvider(AppPermission.processRefund))) {
      return;
    }
    setState(() => busy = true);
    final id = pending!['requestId'] as String;
    final repository = ref.read(inventoryRepositoryProvider);
    final store = _collectionStore(widget.scope);
    try {
      await store.remember(id);
      if (!mounted ||
          ref.read(inventoryScopeProvider) != widget.scope ||
          !ref.read(hasPermissionProvider(AppPermission.processRefund))) {
        return;
      }
      ref.invalidate(attempts);
      await repository.mutate(widget.scope, 'salesCollectReceivable', pending!);
      await store.forget(id);
      if (mounted) {
        setState(() => pending = null);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Customer payment recorded.')),
        );
        widget.onRecorded?.call();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Payment not confirmed. Retry unchanged.'),
          ),
        );
      }
    } finally {
      if (mounted) {
        ref.invalidate(attempts);
        setState(() => busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (!ref.watch(hasPermissionProvider(AppPermission.processRefund))) {
      return const SizedBox.shrink();
    }
    final attemptProvider = creditCollectionAttemptsProvider(widget.scope);
    ref.listen(attemptProvider, (_, next) {
      final ids = next.asData?.value;
      if (!busy &&
          pending != null &&
          ids != null &&
          !ids.contains(pending!['requestId'])) {
        setState(() => pending = null);
      }
    });
    final available = ref.watch(attemptProvider).asData?.value.isEmpty == true;
    final accounts = ref.watch(
      inventoryItemsProvider((
        scope: widget.scope,
        collection: 'financialAccounts',
      )),
    );
    final eligible =
        accounts.asData?.value
            .where(
              (a) =>
                  a['isArchived'] == false &&
                  a['currency'] == 'INR' &&
                  ['cash', 'bank', 'upi', 'wallet'].contains(a['type']),
            )
            .toList() ??
        [];
    return TextButton(
      onPressed: busy || (pending == null && (eligible.isEmpty || !available))
          ? null
          : () => collect(eligible),
      child: Text(
        pending == null ? 'Collect customer payment' : 'Retry payment',
      ),
    );
  }
}
