import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/security/app_permission.dart';
import '../../../core/services/firebase_callable_client.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../finance/domain/utils/money_utils.dart';
import '../data/checkout_attempts.dart';
import '../../inventory/data/inventory_repository.dart';
import '../../inventory/presentation/inventory_provider.dart';
import '../../workspace/presentation/providers/workspace_provider.dart';

class SaleCreateForm extends ConsumerStatefulWidget {
  const SaleCreateForm({super.key, required this.scope});
  final InventoryScope scope;

  @override
  ConsumerState<SaleCreateForm> createState() => _SaleCreateFormState();
}

class _SaleCreateFormState extends ConsumerState<SaleCreateForm> {
  final quantity = TextEditingController(text: '1');
  final discount = TextEditingController(text: '0');
  final tax = TextEditingController(text: '0');
  final cart = <Map<String, Object?>>[];
  String? productId;
  String? customerId;
  String method = 'cash';
  String? accountId;
  String? requestId;
  Map<String, Object?>? pending;
  String? message;
  bool busy = false;
  late final attempts = CheckoutAttempts(widget.scope);
  List<String>? unresolved;

  @override
  void initState() {
    super.initState();
    loadAttempts();
  }

  Future<void> loadAttempts() async {
    try {
      final ids = await attempts.read();
      if (mounted) setState(() => unresolved = ids);
    } catch (_) {
      if (mounted) {
        setState(() => message = 'Unable to read checkout recovery data.');
      }
    }
  }

