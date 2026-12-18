import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../inventory/data/inventory_repository.dart';
import '../../inventory/presentation/inventory_provider.dart';
import '../../workspace/presentation/providers/workspace_provider.dart';
import '../../../core/security/app_permission.dart';
import '../../../core/services/local_attempt_ids.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../finance/domain/utils/money_utils.dart';

enum _Attempt {
  receipt('purchaseReceive'),
  order('purchaseOrderCreate'),
  payment('purchasePay'),
  refund('purchaseCollectRefund');

  const _Attempt(this.action);
  final String action;

  bool get createsPurchase => this == receipt || this == order;
}

typedef _AttemptScope = ({InventoryScope scope, _Attempt attempt});

final _attemptStore = Provider.autoDispose
    .family<LocalAttemptIds, _AttemptScope>(
      (ref, key) => LocalAttemptIds(
        'purchase-${key.attempt.name}',
        key.scope.organizationId,
        key.scope.userId,
      ),
    );

final _pendingAttempts = FutureProvider.autoDispose
    .family<List<String>, _AttemptScope>(
      (ref, key) => ref.watch(_attemptStore(key)).read(),
    );

class PurchaseScreen extends ConsumerWidget {
  const PurchaseScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scope = ref.watch(inventoryScopeProvider);
    final allowed = ref.watch(
      hasPermissionProvider(AppPermission.viewPurchases),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Purchases')),
      body: scope == null || !allowed
          ? const Center(child: Text('Purchase access required.'))
          : _PurchaseBody(key: ValueKey(scope), scope: scope),
    );
  }
}

class _PurchaseBody extends ConsumerStatefulWidget {
  const _PurchaseBody({super.key, required this.scope});
  final InventoryScope scope;
  @override
  ConsumerState<_PurchaseBody> createState() => _PurchaseBodyState();
}

class _PurchaseBodyState extends ConsumerState<_PurchaseBody> {
  final lines = <Map<String, Object?>>[];
  String? supplier, product, account;
  DateTime? billDate;
  String quantity = '1', cost = '', reference = '';
  String gstRate = '';
  String message = '';
  Map<String, Object?>? pending;
  bool busy = false;
  bool ordering = false;
  bool get finance =>
      ref.read(hasPermissionProvider(AppPermission.viewInventoryValuation));
  _AttemptScope _attempt(_Attempt attempt) =>
      (scope: widget.scope, attempt: attempt);

  bool _canStart(_Attempt attempt) =>
      ref.read(_pendingAttempts(_attempt(attempt))).asData?.value.isEmpty ==
      true;

  bool get canStartReceipt => _canStart(_Attempt.receipt);

  _Attempt get entryAttempt => ordering ? _Attempt.order : _Attempt.receipt;

  String _billDateLabel(BuildContext context, DateTime? date) => date == null
      ? 'Supplier invoice date (optional)'
      : 'Supplier invoice date · ${MaterialLocalizations.of(context).formatCompactDate(date)}';

  Future<DateTime?> _pickBillDate(BuildContext context, DateTime? date) =>
      showDatePicker(
        context: context,
        initialDate: date ?? DateTime.now(),
        firstDate: DateTime(2000),
        lastDate: DateTime.now(),
        helpText: 'Supplier invoice date',
      );

  bool _allowed(_Attempt attempt) =>
      ref.read(inventoryScopeProvider) == widget.scope &&
      (!attempt.createsPurchase ||
          ref.read(hasPermissionProvider(AppPermission.createPurchase))) &&
      (attempt == _Attempt.receipt || finance);

  Future<void> _mutate(String action, Map<String, Object?> data) async {
    final repo = ref.read(inventoryRepositoryProvider);
    final attempt = _Attempt.values
        .where((item) => item.action == action)
        .firstOrNull;
    if (attempt == null) {
      return repo.mutate(widget.scope, action, data);
    }
    final key = _attempt(attempt);
    final store = ref.read(_attemptStore(key));
    final id = data['requestId'] as String;
    await store.remember(id);
    if (!mounted) return;
    ref.invalidate(_pendingAttempts(key));
    if (!_allowed(attempt)) {
      throw StateError('Purchase access changed.');
    }
    await repo.mutate(widget.scope, action, data);
    await store.forget(id);
    if (mounted) ref.invalidate(_pendingAttempts(key));
  }

