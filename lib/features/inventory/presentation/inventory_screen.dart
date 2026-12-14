import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/security/app_permission.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/india_business_time.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../finance/domain/utils/money_utils.dart';
import '../../workspace/presentation/providers/workspace_provider.dart';
import '../data/inventory_repository.dart';
import 'inventory_action_dialog.dart';
import 'inventory_provider.dart';
import 'warehouse_dialog.dart';

class InventoryScreen extends ConsumerWidget {
  const InventoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scope = ref.watch(inventoryScopeProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Inventory')),
      body: scope == null
          ? const Center(child: Text('Inventory access required.'))
          : _InventoryBody(key: ValueKey(scope), scope: scope),
    );
  }
}

enum _Section {
  products('Products'),
  categories('Categories'),
  movements('Movements');

  const _Section(this.label);
  final String label;
}

typedef _Record = Map<String, dynamic>;

class _InventoryBody extends ConsumerStatefulWidget {
  const _InventoryBody({super.key, required this.scope});
  final InventoryScope scope;

  @override
  ConsumerState<_InventoryBody> createState() => _InventoryBodyState();
}

class _InventoryBodyState extends ConsumerState<_InventoryBody> {
  static const _pageSize = 50;
  final _loadedLimits = <String, int>{};
  String _search = '';
  String _filter = 'Active';
  _Section _section = _Section.products;

