import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/security/app_permission.dart';
import '../../../core/services/firebase_callable_client.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../workspace/presentation/providers/workspace_provider.dart';
import '../data/inventory_repository.dart';
import '../domain/utils/stock_balance_engine.dart';
import 'inventory_provider.dart';

final warehouseBalancesProvider = FutureProvider.autoDispose
    .family<List<Map>, ({InventoryScope scope, String product})>((
      ref,
      key,
    ) async {
      if (ref.watch(inventoryScopeProvider) != key.scope ||
          !ref.watch(hasPermissionProvider(AppPermission.adjustStock))) {
        throw StateError('Workspace changed.');
      }
      final result = await FirebaseCallableClient().call('warehouseBalances', {
        'organizationId': key.scope.organizationId,
        'productId': key.product,
      });
      return (result as List).cast<Map>();
    });

class WarehouseDialog extends ConsumerStatefulWidget {
  const WarehouseDialog({
    super.key,
    required this.scope,
    required this.product,
    required this.name,
  });
  final InventoryScope scope;
  final String product, name;
  @override
  ConsumerState<WarehouseDialog> createState() => _WarehouseDialogState();
}

class _WarehouseDialogState extends ConsumerState<WarehouseDialog> {
  final _form = GlobalKey<FormState>();
  String from = 'default', quantity = '', name = '', message = '';
  String? to;
  Map<String, Object?>? pending;
  bool busy = false;
  _WarehouseView view = _WarehouseView.balances;

