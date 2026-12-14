import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexu/core/security/app_permission.dart';
import 'package:nexu/core/theme/app_design_style.dart';
import 'package:nexu/core/theme/app_theme_engine.dart';
import 'package:nexu/features/inventory/data/inventory_repository.dart';
import 'package:nexu/features/inventory/presentation/inventory_action_dialog.dart';
import 'package:nexu/features/inventory/presentation/inventory_provider.dart';
import 'package:nexu/features/inventory/presentation/inventory_screen.dart';
import 'package:nexu/features/inventory/presentation/warehouse_dialog.dart';
import 'package:nexu/features/workspace/presentation/providers/workspace_provider.dart';

const _scope = (organizationId: 'test-workspace', userId: 'test-user');
const _name =
    'Extra long inventory product name used to verify narrow screens and desktop columns';
const _category =
    'Office and packaging supplies with an extra long category name';
const _warehouse =
    'Regional warehouse and dispatch office with a long location name';
const _product = <String, dynamic>{
  'id': 'p1',
  'name': _name,
  'sku': 'SKU-EXTRALONG-TEST-1234567890123456789012345678901234567890',
  'barcode': '0123456789012345678901234567890123456789012345678901234567890',
  'categoryId': 'c1',
  'version': 7,
  'lowStockThreshold': 10,
  'stockQuantity': 8,
  'isArchived': false,
  'sellingPriceMinor': 98765432109876,
  'purchasePriceMinor': 12345,
};
const _categories = <Map<String, dynamic>>[
  {'id': 'c1', 'name': _category, 'isArchived': false},
  {'id': 'c2', 'name': 'Archived private category', 'isArchived': true},
];
const _widths = [320, 360, 390, 600, 768, 1024, 1280, 1440, 1920];

class _Repository extends InventoryRepository {
  _Repository({this.rejectDuplicate = false});

  final bool rejectDuplicate;
  int _allocated = 0;
  final writes = <({String function, Map<String, Object?> payload})>[];

  @override
  String newId(InventoryScope scope) => 'new-${++_allocated}';

  @override
  Future<void> mutate(
    InventoryScope scope,
    String function,
    Map<String, Object?> payload,
  ) async {
    expect(scope, _scope);
    writes.add((function: function, payload: payload));
    if (rejectDuplicate && writes.length == 1) {
      throw FirebaseFunctionsException(
        code: 'already-exists',
        message: 'SKU already exists.',
      );
    }
  }
}

Widget _app({
  required Widget screen,
  required _Repository repository,
  required ValueNotifier<double> scale,
  bool valuation = true,
  bool manager = true,
  List<String>? reads,
}) => ProviderScope(
  overrides: [
    inventoryScopeProvider.overrideWithValue(_scope),
    inventoryRepositoryProvider.overrideWithValue(repository),
    hasPermissionProvider.overrideWith(
      (_, permission) => switch (permission) {
        AppPermission.viewInventoryValuation => valuation,
        AppPermission.adjustStock || AppPermission.transferStock => manager,
        _ => valuation,
      },
    ),
    inventoryBrowserProvider.overrideWith((_, key) {
      reads?.add(key.collection);
      return Stream.value(switch (key.collection) {
        'categories' => _categories,
        'stock_movements' => [
          {
            'productId': 'p1',
            'type': 'transfer',
            'quantity': 2,
            'balanceBefore': 10,
            'balanceAfter': 8,
            'destinationBalanceAfter': 9,
            'reason':
                'Moved to a new location with a long receiving department name',
            'createdAt': DateTime.utc(2026, 12, 13),
          },
        ],
        // Include the private value in the fake catalogue to check render gating.
        _ => [_product],
      });
    }),
    inventoryItemsProvider.overrideWith(
      (_, key) => Stream.value(
        key.collection == 'categories' ? _categories : [_product],
      ),
    ),
    warehouseBalancesProvider.overrideWith(
      (_, key) async => [
        {'id': 'default', 'name': 'Default', 'quantity': 8},
        {'id': 'west', 'name': _warehouse, 'quantity': 12345678901234},
      ],
    ),
  ],
  child: MaterialApp(
    theme: AppThemeEngine.light(AppDesignStyle.luxury),
    darkTheme: AppThemeEngine.dark(AppDesignStyle.luxury),
    builder: (context, child) => ValueListenableBuilder(
      valueListenable: scale,
      builder: (context, textScale, _) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
    ),
    home: screen,
  ),
);

Future<void> _atEverySize(
  WidgetTester tester,
  ValueNotifier<double> scale,
  Future<void> Function() check,
) async {
  for (final brightness in Brightness.values) {
    tester.platformDispatcher.platformBrightnessTestValue = brightness;
    for (final textScale in [1.0, 1.5, 2.0]) {
      scale.value = textScale;
      for (final width in _widths) {
        tester.view.physicalSize = Size(width.toDouble(), 640);
        await tester.pumpAndSettle();
        await check();
        expect(
          tester.takeException(),
          isNull,
          reason: '$brightness $textScale $width',
        );
      }
    }
  }
}

