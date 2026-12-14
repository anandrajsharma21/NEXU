import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/security/app_permission.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../../core/utils/india_business_time.dart';
import '../../workspace/presentation/providers/workspace_provider.dart';
import '../data/models/financial_account.dart';
import '../data/models/financial_transaction.dart';
import '../data/models/transaction_category.dart';
import '../domain/enums/transaction_status.dart';
import '../domain/enums/transaction_type.dart';
import '../domain/utils/money_utils.dart';
import 'providers/finance_provider.dart';
import 'widgets/finance_action_dialog.dart';

class FinanceScreen extends ConsumerWidget {
  const FinanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scope = ref.watch(financeScopeProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Finance')),
      body: SafeArea(
        child: scope == null
            ? const Center(child: Text('Finance access is required.'))
            : _FinanceWorkspace(key: ValueKey(scope), scope: scope),
      ),
    );
  }
}

class _PendingPostings extends ConsumerStatefulWidget {
  const _PendingPostings({required this.scope, required this.ids});
  final FinanceScope scope;
  final List<String> ids;

  @override
  ConsumerState<_PendingPostings> createState() => _PendingPostingsState();
}

class _PendingPostingsState extends ConsumerState<_PendingPostings> {
  bool _busy = false;

  Future<void> _resolve(String id) async {
    setState(() => _busy = true);
    try {
      final approved = await AppDialog.confirm(
        context,
        title: 'Check posting status?',
        message: 'An unposted attempt will be closed so it cannot post later.',
        confirmLabel: 'Check status',
      );
      if (!mounted ||
          !approved ||
          ref.read(financeScopeProvider) != widget.scope ||
          !ref.read(hasPermissionProvider(AppPermission.createTransaction))) {
        return;
      }
      final repository = ref.read(financeRepositoryProvider);
      final store = ref.read(financeAttemptStoreProvider(widget.scope));
      final recorded = await repository.resolveTransactionAttempt(
        organizationId: widget.scope.organizationId,
        transactionId: id,
      );
      await store.forget(id);
      if (!mounted) return;
      AppSnackbar.info(
        context,
        recorded
            ? 'Transaction already recorded. Check recent transactions.'
            : 'Unposted attempt closed. You can enter the transaction again.',
      );
      ref.invalidate(financeAttemptsProvider(widget.scope));
    } catch (_) {
      if (mounted) {
        AppSnackbar.error(context, 'Posting status unavailable. Try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Unconfirmed postings',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          for (final (index, id) in widget.ids.indexed)
            TextButton(
              onPressed: _busy ? null : () => _resolve(id),
              child: Text(
                widget.ids.length == 1
                    ? 'Check pending posting'
                    : 'Check pending posting ${index + 1}',
              ),
            ),
        ],
      ),
    );
  }
}

class _FinanceWorkspace extends ConsumerStatefulWidget {
  const _FinanceWorkspace({super.key, required this.scope});

  final FinanceScope scope;

  @override
  ConsumerState<_FinanceWorkspace> createState() => _FinanceWorkspaceState();
}

class _FinanceWorkspaceState extends ConsumerState<_FinanceWorkspace> {
  static const _pageSize = 50;
  static const _historyLimit = 500;
  int _loadedLimit = _pageSize;
  List<FinancialTransaction>? _previousPage;
  String _historySearch = '';
  TransactionType? _historyType;
  TransactionStatus? _historyStatus;
  FinanceScope get scope => widget.scope;

