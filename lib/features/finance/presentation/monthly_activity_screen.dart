import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/firebase_callable_client.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/india_business_time.dart';
import '../../../core/widgets/app_widgets.dart';
import '../domain/enums/transaction_type.dart';
import '../domain/utils/money_utils.dart';
import 'providers/finance_provider.dart';

final monthlyFinanceClientProvider = Provider((_) => FirebaseCallableClient());

final outstandingBalancesProvider = FutureProvider.autoDispose
    .family<Map<String, int>, FinanceScope>((ref, scope) async {
      if (ref.watch(financeScopeProvider) != scope) {
        throw StateError('Finance access required.');
      }
      final result = await ref.watch(monthlyFinanceClientProvider).call(
        'financeOutstandingBalances',
        {
          'organizationId': scope.organizationId,
          'includeLedgerReconciliation': true,
        },
      ) as Map;
      return {
        for (final key in [
          'receivablesMinor',
          'payablesMinor',
          'supplierRefundsDueMinor',
        ])
          key: (result[key] as num).toInt(),
        for (final key in [
          'ledgerReceivablesMinor',
          'ledgerPayablesMinor',
          'receivablesDifferenceMinor',
          'payablesDifferenceMinor',
        ])
          if (result[key] case final num amount) key: amount.toInt(),
      };
    });

typedef _Month = ({FinanceScope scope, int year, int month});
typedef _CategoryMonth = ({_Month period, String category});

final categoryExpenseBudgetProvider = FutureProvider.autoDispose
    .family<Map<String, int>, _CategoryMonth>((ref, key) async {
      final period = key.period;
      if (ref.watch(financeScopeProvider) != period.scope) {
        throw StateError('Finance access required.');
      }
      final data = await ref.watch(monthlyFinanceClientProvider).call(
        'financeMonthlyActivity',
        {
          'organizationId': period.scope.organizationId,
          'year': period.year,
          'month': period.month,
          'categoryId': key.category,
        },
      ) as Map;
      return {
        'expense': (data['expense'] as num).toInt(),
        if (data['budgetMinor'] case final num amount)
          'budgetMinor': amount.toInt(),
        if (data['budgetRevision'] case final num revision)
          'budgetRevision': revision.toInt(),
      };
    });

final monthlyActivityProvider = FutureProvider.autoDispose
    .family<Map<String, int>, ({FinanceScope scope, int year, int month})>((
      ref,
      key,
    ) async {
      if (ref.watch(financeScopeProvider) != key.scope) {
        throw StateError('Finance access required.');
      }
      final data = await FirebaseCallableClient().call(
        'financeMonthlyActivity',
        {
          'organizationId': key.scope.organizationId,
          'year': key.year,
          'month': key.month,
        },
      ) as Map;
      return {
        for (final type in ['income', 'expense', 'transfer'])
          type: (data[type] as num).toInt(),
        if (data['budgetMinor'] is num)
          'budgetMinor': (data['budgetMinor'] as num).toInt(),
        if (data['budgetRevision'] is num)
          'budgetRevision': (data['budgetRevision'] as num).toInt(),
      };
    });

class MonthlyActivityScreen extends ConsumerStatefulWidget {
  const MonthlyActivityScreen({super.key});
  @override
  ConsumerState<MonthlyActivityScreen> createState() => _MonthlyActivityState();
}

class _MonthlyActivityState extends ConsumerState<MonthlyActivityScreen> {
  DateTime month = IndiaBusinessTime.calendarTime(DateTime.now());
  bool saving = false;

  Map<String, int> reportRows(Map<String, int> values) => {
    'Income': values['income']!,
    'Expenses': values['expense']!,
    if (values['budgetMinor'] case final int budget) 'Expense budget': budget,
    if (values['budgetMinor'] case final int budget)
      'Budget remaining': budget - values['expense']!,
    'Net movement': values['income']! - values['expense']!,
    'Transfers between accounts': values['transfer']!,
  };