  Future<void> _operation(
    String function,
    AppPermission permission,
    Map<String, Object?> payload, {
    _Record? record,
  }) async {
    if (!ref.read(hasPermissionProvider(permission))) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => InventoryActionDialog(
        scope: widget.scope,
        function: function,
        permission: permission,
        payload: payload,
        record: record,
      ),
    );
  }

  void _product(_Record? record) => _operation(
    record == null ? 'inventoryCreateProduct' : 'inventoryUpdateProduct',
    record == null ? AppPermission.createProduct : AppPermission.editProduct,
    {
      'productId':
          record?['id'] ??
          ref.read(inventoryRepositoryProvider).newId(widget.scope),
      if (record != null) 'expectedVersion': record['version'],
    },
    record: record,
  );

  void _category(_Record? record, {bool archive = false}) => _operation(
    'inventoryMutateCategory',
    archive
        ? AppPermission.deleteProduct
        : record == null
        ? AppPermission.createProduct
        : AppPermission.editProduct,
    {
      'categoryId':
          record?['id'] ??
          ref.read(inventoryRepositoryProvider).newId(widget.scope),
      'action': archive
          ? 'archive'
          : record == null
          ? 'create'
          : 'edit',
      if (record != null) 'expectedVersion': record['version'],
    },
    record: record,
  );

  bool _low(_Record product) =>
      (product['stockQuantity'] as int? ?? 0) <=
      (product['lowStockThreshold'] as int? ?? 0);

  BigInt _stockCost(BigInt total, _Record product) {
    var units = BigInt.from(product['stockQuantity'] as int);
    final warehouses = product['warehouseBalances'] as Map?;
    if (warehouses != null) {
      for (final quantity in warehouses.values.cast<int>()) {
        units += BigInt.from(quantity);
      }
    }
    return total + units * BigInt.from(product['purchasePriceMinor'] as int);
  }

  @override
  Widget build(BuildContext context) {
    bool granted(AppPermission permission) =>
        ref.watch(hasPermissionProvider(permission));
    final valuation = granted(AppPermission.viewInventoryValuation);
    final create = granted(AppPermission.createProduct);
    final edit = granted(AppPermission.editProduct);
    final archive = granted(AppPermission.deleteProduct);
    final adjust = granted(AppPermission.adjustStock);
    final section = !adjust && _section == _Section.movements
        ? _Section.products
        : _section;
    final collection = switch (section) {
      _Section.products => valuation ? 'products' : 'productCatalogue',
      _Section.categories => 'categories',
      _Section.movements => 'stock_movements',
    };
    final limit = _loadedLimits[collection] ?? _pageSize;
    final provider = inventoryBrowserProvider((
      scope: widget.scope,
      collection: collection,
      limit: limit + 1,
    ));
    final data = ref.watch(provider);
    Map<String, String> namesOf(String collection) {
      final values =
          ref
              .watch(
                inventoryItemsProvider((
                  scope: widget.scope,
                  collection: collection,
                )),
              )
              .asData
              ?.value ??
          [];
      return {
        for (final item in values)
          if (item['id'] is String && item['name'] is String)
            item['id'] as String: item['name'] as String,
      };
    }

    final categories = section == _Section.products
        ? namesOf('categories')
        : const <String, String>{};
    final products = section == _Section.movements
        ? namesOf('productCatalogue')
        : const <String, String>{};
    final canCreate =
        create &&
        (section == _Section.categories ||
            section == _Section.products && valuation);
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;

    return LayoutBuilder(
      builder: (context, constraints) {
        final table =
            constraints.maxWidth >=
            (valuation ? 820 : 700) * scale.clamp(1.0, 1.4);
        return AppPage(
          maxWidth: 1320,
          slivers: [
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const AppSectionHeader(
                    title: 'Stock overview',
                    subtitle: 'Browse products, categories and stock activity.',
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      for (final item in _Section.values)
                        if (item != _Section.movements || adjust)
                          ChoiceChip(
                            label: Text(item.label),
                            selected: section == item,
                            onSelected: (_) => setState(() {
                              _section = item;
                              _search = '';
                              _filter = 'Active';
                            }),
                          ),
                      if (canCreate)
                        FilledButton.icon(
                          icon: const Icon(Icons.add),
                          label: Text(
                            section == _Section.products
                                ? 'Add product'
                                : 'Add category',
                          ),
                          onPressed: section == _Section.products
                              ? () => _product(null)
                              : () => _category(null),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  TextField(
                    key: ValueKey(section),
                    decoration: InputDecoration(
                      labelText: switch (section) {
                        _Section.products => 'Search loaded products',
                        _Section.categories => 'Search loaded categories',
                        _Section.movements => 'Search loaded movements',
                      },
                      prefixIcon: const Icon(Icons.search),
                    ),
                    onChanged: (value) =>
                        setState(() => _search = value.trim().toLowerCase()),
                  ),
                  if (section != _Section.movements) ...[
                    const SizedBox(height: AppSpacing.md),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xs,
                      children: [
                        for (final option in [
                          'Active',
                          if (section == _Section.products) 'Low stock',
                          'Archived',
                          'All',
                        ])
                          ChoiceChip(
                            label: Text(option),
                            selected: _filter == option,
                            onSelected: (_) => setState(() => _filter = option),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                ],
              ),
            ),
            data.when(
              loading: () => const SliverToBoxAdapter(
                child: LinearProgressIndicator(
                  semanticsLabel: 'Loading inventory',
                ),
              ),
              error: (_, _) => SliverToBoxAdapter(
                child: AppErrorState(
                  title: 'Inventory unavailable',
                  onRetry: () => ref.invalidate(provider),
                ),
              ),
              data: (records) {
                final items = records.take(limit).toList();
                final active = items.where(
                  (item) => item['isArchived'] == false,
                );
                final visible = items.where((item) {
                  final fields = switch (section) {
                    _Section.products => [
                      item['name'],
                      item['sku'],
                      item['barcode'],
                      categories[item['categoryId']],
                    ],
                    _Section.categories => [item['name']],
                    _Section.movements => [
                      products[item['productId']],
                      item['productId'],
                      item['reason'],
                      _movementLabel(item),
                    ],
                  };
                  if (_search.isNotEmpty &&
                      !fields.whereType<String>().any(
                        (value) => value.toLowerCase().contains(_search),
                      )) {
                    return false;
                  }
                  if (section == _Section.movements || _filter == 'All') {
                    return true;
                  }
                  if (_filter == 'Archived') return item['isArchived'] == true;
                  return item['isArchived'] == false &&
                      (_filter != 'Low stock' || _low(item));
                }).toList();
                return SliverMainAxisGroup(
                  slivers: [
                    SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (section == _Section.products) ...[
                            AppBentoGrid(
                              children: [
                                _Summary(
                                  label: 'Active products',
                                  value: '${active.length}',
                                ),
                                _Summary(
                                  label: 'Low stock',
                                  value: '${active.where(_low).length}',
                                ),
                                if (valuation)
                                  _Summary(
                                    label: 'Loaded stock cost estimate',
                                    value: MoneyUtils.formatRupees(
                                      active.fold<BigInt>(
                                        BigInt.zero,
                                        _stockCost,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.lg),
                          ],
                          Text(
                            '${items.length} records loaded',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          if (table &&
                              section == _Section.products &&
                              visible.isNotEmpty)
                            _ProductTableRow(
                              cells: [
                                for (final label in [
                                  'Product',
                                  'SKU and barcode',
                                  'Default stock',
                                  'Selling price',
                                  if (valuation) 'Purchase price',
                                  'Actions',
                                ])
                                  Text(
                                    label,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelLarge,
                                  ),
                              ],
                              valuation: valuation,
                            ),
                          if (visible.isEmpty)
                            const AppEmptyState(
                              icon: Icons.inventory_2_outlined,
                              title: 'No matching records',
                              description: 'Change your search or filters, or load more records when available.',
                            ),
                        ],
                      ),
                    ),
                    SliverList.builder(
                      itemCount: visible.length,
                      itemBuilder: (context, index) {
                        final item = visible[index];
                        switch (section) {
                          case _Section.products:
                            final actions = <String, VoidCallback>{
                              if (edit && valuation)
                                'Edit': () => _product(item),
                              if (archive)
                                'Archive': () => _operation(
                                  'inventoryArchiveProduct',
                                  AppPermission.deleteProduct,
                                  {
                                    'productId': item['id'],
                                    'expectedVersion': item['version'],
                                  },
                                  record: item,
                                ),
                              if (adjust)
                                'Warehouse stock': () => showDialog<void>(
                                  context: context,
                                  barrierDismissible: false,
                                  builder: (_) => WarehouseDialog(
                                    scope: widget.scope,
                                    product: item['id'] as String,
                                    name: item['name'] as String,
                                  ),
                                ),
                              if (adjust)
                                for (final type in ['stockIn', 'stockOut'])
                                  (type == 'stockIn'
                                      ? 'Stock in'
                                      : 'Stock out'): () => _operation(
                                    'inventoryAdjustStock',
                                    AppPermission.adjustStock,
                                    {'productId': item['id'], 'type': type},
                                    record: item,
                                  ),
                            };
                            return _ProductRow(
                              item: item,
                              category: categories[item['categoryId']],
                              valuation: valuation,
                              table: table,
                              low: _low(item),
                              actions: item['isArchived'] == false
                                  ? actions
                                  : {},
                            );
                          case _Section.categories:
                            return AppDirectoryCard(
                              name: item['name'] as String,
                              details: [
                                item['isArchived'] == true
                                    ? 'Archived'
                                    : 'Active',
                              ],
                              onOpen: null,
                              onEdit: edit && item['isArchived'] == false
                                  ? () => _category(item)
                                  : null,
                              onArchive: archive && item['isArchived'] == false
                                  ? () => _category(item, archive: true)
                                  : null,
                            );
                          case _Section.movements:
                            return _MovementRow(
                              item: item,
                              product: products[item['productId']],
                            );
                        }
                      },
                    ),
                    if (records.length > limit)
                      SliverToBoxAdapter(
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton(
                            onPressed: () => setState(
                              () =>
                                  _loadedLimits[collection] = limit + _pageSize,
                            ),
                            child: const Text('Load more'),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        );
      },
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.label, required this.value});
  final String label, value;

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: AppSpacing.xs),
        Text(value, style: Theme.of(context).textTheme.headlineSmall),
      ],
    ),
  );
}

class _ProductRow extends StatelessWidget {
  const _ProductRow({
    required this.item,
    this.category,
    required this.valuation,
    required this.table,
    required this.low,
    required this.actions,
  });
  final _Record item;
  final String? category;
  final bool valuation, table, low;
  final Map<String, VoidCallback> actions;

  @override
  Widget build(BuildContext context) {
    final name = item['name'] as String;
    final status = item['isArchived'] == true
        ? 'Archived'
        : low
        ? 'Low stock'
        : null;
    final details = [?category, ?status];
    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(name, style: Theme.of(context).textTheme.titleMedium),
        if (details.isNotEmpty) Text(details.join(' · ')),
      ],
    );
    final sku = item['sku']?.toString() ?? '—';
    final barcode = item['barcode'] as String?;
    final stock = item['stockQuantity']?.toString() ?? '—';
    String price(String key) =>
        item[key] is int ? MoneyUtils.format(item[key] as int) : '—';
    final selling = price('sellingPriceMinor');
    final purchase = valuation ? price('purchasePriceMinor') : null;
    final menu = actions.isEmpty
        ? const SizedBox.shrink()
        : PopupMenuButton<VoidCallback>(
            tooltip: 'Actions for $name',
            onSelected: (action) => action(),
            itemBuilder: (_) => [
              for (final action in actions.entries)
                PopupMenuItem(value: action.value, child: Text(action.key)),
            ],
          );
    if (table) {
      return _ProductTableRow(
        valuation: valuation,
        cells: [
          title,
          Text([sku, ?barcode].join('\n')),
          Text(stock),
          Text(selling),
          if (purchase != null) Text(purchase),
          Align(alignment: AlignmentDirectional.centerStart, child: menu),
        ],
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: title),
                menu,
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text('SKU $sku'),
            if (barcode != null) Text('Barcode $barcode'),
            Text('Default stock $stock'),
            Text('Selling price $selling'),
            if (purchase != null) Text('Purchase price $purchase'),
          ],
        ),
      ),
    );
  }
}

class _ProductTableRow extends StatelessWidget {
  const _ProductTableRow({required this.cells, required this.valuation});
  final List<Widget> cells;
  final bool valuation;

  @override
  Widget build(BuildContext context) {
    final widths = [3, 3, 2, 2, if (valuation) 2, 1];
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (index, cell) in cells.indexed)
              Expanded(
                flex: widths[index],
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                  ),
                  child: cell,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

String _movementLabel(_Record item) => switch (item['type']) {
  'stockIn' => 'Stock in',
  'stockOut' => 'Stock out',
  'transfer' => 'Warehouse transfer',
  _ => 'Stock movement',
};

class _MovementRow extends StatelessWidget {
  const _MovementRow({required this.item, this.product});
  final _Record item;
  final String? product;

  @override
  Widget build(BuildContext context) {
    final created = item['createdAt'];
    final date = created is Timestamp
        ? created.toDate()
        : created is DateTime
        ? created
        : null;
    final dateLabel = date == null
        ? null
        : DateFormat.yMMMd().format(IndiaBusinessTime.calendarTime(date));
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              product ?? 'Product ${item['productId']}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.lg,
              runSpacing: AppSpacing.xs,
              children: [
                Text(_movementLabel(item)),
                Text('${item['quantity']} units'),
                if (dateLabel != null) Text(dateLabel),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text('Balance ${item['balanceBefore']} → ${item['balanceAfter']}'),
            if (item['destinationBalanceAfter'] case final int balance)
              Text('Destination balance $balance'),
            if (item['reason'] case final String reason) Text(reason),
          ],
        ),
      ),
    );
  }
}