  Future<void> _open(
    BuildContext context,
    FinanceAction action, {
    List<FinancialAccount> accounts = const [],
    FinancialAccount? account,
    TransactionCategory? category,
    FinancialTransaction? transaction,
  }) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => FinanceActionDialog(
        scope: scope,
        action: action,
        accounts: accounts,
        account: account,
        category: category,
        transaction: transaction,
      ),
    );
    if (saved == true && context.mounted) {
      AppSnackbar.success(context, action.successMessage);
    }
  }

  Future<void> _manageCategories(BuildContext context) => showDialog<void>(
    context: context,
    builder: (dialog) => Consumer(
      builder: (context, ref, _) {
        final allowed =
            ref.watch(financeScopeProvider) == scope &&
            ref.watch(hasPermissionProvider(AppPermission.manageAccounts));
        final categories = transactionCategoriesProvider(scope);
        return AlertDialog(
          title: const Text('Finance categories'),
          scrollable: true,
          content: SizedBox(
            width: 460,
            child: allowed
                ? ref
                      .watch(categories)
                      .when(
                        loading: () => const LinearProgressIndicator(),
                        error: (_, _) => TextButton(
                          onPressed: () => ref.invalidate(categories),
                          child: const Text('Could not load categories. Retry'),
                        ),
                        data: (items) => items.isEmpty
                            ? const Text('No categories yet.')
                            : Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  for (final item in items)
                                    ListTile(
                                      contentPadding: EdgeInsets.zero,
                                      title: Text(item.name),
                                      subtitle: Text(
                                        '${item.type.isExpense ? 'Expense' : 'Income'}${item.isArchived ? ' · Archived' : ''}',
                                      ),
                                      trailing: !item.isSystem
                                          ? IconButton(
                                              tooltip:
                                                  '${item.isArchived ? 'Restore' : 'Archive'} ${item.name}',
                                              onPressed: () => _open(
                                                dialog,
                                                item.isArchived
                                                    ? FinanceAction
                                                          .restoreCategory
                                                    : FinanceAction
                                                          .archiveCategory,
                                                category: item,
                                              ),
                                              icon: Icon(
                                                item.isArchived
                                                    ? Icons.unarchive_outlined
                                                    : Icons.archive_outlined,
                                              ),
                                            )
                                          : null,
                                    ),
                                ],
                              ),
                      )
                : const Text('Category access is required.'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Close'),
            ),
            if (allowed)
              FilledButton(
                onPressed: () => _open(dialog, FinanceAction.addCategory),
                child: const Text('Add category'),
              ),
          ],
        );
      },
    ),
  );

  @override
  Widget build(BuildContext context) {
    final accounts = ref.watch(financialAccountsProvider(scope));
    final historyProvider = _loadedLimit == _pageSize
        ? financialTransactionsProvider(scope)
        : financialHistoryProvider((scope: scope, limit: _loadedLimit));
    final transactions = ref.watch(historyProvider);
    final history = transactions.asData == null && _previousPage != null
        ? AsyncData(_previousPage!)
        : transactions;
    final canManage = ref.watch(
      hasPermissionProvider(AppPermission.manageAccounts),
    );
    final canPost = ref.watch(
      hasPermissionProvider(AppPermission.createTransaction),
    );
    final attempts = canPost ? ref.watch(financeAttemptsProvider(scope)) : null;
    final canReverse = ref.watch(
      hasPermissionProvider(AppPermission.reverseTransaction),
    );
    final accountList = accounts.asData?.value ?? const <FinancialAccount>[];
    final active = accountList.where((account) => account.isActive).toList();
    final names = {for (final account in accountList) account.id: account.name};

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 950),
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const AppSectionHeader(
              title: 'Your financial workspace',
              subtitle: 'Manage accounts and transactions',
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                if (canManage)
                  AppButton(
                    label: 'Add account',
                    icon: Icons.add_rounded,
                    isFullWidth: false,
                    onPressed: () => _open(context, FinanceAction.addAccount),
                  ),
                if (canManage)
                  AppButton(
                    label: 'Set up categories',
                    type: AppButtonType.outlined,
                    isFullWidth: false,
                    onPressed: () =>
                        _open(context, FinanceAction.initializeCategories),
                  ),
                if (canManage)
                  AppButton(
                    label: 'Manage categories',
                    type: AppButtonType.outlined,
                    isFullWidth: false,
                    onPressed: () => _manageCategories(context),
                  ),
                if (attempts?.asData?.value.isEmpty == true &&
                    active.isNotEmpty)
                  AppButton(
                    label: 'Record transaction',
                    type: AppButtonType.outlined,
                    icon: Icons.swap_vert_rounded,
                    isFullWidth: false,
                    onPressed: () => _open(
                      context,
                      FinanceAction.postTransaction,
                      accounts: active,
                    ),
                  ),
              ],
            ),
            if (attempts != null)
              attempts.when(
                loading: () => const LinearProgressIndicator(),
                error: (_, _) => TextButton(
                  onPressed: () =>
                      ref.invalidate(financeAttemptsProvider(scope)),
                  child: const Text('Could not read pending postings. Retry'),
                ),
                data: (ids) => ids.isEmpty
                    ? const SizedBox.shrink()
                    : _PendingPostings(scope: scope, ids: ids),
              ),
            const SizedBox(height: 20),
            const AppSectionHeader(title: 'Accounts'),
            const SizedBox(height: 12),
            accounts.when(
              skipLoadingOnRefresh: false,
              loading: () => const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LinearProgressIndicator(
                    semanticsLabel: 'Connecting to finance',
                  ),
                  SizedBox(height: 8),
                  Text('Waiting for the server…'),
                ],
              ),
              error: (_, _) => AppErrorState(
                title: 'Accounts unavailable',
                onRetry: () => ref.invalidate(financialAccountsProvider(scope)),
              ),
              data: (items) {
                if (items.isEmpty) {
                  return const AppCard(
                    child: AppEmptyState(
                      icon: Icons.account_balance_wallet_outlined,
                      title: 'No accounts yet',
                      description: 'Your financial accounts will appear here.',
                    ),
                  );
                }
                final balances = <String, BigInt>{};
                for (final account in active) {
                  balances.update(
                    account.currency,
                    (total) => total + BigInt.from(account.currentBalanceMinor),
                    ifAbsent: () => BigInt.from(account.currentBalanceMinor),
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final entry in balances.entries)
                      AppMetricCard(
                        title: 'Net active balance',
                        icon: Icons.account_balance_wallet_outlined,
                        value:
                            entry.value.abs() <=
                                BigInt.from(MoneyUtils.maxMinorUnits)
                            ? MoneyUtils.format(
                                entry.value.toInt(),
                                currency: entry.key,
                              )
                            : '${entry.value} ${entry.key} minor units',
                      ),
                    for (final account in items)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(account.name),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              account.isArchived
                                  ? '${account.type.label} · Archived'
                                  : account.type.label,
                            ),
                            Text(account.formattedBalance),
                            if (account.isDefault && account.isActive)
                              const Text('Default account'),
                          ],
                        ),
                        trailing: canManage && account.isActive
                            ? PopupMenuButton<FinanceAction>(
                                tooltip: 'Actions for ${account.name}',
                                onSelected: (action) =>
                                    _open(context, action, account: account),
                                itemBuilder: (context) => [
                                  const PopupMenuItem(
                                    value: FinanceAction.renameAccount,
                                    child: Text('Rename account'),
                                  ),
                                  if (!account.isDefault)
                                    const PopupMenuItem(
                                      value: FinanceAction.setDefaultAccount,
                                      child: Text('Set as default'),
                                    ),
                                  if (account.currentBalanceMinor == 0)
                                    const PopupMenuItem(
                                      value: FinanceAction.archiveAccount,
                                      child: Text('Archive account'),
                                    ),
                                ],
                              )
                            : null,
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 24),
            AppSectionHeader(
              title: 'Recent transactions',
              subtitle:
                  'Search and filters apply to the transactions loaded here.',
            ),
            const SizedBox(height: 12),
            history.when(
              skipLoadingOnRefresh: false,
              loading: () => const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LinearProgressIndicator(
                    semanticsLabel: 'Connecting to finance',
                  ),
                  SizedBox(height: 8),
                  Text('Waiting for the server…'),
                ],
              ),
              error: (_, _) => AppErrorState(
                title: 'Transactions unavailable',
                onRetry: () => ref.invalidate(historyProvider),
              ),
              data: (items) {
                if (items.isEmpty) {
                  return const AppCard(
                    child: AppEmptyState(
                      icon: Icons.receipt_long_outlined,
                      title: 'No transactions recorded',
                      description: 'Recent activity will appear here.',
                    ),
                  );
                }
                final reversed = {
                  for (final item in items)
                    if (item.sourceModule == 'financeReversal') item.sourceId,
                };
                TransactionStatus statusOf(FinancialTransaction item) =>
                    reversed.contains(item.id)
                    ? TransactionStatus.reversed
                    : item.status;
                final visible = items.where((item) {
                  return (_historyType == null || item.type == _historyType) &&
                      (_historyStatus == null ||
                          statusOf(item) == _historyStatus) &&
                      (_historySearch.isEmpty ||
                          [
                            item.title,
                            item.description,
                            item.referenceNumber,
                            names[item.accountId],
                            names[item.destinationAccountId],
                          ].whereType<String>().any(
                            (value) =>
                                value.toLowerCase().contains(_historySearch),
                          ));
                }).toList();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      decoration: const InputDecoration(
                        labelText: 'Search transactions',
                        prefixIcon: Icon(Icons.search),
                      ),
                      textInputAction: TextInputAction.search,
                      onChanged: (value) => setState(
                        () => _historySearch = value.trim().toLowerCase(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    AppFormLayout(
                      children: [
                        DropdownButtonFormField<TransactionType?>(
                          initialValue: _historyType,
                          isExpanded: true,
                          decoration: const InputDecoration(labelText: 'Type'),
                          items: [
                            const DropdownMenuItem(
                              child: Text('All transaction types'),
                            ),
                            for (final type in TransactionType.values)
                              DropdownMenuItem(
                                value: type,
                                child: Text(type.label),
                              ),
                          ],
                          onChanged: (value) =>
                              setState(() => _historyType = value),
                        ),
                        DropdownButtonFormField<TransactionStatus?>(
                          initialValue: _historyStatus,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Status',
                          ),
                          items: [
                            const DropdownMenuItem(child: Text('All statuses')),
                            for (final status in TransactionStatus.values)
                              DropdownMenuItem(
                                value: status,
                                child: Text(status.label),
                              ),
                          ],
                          onChanged: (value) =>
                              setState(() => _historyStatus = value),
                        ),
                      ],
                    ),
                    if (visible.isEmpty)
                      const AppEmptyState(
                        icon: Icons.search_off,
                        title: 'No matching transactions',
                        description: 'Change the search or filters, or load older transactions when available.',
                      ),
                    for (final item in visible)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(item.title),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              [
                                item.type.label,
                                names[item.accountId] ?? 'Account',
                                if (item.destinationAccountId != null)
                                  names[item.destinationAccountId] ??
                                      'Destination',
                                DateFormat.yMMMd().format(
                                  IndiaBusinessTime.calendarTime(
                                    item.transactionDate,
                                  ),
                                ),
                                statusOf(item).label,
                              ].join(' · '),
                            ),
                            Text(item.formattedAmount),
                          ],
                        ),
                        trailing:
                            canReverse &&
                                !transactions.isLoading &&
                                !transactions.hasError &&
                                item.isCompleted &&
                                item.sourceModule == null &&
                                statusOf(item) != TransactionStatus.reversed
                            ? IconButton(
                                tooltip: 'Reverse ${item.title}',
                                onPressed: () => _open(
                                  context,
                                  FinanceAction.reverseTransaction,
                                  transaction: item,
                                ),
                                icon: const Icon(Icons.undo),
                              )
                            : null,
                      ),
                    if (transactions.isLoading && _previousPage != null)
                      const LinearProgressIndicator(
                        semanticsLabel: 'Loading older transactions',
                      )
                    else if (transactions.hasError && _previousPage != null)
                      TextButton(
                        onPressed: () => ref.invalidate(historyProvider),
                        child: const Text(
                          'Could not load older transactions. Retry',
                        ),
                      )
                    else if (items.length == _loadedLimit &&
                        _loadedLimit < _historyLimit)
                      TextButton(
                        onPressed: () => setState(() {
                          _previousPage = items;
                          _loadedLimit += _pageSize;
                        }),
                        child: const Text('Load older transactions'),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
