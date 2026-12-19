import 'credit_collection_button.dart';
import 'finance_post_button.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/security/app_permission.dart';
import '../../../core/services/local_attempt_ids.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../finance/domain/utils/money_utils.dart';
import '../../workspace/presentation/providers/workspace_provider.dart';
import '../../inventory/data/inventory_repository.dart';
import '../../inventory/presentation/inventory_provider.dart';

import 'sale_create_form.dart';
import 'refund_panel.dart';

const _saleFinanceLabels = {
  'posted': 'Posted',
  'partiallyPosted': 'Partially posted',
  'unposted': 'Unposted',
  'notRequired': 'No posting required',
};

LocalAttemptIds _returnStore(InventoryScope scope) =>
    LocalAttemptIds('sales-return', scope.organizationId, scope.userId);

final _returnAttemptsProvider = FutureProvider.autoDispose
    .family<List<String>, InventoryScope>(
      (_, scope) => _returnStore(scope).read(),
    );

class SalesScreen extends ConsumerWidget {
  const SalesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final workspace = ref.watch(currentWorkspaceProvider);
    final canView = ref.watch(hasPermissionProvider(AppPermission.viewSales));
    final canCreate = ref.watch(
      hasPermissionProvider(AppPermission.createSale),
    );
    final scope = workspace == null
        ? null
        : (
            organizationId: workspace.organizationId,
            userId: workspace.member.userId,
          );
    return Scaffold(
      appBar: AppBar(title: const Text('Sales')),
      body: scope == null
          ? const Center(child: Text('Workspace required.'))
          : !canView && !canCreate
          ? const Center(child: Text('Sales access required.'))
          : AppPage(
              key: ValueKey(scope),
              slivers: [
                if (canView)
                  SliverToBoxAdapter(
                    child: CreditCollectionRecovery(scope: scope),
                  ),
                if (canCreate)
                  SliverToBoxAdapter(child: SaleCreateForm(scope: scope)),
                if (canView) _SalesHistory(scope: scope),
              ],
            ),
    );
  }
}

class _SalesHistory extends ConsumerStatefulWidget {
  const _SalesHistory({required this.scope});
  final InventoryScope scope;

  @override
  ConsumerState<_SalesHistory> createState() => _SalesHistoryState();
}

class _SalesHistoryState extends ConsumerState<_SalesHistory> {
  String search = '';
  String filter = 'All';
  String? paymentMethod;
  String? financeStatus;
  bool busy = false;

  bool matchesSale(Map<String, dynamic> sale) {
    if ((filter != 'All' && sale['status'] != filter) ||
        (paymentMethod != null && sale['paymentMethod'] != paymentMethod) ||
        (financeStatus != null && sale['financeStatus'] != financeStatus)) {
      return false;
    }
    final lines = sale['lines'];
    final searchable = [
      sale['id'],
      sale['invoiceNumber'],
      sale['productName'],
      sale['customerId'],
      sale['paymentMethod'],
      if (lines is List)
        for (final line in lines.whereType<Map>()) line['productName'],
    ].whereType<String>().join(' ').toLowerCase();
    return search.split(RegExp(r'\s+')).every(searchable.contains);
  }

