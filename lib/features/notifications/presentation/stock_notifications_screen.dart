import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../inventory/data/inventory_repository.dart';
import '../../inventory/presentation/inventory_provider.dart';
import '../data/notice_preferences.dart';
import '../domain/stock_notice.dart';

class StockNotificationsScreen extends ConsumerWidget {
  const StockNotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scope = ref.watch(inventoryScopeProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Stock alerts')),
      body: scope == null
          ? const SingleChildScrollView(
              child: AppEmptyState(
                icon: Icons.lock_outline,
                title: 'Inventory access required',
                description: 'Stock alerts are available to members who can view inventory.',
              ),
            )
          : _StockInbox(key: ValueKey(scope), scope: scope),
    );
  }
}

class _StockInbox extends ConsumerStatefulWidget {
  const _StockInbox({super.key, required this.scope});

  final InventoryScope scope;

  @override
  ConsumerState<_StockInbox> createState() => _StockInboxState();
}

class _StockInboxState extends ConsumerState<_StockInbox> {
  static const _pageSize = 50;
  late final _preferences = NoticePreferences(widget.scope);
  late Future<Map<String, String>> _read = _preferences.load();
  int _limit = _pageSize;
  bool _saving = false;

  Future<void> _markRead(List<StockNotice> notices) async {
    if (_saving || ref.read(inventoryScopeProvider) != widget.scope) return;
    setState(() => _saving = true);
    try {
      final read = await _preferences.markRead(notices);
      if (mounted) setState(() => _read = Future.value(read));
    } catch (_) {
      if (mounted) {
        AppSnackbar.error(context, 'Could not update your read alerts.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final source = inventoryBrowserProvider((
      scope: widget.scope,
      collection: 'productCatalogue',
      limit: _limit + 1,
    ));
    return ref
        .watch(source)
        .when(
          loading: () => const Center(
            child: CircularProgressIndicator(
              semanticsLabel: 'Loading stock alerts',
            ),
          ),
          error: (_, _) => SingleChildScrollView(
            child: AppErrorState(
              title: 'Could not load stock alerts',
              onRetry: () => ref.invalidate(source),
            ),
          ),
          data: (records) {
            final more = records.length > _limit;
            final notices =
                records
                    .take(_limit)
                    .map(StockNotice.fromCatalogue)
                    .whereType<StockNotice>()
                    .toList()
                  ..sort((a, b) {
                    final stockOrder = a.quantity.compareTo(b.quantity);
                    return stockOrder != 0
                        ? stockOrder
                        : a.name.compareTo(b.name);
                  });
            return FutureBuilder<Map<String, String>>(
              future: _read,
              builder: (context, snapshot) {
                final read = snapshot.data;
                final unread = [
                  for (final notice in notices)
                    if (read?[notice.id] != notice.revision) notice,
                ];
                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        if (notices.isEmpty)
                          AppEmptyState(
                            icon: Icons.notifications_none,
                            title: 'No stock alerts',
                            description: more
                                ? 'No products in this batch are low. Load more to check the rest.'
                                : 'There are no alerts in the loaded catalogue.',
                          )
                        else ...[
                          const Text(
                            'Stock levels are for the default warehouse.',
                          ),
                          if (snapshot.hasError)
                            TextButton(
                              onPressed: () =>
                                  setState(() => _read = _preferences.load()),
                              child: const Text('Retry loading read alerts'),
                            ),
                          if (read != null && unread.isNotEmpty)
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: TextButton(
                                onPressed: _saving
                                    ? null
                                    : () => _markRead(unread),
                                child: const Text('Mark loaded alerts as read'),
                              ),
                            ),
                          for (final notice in notices)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: AppCard(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      notice.name,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${notice.outOfStock ? "Out of stock" : "Low stock"} · '
                                      '${notice.quantity} on hand · Alert at ${notice.threshold}',
                                    ),
                                    Wrap(
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      spacing: 8,
                                      children: [
                                        TextButton(
                                          onPressed: () =>
                                              context.go(AppRoutes.stock),
                                          child: const Text('Open Stock'),
                                        ),
                                        if (read != null)
                                          if (read[notice.id] ==
                                              notice.revision)
                                            const Tooltip(
                                              message: 'Read',
                                              child: Icon(Icons.done),
                                            )
                                          else
                                            IconButton(
                                              tooltip: 'Mark as read',
                                              onPressed: _saving
                                                  ? null
                                                  : () => _markRead([notice]),
                                              icon: const Icon(
                                                Icons.mark_email_read_outlined,
                                              ),
                                            ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                        if (more)
                          TextButton(
                            onPressed: () =>
                                setState(() => _limit += _pageSize),
                            child: const Text('Check more products'),
                          ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        );
  }
}