  Future<void> submit(bool creating) async {
    if (busy ||
        ref.read(inventoryScopeProvider) != widget.scope ||
        !ref.read(hasPermissionProvider(AppPermission.adjustStock)) ||
        (!creating &&
            !ref.read(hasPermissionProvider(AppPermission.transferStock)))) {
      return;
    }
    if (pending == null && !_form.currentState!.validate()) return;
    final repository = ref.read(inventoryRepositoryProvider);
    final units = int.tryParse(quantity);
    setState(() => busy = true);
    try {
      if (creating) {
        await repository.mutate(widget.scope, 'warehouseCreate', {
          'name': name.trim(),
        });
      } else {
        pending ??= {
          'productId': widget.product,
          'from': from,
          'to': to,
          'quantity': units,
          'requestId': repository.newId(widget.scope),
        };
        await repository.mutate(widget.scope, 'warehouseTransfer', pending!);
        pending = null;
      }
      if (mounted) {
        ref.invalidate(
          warehouseBalancesProvider((
            scope: widget.scope,
            product: widget.product,
          )),
        );
        setState(() {
          name = '';
          quantity = '';
          to = null;
          view = _WarehouseView.balances;
          message = creating ? 'Warehouse saved.' : 'Transfer recorded.';
        });
      }
    } catch (error) {
      if (error is FirebaseFunctionsException &&
          [
            'invalid-argument',
            'failed-precondition',
            'permission-denied',
          ].contains(error.code)) {
        pending = null;
      }
      if (mounted) {
        setState(
          () => message = pending == null
              ? 'Check warehouse details and stock.'
              : 'Transfer unconfirmed. Retry the same transfer.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final key = (scope: widget.scope, product: widget.product);
    final locked = busy || pending != null;
    final canView =
        ref.watch(inventoryScopeProvider) == widget.scope &&
        ref.watch(hasPermissionProvider(AppPermission.adjustStock));
    final canTransfer =
        canView &&
        ref.watch(hasPermissionProvider(AppPermission.transferStock));
    final activeView = !canTransfer && view == _WarehouseView.transfer
        ? _WarehouseView.balances
        : view;
    return PopScope(
      canPop: !busy,
      child: AppFormDialog(
        title: 'Warehouse stock',
        content: SizedBox(
          width: 680,
          child: !canView
              ? const Text('Warehouse access changed.')
              : ref
                    .watch(warehouseBalancesProvider(key))
                    .when(
                      loading: () => const LinearProgressIndicator(
                        semanticsLabel: 'Loading warehouse balances',
                      ),
                      error: (_, _) => TextButton(
                        onPressed: () =>
                            ref.invalidate(warehouseBalancesProvider(key)),
                        child: const Text('Locations unavailable. Retry'),
                      ),
                      data: (items) {
                        Widget location(
                          String label,
                          String? selected,
                          ValueChanged<String?> change,
                        ) => DropdownButtonFormField<String>(
                          isExpanded: true,
                          itemHeight: null,
                          initialValue:
                              items.any((item) => item['id'] == selected)
                              ? selected
                              : null,
                          decoration: InputDecoration(labelText: label),
                          selectedItemBuilder: (_) => [
                            for (final item in items)
                              Tooltip(
                                message:
                                    "${item['name']} · ${item['quantity']} units",
                                child: Text(
                                  "${item['name']} · ${item['quantity']} units",
                                  overflow: TextOverflow.ellipsis,
                                  maxLines: 1,
                                ),
                              ),
                          ],
                          items: [
                            for (final item in items)
                              DropdownMenuItem(
                                value: item['id'] as String,
                                child: Text(
                                  "${item['name']} · ${item['quantity']} units",
                                ),
                              ),
                          ],
                          onChanged: locked ? null : change,
                          validator: (id) => id == null
                              ? 'Select a warehouse.'
                              : label == 'To warehouse' && id == from
                              ? 'Choose a different destination.'
                              : null,
                        );
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              widget.name,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Wrap(
                              spacing: AppSpacing.sm,
                              runSpacing: AppSpacing.xs,
                              children: [
                                for (final option in _WarehouseView.values)
                                  if (option != _WarehouseView.transfer ||
                                      canTransfer)
                                    ChoiceChip(
                                      label: Text(option.label),
                                      selected: activeView == option,
                                      onSelected: locked
                                          ? null
                                          : (_) => setState(() {
                                              view = option;
                                              message = '';
                                            }),
                                    ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.md),
                            if (activeView == _WarehouseView.balances)
                              for (final item in items)
                                Padding(
                                  padding: const EdgeInsets.only(
                                    bottom: AppSpacing.sm,
                                  ),
                                  child: AppCard(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item['name'] as String,
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleSmall,
                                        ),
                                        Text("${item['quantity']} units"),
                                      ],
                                    ),
                                  ),
                                )
                            else
                              Form(
                                key: _form,
                                child: activeView == _WarehouseView.create
                                    ? TextFormField(
                                        initialValue: name,
                                        enabled: !locked,
                                        maxLength: 100,
                                        decoration: const InputDecoration(
                                          labelText: 'Warehouse name',
                                        ),
                                        onChanged: (value) => name = value,
                                        validator: (value) {
                                          final text = value?.trim() ?? '';
                                          if (text.isEmpty) {
                                            return 'Enter a warehouse name.';
                                          }
                                          if (text.toLowerCase() == 'default') {
                                            return 'Choose a different warehouse name.';
                                          }
                                          return null;
                                        },
                                      )
                                    : AppFormLayout(
                                        children: [
                                          location(
                                            'From warehouse',
                                            from,
                                            (value) => setState(
                                              () => from = value ?? 'default',
                                            ),
                                          ),
                                          location(
                                            'To warehouse',
                                            to,
                                            (value) =>
                                                setState(() => to = value),
                                          ),
                                          TextFormField(
                                            initialValue: quantity,
                                            enabled: !locked,
                                            keyboardType: TextInputType.number,
                                            decoration: const InputDecoration(
                                              labelText: 'Quantity',
                                            ),
                                            onChanged: (value) =>
                                                quantity = value,
                                            validator: (value) {
                                              final units = int.tryParse(
                                                value ?? '',
                                              );
                                              if (units == null ||
                                                  units <= 0 ||
                                                  units >
                                                      StockBalanceEngine
                                                          .maxQuantity) {
                                                return 'Enter a positive whole quantity.';
                                              }
                                              return null;
                                            },
                                          ),
                                        ],
                                      ),
                              ),
                            if (message.isNotEmpty) Text(message),
                          ],
                        );
                      },
                    ),
        ),
        actions: [
          TextButton(
            onPressed: busy ? null : () => Navigator.pop(context),
            child: const Text('Close'),
          ),
          if (canView && activeView != _WarehouseView.balances)
            FilledButton(
              onPressed:
                  busy || !ref.watch(warehouseBalancesProvider(key)).hasValue
                  ? null
                  : () => submit(activeView == _WarehouseView.create),
              child: Text(
                activeView == _WarehouseView.create
                    ? 'Save warehouse'
                    : pending == null
                    ? 'Transfer stock'
                    : 'Retry same transfer',
              ),
            ),
        ],
      ),
    );
  }
}

enum _WarehouseView {
  balances('Balances'),
  create('Add warehouse'),
  transfer('Transfer');

  const _WarehouseView(this.label);
  final String label;
}