  Future<void> createInvoice(String saleId) async {
    if (busy ||
        ref.read(inventoryScopeProvider) != widget.scope ||
        !ref.read(hasPermissionProvider(AppPermission.cancelInvoice))) {
      return;
    }
    setState(() => busy = true);
    try {
      await ref.read(inventoryRepositoryProvider).mutate(
        widget.scope,
        'invoiceCreate',
        {'saleId': saleId},
      );
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Invoice draft created.')));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not confirm invoice draft.')),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> cancel(Map<String, dynamic> sale) async {
    final controller = TextEditingController();
    String? reason;
    try {
      reason = await showDialog<String>(
        context: context,
        builder: (dialog) => AlertDialog(
          scrollable: true,
          title: const Text('Cancel credit sale?'),
          content: TextField(
            controller: controller,
            decoration: const InputDecoration(labelText: 'Reason'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Back'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, controller.text.trim()),
              child: const Text('Confirm cancellation'),
            ),
          ],
        ),
      );
    } finally {
      controller.dispose();
    }
    if (!mounted ||
        reason == null ||
        reason.isEmpty ||
        busy ||
        ref.read(inventoryScopeProvider) != widget.scope ||
        !ref.read(hasPermissionProvider(AppPermission.cancelSale))) {
      return;
    }
    setState(() => busy = true);
    try {
      await ref.read(inventoryRepositoryProvider).mutate(
        widget.scope,
        'salesCancel',
        {'saleId': sale['id'], 'reason': reason},
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Sale cancelled. Stock restored.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Cancellation not confirmed.')),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Map<String, Object?>? pendingReturn;

  bool get _canReturn =>
      ref.read(inventoryScopeProvider) == widget.scope &&
      ref.read(hasPermissionProvider(AppPermission.processRefund));

  Future<void> _resolveReturn(String id) async {
    if (busy || !_canReturn) return;
    final confirmed = await AppDialog.confirm(
      context,
      title: 'Check product return?',
      message:
          'The app will verify whether this return was recorded. '
          'An unrecorded attempt will be closed.',
      confirmLabel: 'Check return',
    );
    if (!mounted || !confirmed || busy || !_canReturn) return;
    final provider = _returnAttemptsProvider(widget.scope);
    setState(() => busy = true);
    try {
      final recorded = await ref
          .read(inventoryRepositoryProvider)
          .resolveSaleReturn(widget.scope, id);
      await _returnStore(widget.scope).forget(id);
      if (!mounted) return;
      if (pendingReturn?['requestId'] == id) pendingReturn = null;
      AppSnackbar.info(
        context,
        recorded
            ? 'Return was recorded. See Returns and refunds.'
            : 'Unrecorded return attempt closed.',
      );
    } catch (_) {
      if (mounted) AppSnackbar.error(context, 'Could not check the return.');
    } finally {
      if (mounted) {
        ref.invalidate(provider);
        setState(() => busy = false);
      }
    }
  }

  Future<void> returnProduct(Map<String, dynamic> sale) async {
    final provider = _returnAttemptsProvider(widget.scope);
    if (busy ||
        pendingReturn != null ||
        ref.read(provider).asData?.value.isEmpty != true) {
      return;
    }
    final raw = sale['lines'];
    final lines = raw is List ? raw.whereType<Map>().toList() : [sale];
    String? productId;
    String quantity = '1';
    String reason = '';
    final approved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Return sellable product'),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Product'),
              items: [
                for (final line in lines)
                  if (line['productId'] is String)
                    DropdownMenuItem(
                      value: line['productId'] as String,
                      child: Text(line['productName'].toString()),
                    ),
              ],
              onChanged: (value) => productId = value,
            ),
            TextFormField(
              initialValue: '1',
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Quantity'),
              onChanged: (value) => quantity = value,
            ),
            TextField(
              decoration: const InputDecoration(labelText: 'Reason'),
              onChanged: (value) => reason = value.trim(),
            ),
            const Text(
              'Only return goods physically received in sellable condition.',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Back'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Record return'),
          ),
        ],
      ),
    );
    final units = int.tryParse(quantity);
    if (!mounted ||
        approved != true ||
        productId == null ||
        units == null ||
        units <= 0 ||
        reason.isEmpty ||
        !_canReturn ||
        ref.read(provider).asData?.value.isEmpty != true) {
      return;
    }
    pendingReturn = {
      'saleId': sale['id'],
      'productId': productId,
      'quantity': units,
      'reason': reason,
      'requestId': ref.read(inventoryRepositoryProvider).newId(widget.scope),
    };
    await submitReturn();
  }

  Future<void> submitReturn() async {
    if (busy || pendingReturn == null || !_canReturn) {
      return;
    }
    final requestId = pendingReturn!['requestId'] as String;
    final store = _returnStore(widget.scope);
    final provider = _returnAttemptsProvider(widget.scope);
    setState(() => busy = true);
    try {
      await store.remember(requestId);
      if (!mounted || !_canReturn) return;
      ref.invalidate(provider);
      await ref
          .read(inventoryRepositoryProvider)
          .mutate(widget.scope, 'salesReturn', pendingReturn!);
      await store.forget(requestId);
      if (mounted) {
        setState(() => pendingReturn = null);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Return recorded. See Returns and refunds.'),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Return not confirmed. Retry same request.'),
          ),
        );
      }
    } finally {
      if (mounted) {
        ref.invalidate(provider);
        setState(() => busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final key = (scope: widget.scope, collection: 'sales');
    final canReturn = ref.watch(
      hasPermissionProvider(AppPermission.processRefund),
    );
    final attempts = _returnAttemptsProvider(widget.scope);
    final returnState = canReturn ? ref.watch(attempts) : null;
    final canCancel = ref.watch(
      hasPermissionProvider(AppPermission.cancelSale),
    );
    // Draft creation is restricted to owner/admin by the callable.
    final canCreateInvoice = ref.watch(
      hasPermissionProvider(AppPermission.cancelInvoice),
    );
    final state = ref.watch(inventoryItemsProvider(key));
    return SliverMainAxisGroup(
      slivers: [
        if (returnState != null)
          SliverToBoxAdapter(
            child: returnState.when(
              loading: () => const SizedBox.shrink(),
              error: (_, _) => TextButton(
                onPressed: () => ref.invalidate(attempts),
                child: const Text('Retry loading pending returns'),
              ),
              data: (ids) => ids.isEmpty
                  ? const SizedBox.shrink()
                  : AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Unconfirmed returns'),
                          for (final (index, id) in ids.indexed)
                            TextButton(
                              onPressed: busy ? null : () => _resolveReturn(id),
                              child: Text(
                                ids.length == 1
                                    ? 'Check pending return'
                                    : 'Check pending return ${index + 1}',
                              ),
                            ),
                        ],
                      ),
                    ),
            ),
          ),
        state.when(
          loading: () =>
              const SliverToBoxAdapter(child: LinearProgressIndicator()),
          error: (_, _) => SliverToBoxAdapter(
            child: AppErrorState(
              title: 'Sales unavailable',
              onRetry: () => ref.invalidate(inventoryItemsProvider(key)),
            ),
          ),
          data: (items) => items.isEmpty
              ? const SliverToBoxAdapter(
                  child: AppCard(
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.shopping_bag_outlined),
                      title: Text('No sales yet'),
                      subtitle: Text('Recorded sales will appear here.'),
                    ),
                  ),
                )
              : _buildHistory(
                  items.where(matchesSale).toList(),
                  canCancel,
                  canCreateInvoice,
                  returnState?.asData?.value.isEmpty == true,
                ),
        ),
      ],
    );
  }

  Widget _buildHistory(
    List<Map<String, dynamic>> sales,
    bool canCancel,
    bool canCreateInvoice,
    bool canStartReturn,
  ) => SliverList.list(
    children: [
      const AppSectionHeader(
        title: 'Sales history',
        subtitle: 'Search and filter recent transactions',
      ),
      TextFormField(
        initialValue: search,
        decoration: const InputDecoration(labelText: 'Search sales'),
        onChanged: (v) => setState(() => search = v.trim().toLowerCase()),
      ),
      Wrap(
        spacing: 8,
        children: [
          for (final value in ['All', 'completed', 'cancelled'])
            ChoiceChip(
              label: Text(value),
              selected: filter == value,
              onSelected: (_) => setState(() => filter = value),
            ),
        ],
      ),
      const SizedBox(height: AppSpacing.md),
      AppFormLayout(
        children: [
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: paymentMethod ?? '',
            decoration: const InputDecoration(labelText: 'Payment method'),
            items: [
              const DropdownMenuItem(
                value: '',
                child: Text('All payment methods'),
              ),
              for (final method in ['cash', 'upi', 'bank', 'credit'])
                DropdownMenuItem(
                  value: method,
                  child: Text(method.toUpperCase()),
                ),
            ],
            onChanged: (value) =>
                setState(() => paymentMethod = value == '' ? null : value),
          ),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: financeStatus ?? '',
            decoration: const InputDecoration(labelText: 'Finance status'),
            items: [
              const DropdownMenuItem(
                value: '',
                child: Text('All finance statuses'),
              ),
              for (final status in _saleFinanceLabels.entries)
                DropdownMenuItem(value: status.key, child: Text(status.value)),
            ],
            onChanged: (value) =>
                setState(() => financeStatus = value == '' ? null : value),
          ),
        ],
      ),
      RefundPanel(scope: widget.scope),
      if (pendingReturn != null)
        TextButton(
          onPressed: busy ? null : submitReturn,
          child: const Text('Retry same return'),
        ),
      if (sales.isEmpty)
        const AppEmptyState(
          icon: Icons.search_off,
          title: 'No matching sales',
          description: 'Change the search or filters to see more sales.',
        ),
      for (final sale in sales)
        AppCard(
          key: ValueKey(sale['id']),
          child: Column(
            children: [
              ListTile(
                title: Text(sale['productName'].toString()),
                subtitle: Text(
                  "${sale['quantity']} units · ${sale['paymentMethod']}"
                  " · ${_saleFinanceLabels[sale['financeStatus']] ?? sale['financeStatus']}"
                  " · ${sale['status']}\n"
                  "${MoneyUtils.format(sale['totalMinor'] as int)}",
                ),
              ),
              if (canCreateInvoice &&
                  sale['status'] == 'completed' &&
                  sale['hasReturns'] != true &&
                  sale['invoiceId'] == null)
                TextButton(
                  onPressed: busy
                      ? null
                      : () => createInvoice(sale['id'] as String),
                  child: const Text('Create invoice draft'),
                ),
              if (sale['invoiceId'] != null) const Text('Invoice linked'),
              if (ref.watch(
                    hasPermissionProvider(AppPermission.processRefund),
                  ) &&
                  sale['status'] == 'completed' &&
                  ([
                        'unposted',
                        'posted',
                        'notRequired',
                      ].contains(sale['financeStatus']) ||
                      (sale['paymentMethod'] == 'credit' &&
                          sale['financeStatus'] == 'partiallyPosted')) &&
                  (sale['invoiceId'] == null || sale['invoiceNumber'] != null))
                TextButton(
                  onPressed: busy || pendingReturn != null || !canStartReturn
                      ? null
                      : () => returnProduct(sale),
                  child: const Text('Return product'),
                ),
              if (sale['status'] == 'completed' &&
                  sale['paymentMethod'] != 'credit' &&
                  sale['financeStatus'] == 'unposted')
                FinancePostButton(
                  scope: widget.scope,
                  sourceId: sale['id'] as String,
                  kind: 'sale',
                ),
              if (sale['status'] == 'completed' &&
                  sale['paymentMethod'] == 'credit') ...[
                Text(
                  'Outstanding ${MoneyUtils.format((sale['receivableOutstandingMinor'] ?? sale['totalMinor']) as int)}',
                ),
                if (((sale['receivableOutstandingMinor'] ?? sale['totalMinor'])
                        as int) >
                    0)
                  CreditCollectionButton(
                    key: ValueKey(sale['id']),
                    scope: widget.scope,
                    saleId: sale['id'] as String,
                    outstanding:
                        (sale['receivableOutstandingMinor'] ??
                                sale['totalMinor'])
                            as int,
                  ),
              ],
              if (canCancel &&
                  sale['status'] == 'completed' &&
                  sale['paymentMethod'] == 'credit' &&
                  sale['hasReturns'] != true &&
                  sale['invoiceId'] == null &&
                  sale['financeStatus'] == 'unposted')
                TextButton(
                  onPressed: busy ? null : () => cancel(sale),
                  child: const Text('Cancel credit sale'),
                ),
            ],
          ),
        ),
    ],
  );
}