  Future<void> copyReport(FinanceScope scope, Map<String, int> rows) async {
    if (ref.read(financeScopeProvider) != scope) return;
    final period = '${month.year}-${month.month.toString().padLeft(2, '0')}';
    final csv = [
      'Period,Timezone,Metric,Currency,Amount (paise)',
      for (final row in rows.entries)
        '$period,Asia/Kolkata,${row.key},INR,${row.value}',
    ].join('\r\n');
    String message;
    try {
      await Clipboard.setData(ClipboardData(text: csv));
      message = 'Monthly report copied as CSV.';
    } catch (_) {
      message = 'Could not copy the monthly report.';
    }
    if (mounted && ref.read(financeScopeProvider) == scope) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> editBudget(
    _Month key,
    Map<String, int> report, {
    String? category,
    String? categoryName,
  }) async {
    if (saving) return;
    final scope = key.scope;
    final form = GlobalKey<FormState>();
    final current = report['budgetMinor'];
    int? amount;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialog) => AppFormDialog(
        title: categoryName == null
            ? 'Monthly expense budget'
            : 'Budget for $categoryName',
        content: Form(
          key: form,
          child: TextFormField(
            autofocus: true,
            initialValue: current == null
                ? null
                : MoneyUtils.rupeeInput(current),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Planned spending (INR)',
            ),
            validator: (value) {
              try {
                amount = MoneyUtils.fromMajorUnits(value ?? '');
                if (amount! >= 0) return null;
              } on FormatException {
                amount = null;
              }
              return 'Enter a non-negative amount with up to two decimal places.';
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(dialog, true);
            },
            child: const Text('Save budget'),
          ),
        ],
      ),
    );
    if (!mounted ||
        accepted != true ||
        ref.read(financeScopeProvider) != scope) {
      return;
    }
    setState(() => saving = true);
    try {
      await ref.read(monthlyFinanceClientProvider).call(
        'financeSetExpenseBudget',
        {
          'organizationId': scope.organizationId,
          'year': key.year,
          'month': key.month,
          'amountMinor': amount,
          'revision': report['budgetRevision'] ?? 0,
          'categoryId': ?category,
        },
      );
    } catch (_) {
      if (mounted && ref.read(financeScopeProvider) == scope) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not confirm the change. Check the refreshed budget.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        if (category == null) {
          ref.invalidate(monthlyActivityProvider(key));
        } else {
          ref.invalidate(
            categoryExpenseBudgetProvider((period: key, category: category)),
          );
        }
        setState(() => saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scope = ref.watch(financeScopeProvider);
    if (scope == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Reports')),
        body: const Center(child: Text('Finance access required.')),
      );
    }
    final key = (scope: scope, year: month.year, month: month.month);
    final provider = monthlyActivityProvider(key);
    return Scaffold(
      appBar: AppBar(title: const Text('Financial activity')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          ExpansionTile(
            key: ValueKey(('outstanding', scope)),
            title: const Text('Outstanding balances'),
            subtitle: const Text('Current sales and purchase balances'),
            children: [_OutstandingBalances(scope: scope)],
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              IconButton(
                tooltip: 'Previous month',
                icon: const Icon(Icons.chevron_left),
                onPressed: () => setState(
                  () => month = DateTime.utc(month.year, month.month - 1),
                ),
              ),
              Text(MaterialLocalizations.of(context).formatMonthYear(month)),
              IconButton(
                tooltip: 'Next month',
                icon: const Icon(Icons.chevron_right),
                onPressed: () => setState(
                  () => month = DateTime.utc(month.year, month.month + 1),
                ),
              ),
              IconButton(
                tooltip: 'Refresh',
                icon: const Icon(Icons.refresh),
                onPressed: () => ref.invalidate(provider),
              ),
            ],
          ),
          const Text(
            'Completed INR postings by transaction date (India Standard Time).',
          ),
          ref
              .watch(provider)
              .when(
                loading: () => const LinearProgressIndicator(),
                error: (_, _) => TextButton(
                  onPressed: () => ref.invalidate(provider),
                  child: const Text('Report unavailable. Retry'),
                ),
                data: (values) => Column(
                  children: [
                    for (final row in reportRows(values).entries)
                      ListTile(
                        title: Text(row.key),
                        subtitle: Text(MoneyUtils.format(row.value)),
                      ),
                    TextButton(
                      onPressed: saving ? null : () => editBudget(key, values),
                      child: Text(
                        values.containsKey('budgetMinor')
                            ? 'Edit budget'
                            : 'Set budget',
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => copyReport(scope, reportRows(values)),
                      icon: const Icon(Icons.copy_outlined),
                      label: const Text('Copy report as CSV'),
                    ),
                  ],
                ),
              ),
          const SizedBox(height: AppSpacing.lg),
          ExpansionTile(
            key: ValueKey(scope),
            title: const Text('Category budgets'),
            children: [
              _CategoryBudgets(
                period: key,
                saving: saving,
                onEdit: (category, name, report) => editBudget(
                  key,
                  report,
                  category: category,
                  categoryName: name,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OutstandingBalances extends ConsumerWidget {
  const _OutstandingBalances({required this.scope});

  final FinanceScope scope;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = outstandingBalancesProvider(scope);
    return ref
        .watch(provider)
        .when(
          loading: () =>
              const LinearProgressIndicator(semanticsLabel: 'Loading balances'),
          error: (_, _) => AppErrorState(
            title: 'Balances unavailable',
            onRetry: () => ref.invalidate(provider),
          ),
          data: (balances) => Column(
            children: [
              for (final (label, key) in [
                ('Customer receivables', 'receivablesMinor'),
                ('Supplier payables', 'payablesMinor'),
                ('Supplier refunds due', 'supplierRefundsDueMinor'),
              ])
                ListTile(
                  title: Text(label),
                  subtitle: Text(MoneyUtils.format(balances[key]!)),
                ),
              if (balances.containsKey('ledgerReceivablesMinor'))
                const AppSectionHeader(
                  title: 'General ledger reconciliation',
                  subtitle: 'Differences are operational balances minus ledger balances. Compare the related entries before posting an adjustment.',
                ),
              for (final (label, key) in [
                ('Receivables in the ledger', 'ledgerReceivablesMinor'),
                ('Receivables difference', 'receivablesDifferenceMinor'),
                ('Payables in the ledger', 'ledgerPayablesMinor'),
                ('Payables difference', 'payablesDifferenceMinor'),
              ])
                if (balances[key] case final amount?)
                  ListTile(
                    title: Text(label),
                    subtitle: Text(MoneyUtils.format(amount)),
                  ),
              TextButton.icon(
                icon: const Icon(Icons.refresh),
                onPressed: () => ref.invalidate(provider),
                label: const Text('Refresh balances'),
              ),
            ],
          ),
        );
  }
}

class _CategoryBudgets extends ConsumerStatefulWidget {
  const _CategoryBudgets({
    required this.period,
    required this.saving,
    required this.onEdit,
  });

  final _Month period;
  final bool saving;
  final void Function(String category, String name, Map<String, int> report)
  onEdit;

  @override
  ConsumerState<_CategoryBudgets> createState() => _CategoryBudgetsState();
}

class _CategoryBudgetsState extends ConsumerState<_CategoryBudgets> {
  String? selected;

  @override
  Widget build(BuildContext context) {
    final categories = transactionCategoriesProvider(widget.period.scope);
    return ref
        .watch(categories)
        .when(
          loading: () => const LinearProgressIndicator(),
          error: (_, _) => TextButton(
            onPressed: () => ref.invalidate(categories),
            child: const Text('Expense categories unavailable. Retry'),
          ),
          data: (values) {
            final options =
                values
                    .where((value) => value.type == TransactionType.expense)
                    .toList()
                  ..sort(
                    (a, b) =>
                        a.name.toLowerCase().compareTo(b.name.toLowerCase()),
                  );
            if (options.isEmpty) {
              return const Text(
                'Create an expense category in Finance to set a category budget.',
              );
            }
            final chosen = options
                .where((item) => item.id == selected)
                .firstOrNull;
            return Column(
              children: [
                DropdownButtonFormField<String>(
                  key: ValueKey(chosen?.id),
                  initialValue: chosen?.id,
                  decoration: const InputDecoration(
                    labelText: 'Expense category',
                  ),
                  isExpanded: true,
                  itemHeight: null,
                  items: [
                    for (final option in options)
                      DropdownMenuItem(
                        value: option.id,
                        child: Text(
                          option.isArchived
                              ? '${option.name} (archived)'
                              : option.name,
                        ),
                      ),
                  ],
                  selectedItemBuilder: (_) => [
                    for (final option in options)
                      Text(
                        option.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                  onChanged: widget.saving
                      ? null
                      : (value) => setState(() => selected = value),
                ),
                if (chosen != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  _report(chosen.id, chosen.name, chosen.isArchived),
                ],
              ],
            );
          },
        );
  }

  Widget _report(String id, String name, bool archived) {
    final provider = categoryExpenseBudgetProvider((
      period: widget.period,
      category: id,
    ));
    return ref
        .watch(provider)
        .when(
          loading: () => const LinearProgressIndicator(),
          error: (_, _) => TextButton(
            onPressed: () => ref.invalidate(provider),
            child: const Text('Category budget unavailable. Retry'),
          ),
          data: (values) {
            final spending = values['expense']!;
            final budget = values['budgetMinor'];
            return Column(
              children: [
                ListTile(
                  title: const Text('Category spending'),
                  subtitle: Text(MoneyUtils.format(spending)),
                ),
                if (budget != null) ...[
                  ListTile(
                    title: const Text('Category budget'),
                    subtitle: Text(MoneyUtils.format(budget)),
                  ),
                  ListTile(
                    title: const Text('Category budget remaining'),
                    subtitle: Text(MoneyUtils.format(budget - spending)),
                  ),
                ],
                if (archived)
                  const Text('This category is archived.')
                else
                  TextButton(
                    onPressed: widget.saving
                        ? null
                        : () => widget.onEdit(id, name, values),
                    child: Text(
                      budget == null
                          ? 'Set category budget'
                          : 'Edit category budget',
                    ),
                  ),
              ],
            );
          },
        );
  }
}