  Future<void> _resolve(String id, _Attempt attempt) async {
    if (busy) return;
    final subject = attempt.name;
    final approved = await AppDialog.confirm(
      context,
      title: 'Check purchase $subject?',
      message:
          'An unrecorded $subject attempt will be closed so it cannot post later.',
      confirmLabel: 'Check $subject',
    );
    if (!mounted || !approved || busy || !_allowed(attempt)) {
      return;
    }
    setState(() => busy = true);
    try {
      final key = _attempt(attempt);
      final store = ref.read(_attemptStore(key));
      final repo = ref.read(inventoryRepositoryProvider);
      final recorded = await switch (attempt) {
        _Attempt.order => repo.resolvePurchaseOrder(widget.scope, id),
        _Attempt.receipt => repo.resolvePurchaseReceipt(widget.scope, id),
        _Attempt.payment || _Attempt.refund => repo.resolvePurchaseSettlement(
          widget.scope,
          id,
          refund: attempt == _Attempt.refund,
        ),
      };
      await store.forget(id);
      if (!mounted) return;
      ref.invalidate(_pendingAttempts(key));
      setState(() {
        if (entryAttempt == attempt && pending?['requestId'] == id) {
          pending = null;
          if (recorded) lines.clear();
        }
        if (actionName == attempt.action && pendingAction?['requestId'] == id) {
          pendingAction = null;
          actionName = null;
        }
        message = recorded
            ? 'Purchase $subject already recorded. Check purchase history.'
            : 'Unrecorded $subject attempt closed. You can enter it again.';
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => message = 'Could not confirm $subject status. Try again.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> submit() async {
    if (busy ||
        ref.read(inventoryScopeProvider) != widget.scope ||
        !ref.read(hasPermissionProvider(AppPermission.createPurchase))) {
      return;
    }
    if (pending == null) {
      if (!_canStart(entryAttempt) || !_allowed(entryAttempt)) return;
      if (supplier == null || lines.isEmpty || reference.trim().isEmpty) {
        setState(
          () => message = 'Select supplier, add products and enter reference.',
        );
        return;
      }
      pending = {
        'supplierId': supplier,
        'lines': List.of(lines),
        'reference': reference.trim(),
        if (!ordering && billDate != null)
          'billDate': billDate!.toIso8601String().substring(0, 10),
        if (!ordering && finance && account != null) 'accountId': account,
        'requestId': ref.read(inventoryRepositoryProvider).newId(widget.scope),
      };
    }
    setState(() => busy = true);
    try {
      await _mutate(
        ordering ? 'purchaseOrderCreate' : 'purchaseReceive',
        pending!,
      );
      if (mounted) {
        setState(() {
          pending = null;
          lines.clear();
          if (!ordering) billDate = null;
          message = ordering ? 'Purchase order created.' : 'Purchase received.';
        });
      }
    } catch (error) {
      handleFailure(error, action: false);
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  Map<String, Object?>? pendingAction;
  String? actionName;

  void handleFailure(Object error, {required bool action}) {
    if (!mounted) return;
    setState(() {
      if (error is FirebaseFunctionsException &&
          const {
            'invalid-argument',
            'failed-precondition',
            'already-exists',
            'permission-denied',
            'not-found',
          }.contains(error.code)) {
        if (action) {
          pendingAction = null;
          actionName = null;
        } else {
          pending = null;
        }
        message =
            error.message ?? 'Purchase operation declined. Review the details.';
      } else {
        message = 'Not confirmed. Retry the same operation.';
      }
    });
  }

  Future<void> cancelOrder(String orderId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Cancel this purchase order?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Back'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Cancel order'),
          ),
        ],
      ),
    );
    if (!mounted ||
        confirmed != true ||
        busy ||
        pendingAction != null ||
        ref.read(inventoryScopeProvider) != widget.scope ||
        !finance) {
      return;
    }
    actionName = 'purchaseOrderCancel';
    pendingAction = {'orderId': orderId};
    await runAction();
  }