  Future<void> resolve(String id) async {
    if (busy ||
        ref.read(inventoryScopeProvider) != widget.scope ||
        !ref.read(hasPermissionProvider(AppPermission.createSale))) {
      return;
    }
    setState(() => busy = true);
    try {
      final result = await FirebaseCallableClient().call(
        'salesResolveCheckout',
        {'organizationId': widget.scope.organizationId, 'requestId': id},
      );
      if (result is! Map ||
          !['recorded', 'closed'].contains(result['status'])) {
        throw StateError('Unknown checkout status');
      }
      await attempts.forget(id);
      if (!mounted) return;
      setState(() {
        unresolved?.remove(id);
        if (requestId == id) {
          if (result['status'] == 'recorded') cart.clear();
          pending = null;
          requestId = null;
        }
        message = result['status'] == 'recorded'
            ? 'Sale recorded. Check sale ${result['id']} in history.'
            : 'Attempt closed without a sale. Review the cart before checkout.';
      });
    } catch (_) {
      if (mounted) setState(() => message = 'Status unavailable. Check again.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    quantity.dispose();
    discount.dispose();
    tax.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy ||
        unresolved == null ||
        unresolved!.isNotEmpty ||
        ref.read(inventoryScopeProvider) != widget.scope ||
        !ref.read(hasPermissionProvider(AppPermission.createSale))) {
      return;
    }
    final repo = ref.read(inventoryRepositoryProvider);
    try {
      if (pending == null) {
        if (cart.isEmpty || (method == 'credit' && customerId == null)) {
          throw const FormatException();
        }
        requestId = repo.newId(widget.scope);
        pending = {
          'requestId': requestId,
          'customerId': customerId,
          'lines': cart.map((line) => Map<String, Object?>.of(line)).toList(),
          'paymentMethod': method,
          if (method != 'credit' &&
              accountId != null &&
              ref.read(hasPermissionProvider(AppPermission.processRefund)))
            'accountId': accountId,
        };
      }
      setState(() {
        busy = true;
        message = null;
      });
      await attempts.remember(requestId!);
      if (!mounted || ref.read(inventoryScopeProvider) != widget.scope) {
        return;
      }
      await repo.mutate(widget.scope, 'salesCheckout', pending!);
      await attempts.forget(requestId!);
      if (!mounted) return;
      setState(() {
        cart.clear();
        pending = null;
        requestId = null;
        message = 'Sale recorded. Check finance status in sales history.';
        quantity.text = '1';
        discount.text = '0';
      });
    } on FormatException {
      if (mounted) setState(() => message = 'Check sale inputs.');
    } catch (_) {
      if (mounted) {
        setState(() => message = 'Sale not confirmed. Retry unchanged.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void addLine(List<Map<String, dynamic>> products, bool canDiscount) {
    final units = int.tryParse(quantity.text.trim());
    final int reduction;
    final int rate;
    try {
      reduction = canDiscount ? MoneyUtils.fromMajorUnits(discount.text) : 0;
      rate = MoneyUtils.fromMajorUnits(tax.text);
    } on FormatException {
      setState(
        () =>
            message = 'Enter a discount and tax with up to two decimal places.',
      );
      return;
    }
    final matches = products.where((p) => p['id'] == productId);
    if (matches.isEmpty ||
        units == null ||
        units <= 0 ||
        reduction < 0 ||
        rate < 0 ||
        rate > 10000 ||
        cart.length >= 50 ||
        cart.any((l) => l['productId'] == productId)) {
      setState(() => message = 'Check inputs or remove the existing product.');
      return;
    }
    final product = matches.first;
    final stock = product['stockQuantity'];
    final price = product['sellingPriceMinor'];
    if (stock is! int ||
        price is! int ||
        units > stock ||
        BigInt.from(reduction) > BigInt.from(price) * BigInt.from(units)) {
      setState(() => message = 'Insufficient stock or invalid discount.');
      return;
    }
    setState(() {
      cart.add({
        'productId': productId,
        'quantity': units,
        'discountMinor': reduction,
        'taxBasisPoints': rate,
      });
      quantity.text = '1';
      discount.text = '0';
      message = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final products = ref.watch(
      inventoryItemsProvider((
        scope: widget.scope,
        collection: 'productCatalogue',
      )),
    );
    final customers = ref.watch(
      inventoryItemsProvider((scope: widget.scope, collection: 'customers')),
    );
    final canDiscount = ref.watch(
      hasPermissionProvider(AppPermission.applyDiscount),
    );
    final canPost = ref.watch(
      hasPermissionProvider(AppPermission.processRefund),
    );
    final accounts = canPost
        ? ref.watch(
            inventoryItemsProvider((
              scope: widget.scope,
              collection: 'financialAccounts',
            )),
          )
        : null;
    final eligible =
        accounts?.asData?.value
            .where(
              (a) =>
                  a['isArchived'] == false &&
                  a['currency'] == 'INR' &&
                  (method == 'cash'
                      ? a['type'] == 'cash'
                      : method == 'bank'
                      ? a['type'] == 'bank'
                      : ['bank', 'upi', 'wallet'].contains(a['type'])),
            )
            .toList() ??
        [];
    final recovering = unresolved == null || unresolved!.isNotEmpty;
    final locked = busy || pending != null || recovering;
    final available =
        products.asData?.value
            .where((p) => p['isArchived'] == false)
            .toList() ??
        [];
    final buyers =
        customers.asData?.value
            .where((p) => p['isArchived'] == false)
            .toList() ??
        [];
    BigInt subtotal = BigInt.zero;
    BigInt reductions = BigInt.zero;
    BigInt taxes = BigInt.zero;
    bool previewAvailable = true;
    for (final line in cart) {
      final product = available
          .where((p) => p['id'] == line['productId'])
          .firstOrNull;
      final price = product?['sellingPriceMinor'];
      if (price is! int) {
        previewAvailable = false;
        continue;
      }
      final gross = BigInt.from(price) * BigInt.from(line['quantity'] as int);
      final reduction = BigInt.from(line['discountMinor'] as int);
      if (reduction > gross) {
        previewAvailable = false;
        continue;
      }
      subtotal += gross;
      reductions += reduction;
      taxes +=
          ((gross - reduction) * BigInt.from(line['taxBasisPoints'] as int) +
              BigInt.from(5000)) ~/
          BigInt.from(10000);
    }
    String money(BigInt value) =>
        '₹${value ~/ BigInt.from(100)}.${(value % BigInt.from(100)).toString().padLeft(2, '0')}';
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('New sale', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: AppSpacing.lg),
            if (unresolved == null)
              TextButton(
                onPressed: loadAttempts,
                child: const Text('Read checkout recovery data'),
              ),
            for (final id in unresolved ?? <String>[])
              OutlinedButton(
                onPressed: busy ? null : () => resolve(id),
                child: Text('Check sale attempt $id and close if unposted'),
              ),
            if (pending != null && requestId != null && !recovering)
              TextButton(
                onPressed: busy ? null : () => resolve(requestId!),
                child: const Text('Check status and close if unposted'),
              ),
            AppFormLayout(
              children: [
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: available.any((p) => p['id'] == productId)
                      ? productId
                      : null,
                  decoration: const InputDecoration(labelText: 'Product'),
                  items: [
                    for (final p in available)
                      DropdownMenuItem(
                        value: p['id'] as String,
                        child: Text(
                          "${p['name']} · Stock ${p['stockQuantity']}",
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: locked
                      ? null
                      : (v) => setState(() => productId = v),
                ),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: buyers.any((p) => p['id'] == customerId)
                      ? customerId
                      : '',
                  decoration: const InputDecoration(labelText: 'Customer'),
                  items: [
                    const DropdownMenuItem(value: '', child: Text('Walk-in')),
                    for (final p in buyers)
                      DropdownMenuItem(
                        value: p['id'] as String,
                        child: Text(
                          p['name'].toString(),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: locked
                      ? null
                      : (v) => setState(() => customerId = v == '' ? null : v),
                ),
                TextField(
                  controller: quantity,
                  enabled: !locked,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Quantity'),
                ),
                if (canDiscount)
                  TextField(
                    controller: discount,
                    enabled: !locked,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Line discount (₹)',
                    ),
                  ),
                TextField(
                  controller: tax,
                  enabled: !locked,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Tax (%)'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            OutlinedButton(
              onPressed: locked ? null : () => addLine(available, canDiscount),
              child: const Text('Add product to cart'),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text('Cart', style: Theme.of(context).textTheme.titleMedium),
            if (cart.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
                child: Text('Add a product to start this sale.'),
              ),
            for (final line in cart)
              ListTile(
                title: Text(
                  available
                          .where((p) => p['id'] == line['productId'])
                          .map((p) => p['name'].toString())
                          .firstOrNull ??
                      line['productId'].toString(),
                ),
                subtitle: Text("${line['quantity']} units"),
                trailing: IconButton(
                  tooltip: 'Remove product',
                  onPressed: locked
                      ? null
                      : () => setState(() => cart.remove(line)),
                  icon: const Icon(Icons.remove_circle_outline),
                ),
              ),
            const SizedBox(height: AppSpacing.xl),
            Text(
              'Payment summary',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.md),
            AppFormLayout(
              children: [
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: method,
                  decoration: const InputDecoration(
                    labelText: 'Payment method',
                  ),
                  items: [
                    for (final value in ['cash', 'upi', 'bank', 'credit'])
                      DropdownMenuItem(value: value, child: Text(value)),
                  ],
                  onChanged: locked
                      ? null
                      : (v) => setState(() {
                          method = v ?? 'cash';
                          accountId = null;
                        }),
                ),
                if (canPost && method != 'credit')
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    key: ValueKey(method),
                    initialValue: eligible.any((a) => a['id'] == accountId)
                        ? accountId
                        : '',
                    decoration: const InputDecoration(
                      labelText: 'Payment account',
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: '',
                        child: Text('Post later'),
                      ),
                      for (final a in eligible)
                        DropdownMenuItem(
                          value: a['id'] as String,
                          child: Text(
                            a['name'].toString(),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: locked
                        ? null
                        : (v) => setState(() => accountId = v == '' ? null : v),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            if (products.hasError || customers.hasError)
              const Text('Some catalogue data could not be loaded.'),
            if (cart.isNotEmpty && previewAvailable) ...[
              Text('Subtotal: ${money(subtotal)}'),
              Text('Discount: ${money(reductions)}'),
              Text('Tax: ${money(taxes)}'),
              Text(
                'Estimated total: ${money(subtotal - reductions + taxes)}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const Text('Final prices are calculated by the server.'),
            ],
            if (cart.isNotEmpty && !previewAvailable)
              const Text('Price preview unavailable. Check catalogue.'),
            if (message != null) Text(message!),
            const SizedBox(height: AppSpacing.md),
            FilledButton(
              onPressed: busy || recovering || (cart.isEmpty && pending == null)
                  ? null
                  : submit,
              child: Text(
                pending == null ? 'Checkout cart' : 'Retry same sale',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
