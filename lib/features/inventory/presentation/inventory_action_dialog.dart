import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/security/app_permission.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../finance/domain/utils/money_utils.dart';
import '../../workspace/presentation/providers/workspace_provider.dart';
import '../data/inventory_repository.dart';
import '../domain/utils/stock_balance_engine.dart';
import 'inventory_provider.dart';

class InventoryActionDialog extends ConsumerStatefulWidget {
  const InventoryActionDialog({
    super.key,
    required this.scope,
    required this.function,
    required this.permission,
    required this.payload,
    this.record,
  });

  final InventoryScope scope;
  final String function;
  final AppPermission permission;
  final Map<String, Object?> payload;
  final Map<String, dynamic>? record;

  @override
  ConsumerState<InventoryActionDialog> createState() =>
      _InventoryActionDialogState();
}

class _InventoryActionDialogState extends ConsumerState<InventoryActionDialog> {
  final _form = GlobalKey<FormState>();
  final _input = <String, String>{};
  static const _cost = 'Purchase price (₹)';
  static const _price = 'Selling price (₹)';
  static const _threshold = 'Low stock threshold';
  Map<String, Object?>? _pending;
  String? _categoryId;
  String? _error;
  bool _busy = false;
  int _categoryLimit = 50;

  bool get _product =>
      widget.function == 'inventoryCreateProduct' ||
      widget.function == 'inventoryUpdateProduct';
  bool get _category => widget.function == 'inventoryMutateCategory';
  bool get _adjustment => widget.function == 'inventoryAdjustStock';
  bool get _archive =>
      widget.function == 'inventoryArchiveProduct' ||
      widget.payload['action'] == 'archive';
  bool get _stockIn => widget.payload['type'] == 'stockIn';

  @override
  void initState() {
    super.initState();
    final record = widget.record;
    _input.addAll({
      'Name': record?['name'] as String? ?? '',
      'SKU': record?['sku'] as String? ?? '',
      'Barcode': record?['barcode'] as String? ?? '',
      _cost: MoneyUtils.rupeeInput(record?['purchasePriceMinor'] as int? ?? 0),
      _price: MoneyUtils.rupeeInput(record?['sellingPriceMinor'] as int? ?? 0),
      _threshold: (record?['lowStockThreshold'] ?? 0).toString(),
      'Quantity': '',
      'Reason': '',
    });
    _categoryId = record?['categoryId'] as String?;
  }

  bool _authorized({required bool reactive}) {
    final read = reactive ? ref.watch : ref.read;
    return read(inventoryScopeProvider) == widget.scope &&
        read(hasPermissionProvider(widget.permission)) &&
        (!_product ||
            read(hasPermissionProvider(AppPermission.viewInventoryValuation)));
  }