  Future<void> receiveOrder(Map<String, dynamic> order) async {
    if (!canStartReceipt) return;
    var bill = '';
    DateTime? receivedBillDate;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Receive full order'),
        scrollable: true,
        content: StatefulBuilder(
          builder: (context, update) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                decoration: const InputDecoration(
                  labelText: 'Supplier bill reference',
                ),
                onChanged: (value) => bill = value.trim(),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () async {
                  final selected = await _pickBillDate(
                    context,
                    receivedBillDate,
                  );
                  if (context.mounted && selected != null) {
                    update(() => receivedBillDate = selected);
                  }
                },
                child: Text(_billDateLabel(context, receivedBillDate)),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Back'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Receive unpaid'),
          ),
        ],
      ),
    );
    if (!mounted ||
        confirmed != true ||
        busy ||
        pendingAction != null ||
        ref.read(inventoryScopeProvider) != widget.scope ||
        !finance ||
        !canStartReceipt) {
      return;
    }
    if (bill.isEmpty) {
      setState(() => message = 'Enter a supplier bill reference.');
      return;
    }
    actionName = 'purchaseReceive';
    pendingAction = {
      'orderId': order['id'],
      'supplierId': order['supplierId'],
      'reference': bill,
      if (receivedBillDate != null)
        'billDate': receivedBillDate!.toIso8601String().substring(0, 10),
      'requestId': ref.read(inventoryRepositoryProvider).newId(widget.scope),
      'lines': [
        for (final line in (order['lines'] as List).cast<Map>())
          {
            for (final key in [
              'productId',
              'quantity',
              'unitCostMinor',
              'discountMinor',
              'taxBasisPoints',
            ])
              key: line[key],
          },
      ],
    };
    await runAction();
  }

  Future<void> runAction() async {
    if (busy ||
        pendingAction == null ||
        !finance ||
        ref.read(inventoryScopeProvider) != widget.scope) {
      return;
    }
    setState(() => busy = true);
    try {
      await _mutate(actionName!, pendingAction!);
      if (mounted) {
        setState(() {
          pendingAction = null;
          message = 'Operation recorded.';
        });
      }
    } catch (error) {
      handleFailure(error, action: true);
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  Future<void> purchaseAction(
    Map<String, dynamic> p,
    List<Map<String, dynamic>> accounts,
    bool returning, {
    bool refund = false,
  }) async {
    if (busy || pendingAction != null) return;
    final settlement = refund ? _Attempt.refund : _Attempt.payment;
    if (!returning && !_canStart(settlement)) return;
    final form = GlobalKey<FormState>();
    String? selected;
    String amount = '', reason = '';
    final choices = returning
        ? (p['lines'] as List)
              .whereType<Map>()
              .map((l) => Map<String, dynamic>.from(l))
              .toList()
        : accounts
              .where(
                (a) =>
                    a['isArchived'] == false &&
                    a['currency'] == 'INR' &&
                    ['cash', 'bank', 'upi', 'wallet'].contains(a['type']),
              )
              .toList();
    String choiceName(Map<String, dynamic> choice) =>
        (choice['name'] ??
                choice['productName'] ??
                choice['productId'] ??
                choice['id'])
            .toString();
    int? parseAmount(String value) =>
        returning ? int.tryParse(value) : MoneyUtils.tryFromMajorUnits(value);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AppFormDialog(
        title: returning
            ? 'Return purchase'
            : refund
            ? 'Receive supplier refund'
            : 'Pay supplier',
        content: Form(
          key: form,
          child: AppFormLayout(
            children: [
              DropdownButtonFormField<String>(
                isExpanded: true,
                itemHeight: null,
                decoration: InputDecoration(
                  labelText: returning
                      ? 'Product to return'
                      : 'Payment account',
                ),
                selectedItemBuilder: (_) => [
                  for (final choice in choices)
                    Text(
                      choiceName(choice),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
                items: [
                  for (final c in choices)
                    DropdownMenuItem(
                      value: (returning ? c['productId'] : c['id']) as String,
                      child: Text(choiceName(c)),
                    ),
                ],
                onChanged: (v) => selected = v,
                validator: (value) => value == null
                    ? returning
                          ? 'Select a product.'
                          : 'Select an account.'
                    : null,
              ),
              TextFormField(
                keyboardType: TextInputType.numberWithOptions(
                  decimal: !returning,
                ),
                decoration: InputDecoration(
                  labelText: returning ? 'Quantity' : 'Amount (₹)',
                ),
                onChanged: (v) => amount = v,
                validator: (value) => (parseAmount(value ?? '') ?? 0) <= 0
                    ? returning
                          ? 'Enter a positive whole quantity.'
                          : 'Enter a positive amount.'
                    : null,
              ),
              TextFormField(
                decoration: InputDecoration(
                  labelText: returning
                      ? 'Reason'
                      : refund
                      ? 'Refund reference'
                      : 'Payment reference',
                ),
                onChanged: (v) => reason = v.trim(),
                validator: (value) => (value ?? '').trim().isEmpty
                    ? returning
                          ? 'Enter a reason.'
                          : 'Enter a reference.'
                    : null,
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
            onPressed: () {
              if (form.currentState?.validate() == true) {
                Navigator.pop(ctx, true);
              }
            },
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (!mounted ||
        ok != true ||
        busy ||
        pendingAction != null ||
        !finance ||
        (!returning && !_canStart(settlement)) ||
        ref.read(inventoryScopeProvider) != widget.scope) {
      return;
    }
    final n = parseAmount(amount);
    if (selected == null || n == null || n <= 0 || reason.isEmpty) {
      setState(() => message = 'Enter valid operation details.');
      return;
    }
    actionName = returning
        ? 'purchaseReturn'
        : refund
        ? 'purchaseCollectRefund'
        : 'purchasePay';
    pendingAction = {
      'purchaseId': p['id'],
      'requestId': ref.read(inventoryRepositoryProvider).newId(widget.scope),
      if (returning) ...{
        'productId': selected,
        'quantity': n,
        'reason': reason,
      } else ...{
        'accountId': selected,
        'amountMinor': n,
        'reference': reason,
      },
    };
    await runAction();
  }

  @override
  Widget build(BuildContext context) {
    final private = ref.watch(
      hasPermissionProvider(AppPermission.viewInventoryValuation),
    );
    final canCreate = ref.watch(
      hasPermissionProvider(AppPermission.createPurchase),
    );
    final attemptsByType = {
      for (final attempt in _Attempt.values)
        if ((!attempt.createsPurchase || canCreate) &&
            (attempt == _Attempt.receipt || private))
          attempt: ref.watch(_pendingAttempts(_attempt(attempt))),
    };
    bool mayStart(_Attempt attempt) =>
        attemptsByType[attempt]?.asData?.value.isEmpty == true;
    final mayStartReceipt = mayStart(_Attempt.receipt);
    final mayStartPurchase = mayStart(entryAttempt);
    final suppliers = ref.watch(
      inventoryItemsProvider((scope: widget.scope, collection: 'suppliers')),
    );
    final products = ref.watch(
      inventoryItemsProvider((
        scope: widget.scope,
        collection: 'productCatalogue',
      )),
    );
    final history = ref.watch(
      inventoryItemsProvider((
        scope: widget.scope,
        collection: private ? 'purchases' : 'purchaseCatalogue',
      )),
    );
    final accounts = private
        ? ref
                  .watch(
                    inventoryItemsProvider((
                      scope: widget.scope,
                      collection: 'financialAccounts',
                    )),
                  )
                  .asData
                  ?.value ??
              []
        : <Map<String, dynamic>>[];
    final locked = busy || pending != null;
    Widget picker(
      String label,
      List<Map<String, dynamic>> items,
      String? selected,
      ValueChanged<String?> change,
    ) {
      final active = items.where((p) => p['isArchived'] == false).toList();
      return DropdownButtonFormField<String>(
        key: ValueKey((label, selected, active.map((p) => p['id']).join(','))),
        initialValue: active.any((p) => p['id'] == selected) ? selected : null,
        isExpanded: true,
        decoration: InputDecoration(labelText: label),
        items: [
          for (final p in active)
            DropdownMenuItem(
              value: p['id'] as String,
              child: Text(
                (p['name'] ?? p['id']).toString(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        onChanged: locked ? null : change,
      );
    }

    return AppPage(
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final MapEntry(key: attempt, value: attempts)
                  in attemptsByType.entries)
                attempts.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (_, _) => TextButton(
                    onPressed: () =>
                        ref.invalidate(_pendingAttempts(_attempt(attempt))),
                    child: Text(
                      'Could not read pending ${attempt.name}s. Retry',
                    ),
                  ),
                  data: (ids) => Column(
                    children: [
                      for (final (index, id) in ids.indexed)
                        TextButton(
                          onPressed: busy ? null : () => _resolve(id, attempt),
                          child: Text(
                            'Check pending ${attempt.name}'
                            '${ids.length == 1 ? '' : ' ${index + 1}'}',
                          ),
                        ),
                    ],
                  ),
                ),
              if (canCreate) ...[
                if (private)
                  SwitchListTile(
                    title: const Text('Create a purchase order'),
                    value: ordering,
                    onChanged: locked
                        ? null
                        : (value) => setState(() => ordering = value),
                  ),
                Text(
                  ordering ? 'Order products' : 'Receive purchase',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                AppFormLayout(
                  children: [
                    picker(
                      'Supplier',
                      suppliers.asData?.value ?? [],
                      supplier,
                      (v) => setState(() => supplier = v),
                    ),
                    picker(
                      'Product',
                      products.asData?.value ?? [],
                      product,
                      (v) => setState(() => product = v),
                    ),
                    TextFormField(
                      initialValue: '1',
                      enabled: !locked,
                      decoration: const InputDecoration(labelText: 'Quantity'),
                      keyboardType: TextInputType.number,
                      onChanged: (v) => quantity = v,
                    ),
                    TextField(
                      enabled: !locked,
                      decoration: const InputDecoration(
                        labelText: 'Unit cost before GST (₹)',
                      ),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (v) => cost = v,
                    ),
                    TextField(
                      enabled: !locked,
                      decoration: const InputDecoration(
                        labelText: 'GST rate (%)',
                        hintText: '0',
                      ),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (value) => gstRate = value.trim(),
                    ),
                  ],
                ),
                TextButton(
                  onPressed: locked
                      ? null
                      : () {
                          final q = int.tryParse(quantity);
                          final c = MoneyUtils.tryFromMajorUnits(cost);
                          final rate = MoneyUtils.tryFromMajorUnits(
                            gstRate.isEmpty ? '0' : gstRate,
                          );
                          if (rate == null || rate < 0 || rate > 10000) {
                            setState(
                              () => message = 'Enter a GST rate from 0 to 100 with up to two decimal places.',
                            );
                            return;
                          }
                          if (product == null ||
                              q == null ||
                              q <= 0 ||
                              c == null ||
                              c < 0 ||
                              lines.length >= 50 ||
                              lines.any((l) => l['productId'] == product)) {
                            setState(
                              () => message = 'Enter valid unique product, quantity and cost.',
                            );
                            return;
                          }
                          setState(
                            () => lines.add({
                              'productId': product,
                              'quantity': q,
                              'unitCostMinor': c,
                              'discountMinor': 0,
                              'taxBasisPoints': rate,
                            }),
                          );
                        },
                  child: const Text('Add product'),
                ),
                for (final line in lines)
                  ListTile(
                    title: Text(
                      products.asData?.value
                              .where(
                                (product) => product['id'] == line['productId'],
                              )
                              .firstOrNull?['name']
                              ?.toString() ??
                          'Selected product',
                    ),
                    subtitle: Text(
                      "${line['quantity']} units · ${MoneyUtils.format(line['unitCostMinor'] as int)} per unit · ${MoneyUtils.rupeeInput(line['taxBasisPoints'] as int)}% GST",
                    ),
                    trailing: IconButton(
                      tooltip: 'Remove product',
                      onPressed: locked
                          ? null
                          : () => setState(() => lines.remove(line)),
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                  ),
                TextField(
                  enabled: !locked,
                  decoration: InputDecoration(
                    labelText: ordering
                        ? 'Order reference'
                        : 'Supplier bill reference',
                  ),
                  onChanged: (v) => reference = v,
                ),
                if (!ordering) ...[
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: locked
                        ? null
                        : () async {
                            final selected = await _pickBillDate(
                              context,
                              billDate,
                            );
                            if (mounted && selected != null) {
                              setState(() => billDate = selected);
                            }
                          },
                    child: Text(_billDateLabel(context, billDate)),
                  ),
                  if (billDate != null)
                    TextButton(
                      onPressed: locked
                          ? null
                          : () => setState(() => billDate = null),
                      child: const Text('Clear invoice date'),
                    ),
                ],
                if (private && !ordering)
                  picker(
                    'Payment account (optional)',
                    accounts
                        .where(
                          (a) =>
                              [
                                'cash',
                                'bank',
                                'upi',
                                'wallet',
                              ].contains(a['type']) &&
                              a['currency'] == 'INR',
                        )
                        .toList(),
                    account,
                    (v) => setState(() => account = v),
                  ),
                if (private && !ordering)
                  TextButton(
                    onPressed: locked
                        ? null
                        : () => setState(() => account = null),
                    child: const Text('Leave unpaid'),
                  ),
                FilledButton(
                  onPressed: busy || (pending == null && !mayStartPurchase)
                      ? null
                      : submit,
                  child: Text(
                    pending != null
                        ? 'Retry same request'
                        : ordering
                        ? 'Place order'
                        : 'Receive purchase',
                  ),
                ),
                Text(message),
              ],
              const SizedBox(height: 24),
              if (pendingAction != null)
                TextButton(
                  onPressed: busy ? null : runAction,
                  child: const Text('Retry same operation'),
                ),
              Text(
                'Purchase history',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              history.when(
                loading: () => const LinearProgressIndicator(),
                error: (_, _) => const Text('Purchase history unavailable'),
                data: (items) => Column(
                  children: [
                    for (final p in items)
                      Card(
                        child: Column(
                          children: [
                            ListTile(
                              title: Text(p['reference'].toString()),
                              subtitle: Text(
                                private && p['status'] == 'received'
                                    ? "Outstanding: ${MoneyUtils.format(p['outstandingMinor'] as int? ?? 0)}"
                                    : p['status'].toString(),
                              ),
                            ),
                            if (private && p['status'] == 'ordered')
                              TextButton(
                                onPressed:
                                    busy ||
                                        pendingAction != null ||
                                        !mayStartReceipt
                                    ? null
                                    : () => receiveOrder(p),
                                child: const Text('Receive full order'),
                              ),
                            if (private && p['status'] == 'ordered')
                              TextButton(
                                onPressed: busy || pendingAction != null
                                    ? null
                                    : () => cancelOrder(p['id'] as String),
                                child: const Text('Cancel order'),
                              ),
                            if (private &&
                                (p['outstandingMinor'] as int? ?? 0) > 0)
                              TextButton(
                                onPressed:
                                    busy ||
                                        pendingAction != null ||
                                        !mayStart(_Attempt.payment)
                                    ? null
                                    : () => purchaseAction(p, accounts, false),
                                child: const Text('Pay supplier'),
                              ),
                            if (private &&
                                (p['refundDueMinor'] as int? ?? 0) > 0) ...[
                              Text(
                                "Refund due: ${MoneyUtils.format(p['refundDueMinor'] as int)}",
                              ),
                              TextButton(
                                onPressed:
                                    busy ||
                                        pendingAction != null ||
                                        !mayStart(_Attempt.refund)
                                    ? null
                                    : () => purchaseAction(
                                        p,
                                        accounts,
                                        false,
                                        refund: true,
                                      ),
                                child: const Text('Receive supplier refund'),
                              ),
                            ],
                            if (private && p['status'] == 'received')
                              TextButton(
                                onPressed: busy || pendingAction != null
                                    ? null
                                    : () => purchaseAction(p, accounts, true),
                                child: const Text('Return product'),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