void _prepare(WidgetTester tester, ValueNotifier<double> scale) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(320, 640);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetViewInsets);
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
  addTearDown(scale.dispose);
}

void main() {
  testWidgets('products, categories and movements adapt at every width', (
    tester,
  ) async {
    final scale = ValueNotifier(1.0);
    _prepare(tester, scale);
    await tester.pumpWidget(
      _app(
        screen: const InventoryScreen(),
        repository: _Repository(),
        scale: scale,
      ),
    );
    await tester.pumpAndSettle();
    for (final (tab, label) in [
      ('Products', 'Search loaded products'),
      ('Categories', 'Search loaded categories'),
      ('Movements', 'Search loaded movements'),
    ]) {
      await tester.tap(find.widgetWithText(ChoiceChip, tab).hitTestable());
      await tester.pumpAndSettle();
      await _atEverySize(tester, scale, () async {
        final scroll = find
            .descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            )
            .first;
        tester.state<ScrollableState>(scroll).position.jumpTo(0);
        await tester.pumpAndSettle();
        final searchField = find.widgetWithText(TextField, label).hitTestable();
        await tester.scrollUntilVisible(searchField, 100, scrollable: scroll);
        await tester.pumpAndSettle();
        expect(searchField, findsOneWidget);
        final item = find
            .text(tab == 'Categories' ? _category : _name)
            .hitTestable();
        await tester.scrollUntilVisible(item, 100, scrollable: scroll);
        await tester.pumpAndSettle();
        expect(item, findsOneWidget);
        tester.state<ScrollableState>(scroll).position.jumpTo(0);
        await tester.pumpAndSettle();
      });
    }
    await tester.tap(find.widgetWithText(ChoiceChip, 'Products'));
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(1280, 800);
    scale.value = 1.0;
    await tester.pumpAndSettle();
    expect(find.text('SKU and barcode'), findsOneWidget);
    final search = find.widgetWithText(TextField, 'Search loaded products');
    await tester.enterText(search, 'not a matching SKU');
    await tester.pumpAndSettle();
    expect(find.text('No matching records'), findsOneWidget);
    await tester.enterText(search, 'SKU-EXTRALONG');
    await tester.pumpAndSettle();
    expect(find.text(_name), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('catalogue hides restricted valuation and product management', (
    tester,
  ) async {
    final scale = ValueNotifier(2.0);
    final reads = <String>[];
    _prepare(tester, scale);
    await tester.pumpWidget(
      _app(
        screen: const InventoryScreen(),
        repository: _Repository(),
        scale: scale,
        valuation: false,
        manager: false,
        reads: reads,
      ),
    );
    await tester.pumpAndSettle();
    expect(reads, ['productCatalogue']);
    expect(find.text('Add product'), findsNothing);
    expect(find.text('Movements'), findsNothing);
    expect(find.text('Loaded stock cost estimate'), findsNothing);
    final page = find.byType(CustomScrollView);
    final scroll = find
        .descendant(of: page, matching: find.byType(Scrollable))
        .first;
    await tester.scrollUntilVisible(
      find.text(_name).hitTestable(),
      120,
      scrollable: scroll,
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Purchase price'), findsNothing);
    expect(find.textContaining('₹123.45'), findsNothing);
    expect(find.byTooltip('Actions for $_name'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final (title, function, permission, payload, record, submit) in [
    (
      'Add product',
      'inventoryCreateProduct',
      AppPermission.createProduct,
      <String, Object?>{'productId': 'new'},
      null,
      'Save',
    ),
    (
      'Edit product',
      'inventoryUpdateProduct',
      AppPermission.editProduct,
      <String, Object?>{'productId': 'p1', 'expectedVersion': 7},
      _product,
      'Save',
    ),
    (
      'Archive product',
      'inventoryArchiveProduct',
      AppPermission.deleteProduct,
      <String, Object?>{'productId': 'p1', 'expectedVersion': 7},
      _product,
      'Archive',
    ),
    (
      'Stock in',
      'inventoryAdjustStock',
      AppPermission.adjustStock,
      <String, Object?>{'productId': 'p1', 'type': 'stockIn'},
      _product,
      'Record adjustment',
    ),
    (
      'Stock out',
      'inventoryAdjustStock',
      AppPermission.adjustStock,
      <String, Object?>{'productId': 'p1', 'type': 'stockOut'},
      _product,
      'Record adjustment',
    ),
    (
      'Add category',
      'inventoryMutateCategory',
      AppPermission.createProduct,
      <String, Object?>{'action': 'create'},
      null,
      'Save',
    ),
    (
      'Edit category',
      'inventoryMutateCategory',
      AppPermission.editProduct,
      <String, Object?>{'action': 'edit'},
      _categories.first,
      'Save',
    ),
    (
      'Archive category',
      'inventoryMutateCategory',
      AppPermission.deleteProduct,
      <String, Object?>{'action': 'archive'},
      _categories.first,
      'Archive',
    ),
  ]) {
    testWidgets('$title keeps both dialog actions reachable', (tester) async {
      final scale = ValueNotifier(1.0);
      _prepare(tester, scale);
      await tester.pumpWidget(
        _app(
          repository: _Repository(),
          scale: scale,
          screen: Scaffold(
            body: InventoryActionDialog(
              scope: _scope,
              function: function,
              permission: permission,
              payload: payload,
              record: record,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _atEverySize(tester, scale, () async {
        expect(
          find.widgetWithText(FilledButton, submit).hitTestable(),
          findsOneWidget,
        );
        expect(
          find.widgetWithText(TextButton, 'Close').hitTestable(),
          findsOneWidget,
        );
      });
      if (function == 'inventoryCreateProduct') {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.viewInsets = const FakeViewPadding(bottom: 260);
        await tester.pumpAndSettle();
        expect(
          find.widgetWithText(FilledButton, 'Save').hitTestable(),
          findsOneWidget,
        );
        expect(
          find.widgetWithText(TextButton, 'Close').hitTestable(),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      }
    });
  }

  testWidgets('warehouse balance, create and transfer actions stay reachable', (
    tester,
  ) async {
    final scale = ValueNotifier(1.0);
    _prepare(tester, scale);
    await tester.pumpWidget(
      _app(
        repository: _Repository(),
        scale: scale,
        screen: const Scaffold(
          body: WarehouseDialog(scope: _scope, product: 'p1', name: _name),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final (tab, submit) in [
      ('Balances', null),
      ('Add warehouse', 'Save warehouse'),
      ('Transfer', 'Transfer stock'),
    ]) {
      final scroll = find.byType(Scrollable).first;
      tester.state<ScrollableState>(scroll).position.jumpTo(0);
      await tester.pumpAndSettle();
      final choice = find.widgetWithText(ChoiceChip, tab);
      await tester.ensureVisible(choice);
      await tester.pumpAndSettle();
      await tester.tap(choice.hitTestable());
      await tester.pumpAndSettle();
      await _atEverySize(tester, scale, () async {
        expect(
          find.widgetWithText(TextButton, 'Close').hitTestable(),
          findsOneWidget,
        );
        if (submit != null) {
          expect(
            find.widgetWithText(FilledButton, submit).hitTestable(),
            findsOneWidget,
          );
        }
      });
    }
  });

  testWidgets(
    'product selector submits the authorized category ID and INR minor units',
    (tester) async {
      final scale = ValueNotifier(1.5);
      final repository = _Repository(rejectDuplicate: true);
      _prepare(tester, scale);
      tester.view.physicalSize = const Size(320, 640);
      await tester.pumpWidget(
        _app(
          repository: repository,
          scale: scale,
          screen: const Scaffold(
            body: InventoryActionDialog(
              scope: _scope,
              function: 'inventoryCreateProduct',
              permission: AppPermission.createProduct,
              payload: {'productId': 'new'},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final (label, value) in [
        ('Name', 'New product'),
        ('SKU', 'NEW-SKU'),
        ('Purchase price (₹)', '10.25'),
      ]) {
        final field = find.widgetWithText(TextFormField, label);
        await tester.ensureVisible(field);
        await tester.enterText(field, value);
      }
      expect(find.text('Category ID'), findsNothing);
      final category = find.widgetWithText(
        DropdownButtonFormField<String?>,
        'Category',
      );
      await tester.ensureVisible(category);
      await tester.pumpAndSettle();
      await tester.tap(category);
      await tester.pumpAndSettle();
      expect(find.text('Archived private category'), findsNothing);
      final categoryOption = find.text(_category).hitTestable().last;
      expect(tester.widget<Text>(categoryOption).overflow, isNull);
      expect(tester.getSize(categoryOption).height, greaterThan(36));
      await tester.tap(categoryOption);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();
      expect(find.text('SKU already exists.'), findsOneWidget);
      final sku = find.widgetWithText(TextFormField, 'SKU');
      expect(tester.widget<TextFormField>(sku).enabled, isTrue);
      await tester.ensureVisible(sku);
      await tester.enterText(sku, 'UPDATED-SKU');
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();
      expect(repository.writes, hasLength(2));
      expect(
        repository.writes.first.payload['requestId'],
        isNot(repository.writes.last.payload['requestId']),
      );
      final product = repository.writes.last.payload['product'] as Map;
      expect(product['categoryId'], 'c1');
      expect(product['purchasePriceMinor'], 1025);
      expect(product['sku'], 'UPDATED-SKU');
    },
  );
}