  Future<void> _save() async {
    if (_busy || !_authorized(reactive: false)) return;
    if (_pending == null && !_form.currentState!.validate()) return;
    final repository = ref.read(inventoryRepositoryProvider);
    String value(String field) => _input[field]!.trim();
    try {
      setState(() {
        _busy = true;
        _error = null;
        _pending ??= {
          ...widget.payload,
          'requestId': repository.newId(widget.scope),
          if (_product)
            'product': {
              'name': value('Name'),
              'sku': value('SKU'),
              'barcode': value('Barcode').isEmpty ? null : value('Barcode'),
              'categoryId': _categoryId,
              'purchasePriceMinor': MoneyUtils.fromMajorUnits(value(_cost)),
              'sellingPriceMinor': MoneyUtils.fromMajorUnits(value(_price)),
              'lowStockThreshold': int.parse(value(_threshold)),
            },
          if (_adjustment) ...{
            'quantity': int.parse(value('Quantity')),
            'reason': value('Reason'),
          },
          if (_category && !_archive) 'name': value('Name'),
        };
      });
      await repository.mutate(widget.scope, widget.function, _pending!);
      if (mounted) Navigator.pop(context);
    } on FirebaseFunctionsException catch (error) {
      if (!mounted) return;
      final rejected = {
        'already-exists',
        'invalid-argument',
        'failed-precondition',
        'permission-denied',
        'not-found',
      }.contains(error.code);
      setState(() {
        if (rejected) _pending = null;
        _error = rejected
            ? error.message ?? 'Check the details and try again.'
            : 'Could not confirm the change. Retry the same request.';
      });
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not confirm the change. Try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(
    String label, {
    int? length,
    TextInputType? keyboard,
    String? Function(String)? validator,
    bool optional = false,
  }) => TextFormField(
    initialValue: _input[label],
    enabled: _pending == null && !_busy,
    maxLength: length,
    keyboardType: keyboard,
    decoration: InputDecoration(labelText: label),
    onChanged: (value) => _input[label] = value,
    validator: (value) {
      final text = value?.trim() ?? '';
      if (text.isEmpty) {
        return optional ? null : 'Enter ${label.toLowerCase()}.';
      }
      return validator?.call(text);
    },
  );

  String? _amount(String text) {
    try {
      return MoneyUtils.fromMajorUnits(text) < 0
          ? 'Enter a non-negative amount.'
          : null;
    } on FormatException {
      return 'Enter a valid amount in rupees.';
    }
  }

  String? _units(String text, {required bool positive}) {
    final units = int.tryParse(text);
    return !RegExp(r'^\d+$').hasMatch(text) ||
            units == null ||
            units < (positive ? 1 : 0) ||
            units > StockBalanceEngine.maxQuantity
        ? 'Enter a valid whole quantity.'
        : null;
  }

  Widget _categoryField() {
    final provider = inventoryBrowserProvider((
      scope: widget.scope,
      collection: 'categories',
      limit: _categoryLimit + 1,
    ));
    return ref
        .watch(provider)
        .when(
          loading: () => const LinearProgressIndicator(
            semanticsLabel: 'Loading categories',
          ),
          error: (_, _) => TextButton(
            onPressed: () => ref.invalidate(provider),
            child: const Text('Categories unavailable. Retry'),
          ),
          data: (records) {
            final categories =
                records
                    .take(_categoryLimit)
                    .where((item) => item['isArchived'] == false)
                    .toList()
                  ..sort(
                    (a, b) => (a['name'] as String).toLowerCase().compareTo(
                      (b['name'] as String).toLowerCase(),
                    ),
                  );
            final hasSelected = categories.any(
              (item) => item['id'] == _categoryId,
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DropdownButtonFormField<String?>(
                  key: ValueKey((hasSelected, _categoryId)),
                  initialValue: _categoryId,
                  isExpanded: true,
                  itemHeight: null,
                  decoration: const InputDecoration(labelText: 'Category'),
                  selectedItemBuilder: (_) => [
                    const Text('No category'),
                    if (_categoryId != null && !hasSelected)
                      const Text('Current category'),
                    for (final category in categories)
                      Tooltip(
                        message: category['name'] as String,
                        child: Text(
                          category['name'] as String,
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                        ),
                      ),
                  ],
                  items: [
                    const DropdownMenuItem(child: Text('No category')),
                    if (_categoryId != null && !hasSelected)
                      DropdownMenuItem(
                        value: _categoryId,
                        child: const Text('Current category'),
                      ),
                    for (final category in categories)
                      DropdownMenuItem(
                        value: category['id'] as String,
                        child: Text(category['name'] as String),
                      ),
                  ],
                  onChanged: _pending != null
                      ? null
                      : (value) => setState(() => _categoryId = value),
                ),
                if (records.length > _categoryLimit)
                  TextButton(
                    onPressed: _pending != null
                        ? null
                        : () => setState(() => _categoryLimit += 50),
                    child: const Text('Load more categories'),
                  ),
              ],
            );
          },
        );
  }

  @override
  Widget build(BuildContext context) {
    if (!_authorized(reactive: true)) {
      return AlertDialog(
        title: const Text('Inventory access changed'),
        scrollable: true,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      );
    }
    final title = switch (widget.function) {
      'inventoryCreateProduct' => 'Add product',
      'inventoryUpdateProduct' => 'Edit product',
      'inventoryArchiveProduct' => 'Archive product',
      'inventoryAdjustStock' => _stockIn ? 'Stock in' : 'Stock out',
      _ =>
        _archive
            ? 'Archive category'
            : widget.record == null
            ? 'Add category'
            : 'Edit category',
    };
    final name = widget.record?['name'] as String?;
    return PopScope(
      canPop: !_busy,
      child: AppFormDialog(
        title: title,
        content: SizedBox(
          width: 680,
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!_product && name != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: Text(
                      name,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                if (_archive)
                  Text(
                    _category
                        ? 'Archived categories cannot be assigned to new products.'
                        : 'Archived products leave the active catalogue. Stock history is retained.',
                  )
                else if (_adjustment)
                  AppFormLayout(
                    children: [
                      _field(
                        'Quantity',
                        keyboard: TextInputType.number,
                        validator: (text) => _units(text, positive: true),
                      ),
                      _field('Reason', length: 500),
                    ],
                  )
                else if (_product)
                  AppFormLayout(
                    children: [
                      _field('Name', length: 120),
                      _field(
                        'SKU',
                        length: 64,
                        validator: (text) =>
                            RegExp(r'^[A-Za-z0-9][A-Za-z0-9._-]*$')
                                .hasMatch(text)
                            ? null
                            : 'Use letters, numbers, dots, dashes or underscores.',
                      ),
                      _field('Barcode', length: 128, optional: true),
                      _categoryField(),
                      _field(
                        _cost,
                        keyboard: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        validator: _amount,
                      ),
                      _field(
                        _price,
                        keyboard: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        validator: _amount,
                      ),
                      _field(
                        _threshold,
                        keyboard: TextInputType.number,
                        validator: (text) => _units(text, positive: false),
                      ),
                    ],
                  )
                else
                  _field('Name', length: 100),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.md),
                    child: Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.pop(context),
            child: const Text('Close'),
          ),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: Text(
              _busy
                  ? 'Saving…'
                  : _pending != null
                  ? 'Retry same request'
                  : _archive
                  ? 'Archive'
                  : _adjustment
                  ? 'Record adjustment'
                  : 'Save',
            ),
          ),
        ],
      ),
    );
  }
}
