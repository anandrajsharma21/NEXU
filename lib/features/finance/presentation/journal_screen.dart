import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/services/firebase_callable_client.dart';
import '../../../core/services/local_attempt_ids.dart';
import '../../../core/utils/india_business_time.dart';
import '../../../core/widgets/app_date_range_picker.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../inventory/presentation/inventory_provider.dart';
import '../domain/utils/money_utils.dart';
import '../domain/utils/journal_statements.dart';
import 'providers/finance_provider.dart';

const _cashActivities = {
  'operating': 'Operating',
  'investing': 'Investing',
  'financing': 'Financing',
};

final journalClientProvider = Provider((_) => FirebaseCallableClient());

final journalOverviewProvider = FutureProvider.autoDispose
    .family<Map, FinanceScope>((ref, scope) async {
      if (ref.watch(financeScopeProvider) != scope) {
        throw StateError('Workspace changed.');
      }
      return await ref.watch(journalClientProvider).call('accountingOverview', {
        'organizationId': scope.organizationId,
      }) as Map;
    });

final journalAttemptStoreProvider = Provider.autoDispose
    .family<LocalAttemptIds, FinanceScope>(
      (_, scope) =>
          LocalAttemptIds('journal-post', scope.organizationId, scope.userId),
    );

final journalAttemptsProvider = FutureProvider.autoDispose
    .family<List<String>, FinanceScope>(
      (ref, scope) => ref.watch(journalAttemptStoreProvider(scope)).read(),
    );

class JournalScreen extends ConsumerWidget {
  const JournalScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scope = ref.watch(financeScopeProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Accounting')),
      body: SafeArea(
        child: scope == null
            ? const Center(child: Text('Accounting access required.'))
            : _JournalBody(key: ValueKey(scope), scope: scope),
      ),
    );
  }
}

class _JournalBody extends ConsumerStatefulWidget {
  const _JournalBody({super.key, required this.scope});
  final FinanceScope scope;

  @override
  ConsumerState<_JournalBody> createState() => _JournalBodyState();
}

class _JournalBodyState extends ConsumerState<_JournalBody> {
  bool busy = false;
  String? operation, message;
  Map<String, Object?>? pending;

  bool get _canAdd =>
      ref.read(journalAttemptsProvider(widget.scope)).asData?.value.isEmpty ==
      true;

  Future<void> submit() async {
    if (busy ||
        pending == null ||
        ref.read(financeScopeProvider) != widget.scope) {
      return;
    }
    final payload = pending!;
    final journalId = payload['id'] as String;
    final isPosting = operation == 'accountingPostJournal';
    final store = isPosting
        ? ref.read(journalAttemptStoreProvider(widget.scope))
        : null;
    final repository = ref.read(inventoryRepositoryProvider);
    setState(() => busy = true);
    try {
      await store?.remember(journalId);
      if (!mounted || ref.read(financeScopeProvider) != widget.scope) return;
      await repository.mutate(widget.scope, operation!, payload);
      await store?.forget(journalId);
      if (mounted) {
        ref.invalidate(journalOverviewProvider(widget.scope));
        setState(() {
          pending = null;
          message = 'Journal saved.';
        });
      }
    } on FirebaseFunctionsException catch (error) {
      final rejected = const {
        'invalid-argument',
        'failed-precondition',
        'already-exists',
        'permission-denied',
        'out-of-range',
      }.contains(error.code);
      if (rejected) {
        try {
          await store?.forget(journalId);
        } catch (_) {
          // The persisted ID stays available for a status check.
        }
      }
      if (mounted) {
        setState(() {
          if (rejected) pending = null;
          message = rejected
              ? error.message ?? 'Journal declined.'
              : 'Could not confirm posting. Retry the same entry.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => message = 'Could not confirm posting. Retry the same entry.',
        );
      }
    } finally {
      if (mounted) {
        if (isPosting) ref.invalidate(journalAttemptsProvider(widget.scope));
        setState(() => busy = false);
      }
    }
  }

  Future<void> recover(String id) async {
    final confirmed = await AppDialog.confirm(
      context,
      title: 'Check journal status?',
      message: 'An unposted journal will be closed so it cannot post later.',
      confirmLabel: 'Check status',
    );
    if (!mounted ||
        !confirmed ||
        busy ||
        ref.read(financeScopeProvider) != widget.scope) {
      return;
    }
    final store = ref.read(journalAttemptStoreProvider(widget.scope));
    final client = ref.read(journalClientProvider);
    setState(() => busy = true);
    try {
      final result = await client.call('accountingResolveJournal', {
        'organizationId': widget.scope.organizationId,
        'id': id,
      }) as Map;
      final status = result['status'];
      if (status != 'recorded' && status != 'closed') {
        throw const FormatException('Invalid journal status');
      }
      await store.forget(id);
      if (!mounted) return;
      ref.invalidate(journalOverviewProvider(widget.scope));
      setState(() {
        if (operation == 'accountingPostJournal' && pending?['id'] == id) {
          pending = null;
        }
        message = status == 'recorded'
            ? 'Journal entry was already recorded.'
            : 'Unposted journal closed. You can enter it again.';
      });
    } catch (_) {
      if (mounted) {
        setState(() => message = 'Could not check journal status. Try again.');
      }
    } finally {
      if (mounted) {
        ref.invalidate(journalAttemptsProvider(widget.scope));
        setState(() => busy = false);
      }
    }
  }

  Future<void> add(List<Map> accounts) async {
    final entry = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (_) => _EntryDialog(accounts: accounts),
    );
    if (!mounted ||
        entry == null ||
        pending != null ||
        busy ||
        !_canAdd ||
        ref.read(financeScopeProvider) != widget.scope) {
      return;
    }
    final repository = ref.read(inventoryRepositoryProvider);
    operation = 'accountingPostJournal';
    pending = {...entry, 'id': repository.newId(widget.scope)};
    await submit();
  }

  Future<void> reverse(String id) async {
    var reason = '';
    final form = GlobalKey<FormState>();
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Reverse journal entry'),
        scrollable: true,
        content: Form(
          key: form,
          child: TextFormField(
            maxLength: 300,
            decoration: const InputDecoration(labelText: 'Reason'),
            onChanged: (value) => reason = value.trim(),
            validator: (_) => reason.isEmpty ? 'Enter a reason.' : null,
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
            child: const Text('Post reversal'),
          ),
        ],
      ),
    );
    if (!mounted ||
        accepted != true ||
        pending != null ||
        busy ||
        ref.read(financeScopeProvider) != widget.scope) {
      return;
    }
    operation = 'accountingReverseJournal';
    pending = {'id': id, 'reason': reason};
    await submit();
  }

  Future<void> renameAccount(Map account) async {
    final previousName = account['name'] as String;
    var name = previousName;
    final form = GlobalKey<FormState>();
    final updatedName = await showDialog<String>(
      context: context,
      builder: (dialog) => AppFormDialog(
        title: 'Rename ledger account',
        content: Form(
          key: form,
          child: TextFormField(
            initialValue: previousName,
            maxLength: 80,
            decoration: const InputDecoration(labelText: 'Account name'),
            onChanged: (value) => name = value.trim(),
            validator: (_) => name.isEmpty ? 'Enter an account name.' : null,
            onFieldSubmitted: (_) {
              if (form.currentState!.validate()) Navigator.pop(dialog, name);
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
              if (form.currentState!.validate()) Navigator.pop(dialog, name);
            },
            child: const Text('Save name'),
          ),
        ],
      ),
    );
    if (!mounted ||
        updatedName == null ||
        updatedName == previousName ||
        busy ||
        pending != null ||
        ref.read(financeScopeProvider) != widget.scope) {
      return;
    }
    final repository = ref.read(inventoryRepositoryProvider);
    setState(() => busy = true);
    try {
      await repository.mutate(widget.scope, 'accountingRenameAccount', {
        'requestId': repository.newId(widget.scope),
        'accountId': account['id'],
        'previousName': previousName,
        'name': updatedName,
      });
      if (mounted) setState(() => message = 'Ledger account renamed.');
    } on FirebaseFunctionsException catch (error) {
      if (mounted) {
        setState(
          () => message = error.code == 'failed-precondition'
              ? error.message ?? 'Account name changed. Try again.'
              : 'Could not confirm the account rename. Check the account name.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => message =
              'Could not confirm the account rename. Check the account name.',
        );
      }
    } finally {
      if (mounted) {
        ref.invalidate(journalOverviewProvider(widget.scope));
        setState(() => busy = false);
      }
    }
  }

  String amount(Object? minor) => MoneyUtils.format((minor as num).toInt());

  Future<void> periodReport() async {
    final today = IndiaBusinessTime.calendarTime(DateTime.now());
    final period = await showAppDateRangePicker(
      context: context,
      firstDate: DateTime(1900),
      lastDate: DateTime(today.year, today.month, today.day),
      initialDateRange: DateTimeRange(
        start: DateTime(today.year, today.month),
        end: DateTime(today.year, today.month, today.day),
      ),
    );
    if (period == null ||
        !mounted ||
        ref.read(financeScopeProvider) != widget.scope) {
      return;
    }
    if (DateTime.utc(period.end.year, period.end.month, period.end.day)
            .difference(
              DateTime.utc(
                period.start.year,
                period.start.month,
                period.start.day,
              ),
            )
            .inDays >=
        366) {
      setState(() => message = 'Choose a period of up to 366 days.');
      return;
    }
    final start = period.start.toIso8601String().substring(0, 10);
    final end = period.end.toIso8601String().substring(0, 10);
    setState(() => busy = true);
    try {
      final result = await ref.read(journalClientProvider).call(
        'accountingPeriod',
        {
          'organizationId': widget.scope.organizationId,
          'start': start,
          'end': end,
        },
      ) as Map;
      if (!mounted || ref.read(financeScopeProvider) != widget.scope) return;
      final accounts = (result['accounts'] as List).cast<Map>();
      final statement = JournalStatements(accounts);
      final cash = accounts.singleWhere((account) => account['id'] == 'cash');
      final flows = result['cashFlowMinor'] as Map?;
      final cashDebits = BigInt.from(cash['debitMinor'] as num);
      final cashCredits = BigInt.from(cash['creditMinor'] as num);
      await showDialog<void>(
        context: context,
        builder: (dialog) => AppFormDialog(
          title: 'Manual journal activity',
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('$start – $end (IST)'),
              Text("${result['count']} journal entries"),
              for (final row in {
                'Revenue': statement.revenue,
                'Expenses': statement.expense,
                'Profit or loss': statement.profit,
                'Cash and bank debits': cashDebits,
                'Cash and bank credits': cashCredits,
                if (flows != null) ...{
                  for (final entry in _cashActivities.entries)
                    '${entry.value} cash flow': BigInt.from(
                      flows[entry.key] as num,
                    ),
                  'Unclassified cash flow': BigInt.from(
                    flows['unclassified'] as num,
                  ),
                },
                'Net cash flow': cashDebits - cashCredits,
              }.entries)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(row.key),
                  subtitle: Text(JournalStatements.format(row.value)),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } catch (_) {
      if (mounted) {
        setState(() => message = 'Could not load the selected journal period.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = journalOverviewProvider(widget.scope);
    final recoveryProvider = journalAttemptsProvider(widget.scope);
    final attempts = ref.watch(recoveryProvider);
    return ref
        .watch(provider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => Center(
            child: TextButton(
              onPressed: () => ref.invalidate(provider),
              child: const Text('Accounting unavailable. Retry'),
            ),
          ),
          data: (data) {
            final accounts = (data['accounts'] as List).cast<Map>();
            final journals = (data['journals'] as List).cast<Map>();
            final names = {for (final row in accounts) row['id']: row['name']};
            final statements = JournalStatements(accounts);
            return AppPage(
              maxWidth: 1000,
              slivers: [
                SliverList.list(
                  children: [
                    Text(
                      'Manual ledger',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const Text(
                      'Balances reflect journal entries posted in Accounting.',
                    ),
                    Wrap(
                      children: [
                        TextButton(
                          onPressed:
                              busy ||
                                  pending != null ||
                                  attempts.asData?.value.isEmpty != true
                              ? null
                              : () => add(accounts),
                          child: const Text('Add journal entry'),
                        ),
                        TextButton(
                          onPressed: () => ref.invalidate(provider),
                          child: const Text('Refresh'),
                        ),
                        TextButton(
                          onPressed: busy ? null : periodReport,
                          child: const Text('Report by date range'),
                        ),
                        if (pending != null)
                          TextButton(
                            onPressed: busy ? null : submit,
                            child: const Text('Retry posting'),
                          ),
                      ],
                    ),
                    if (attempts.hasError)
                      TextButton(
                        onPressed: busy
                            ? null
                            : () => ref.invalidate(recoveryProvider),
                        child: const Text(
                          'Could not load journal attempts. Retry',
                        ),
                      ),
                    if (attempts.asData?.value case final ids?
                        when ids.isNotEmpty)
                      AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Unconfirmed journal entries'),
                            for (final (index, id) in ids.indexed)
                              TextButton(
                                onPressed: busy ? null : () => recover(id),
                                child: Text(
                                  ids.length == 1
                                      ? 'Check journal status'
                                      : 'Check journal status ${index + 1}',
                                ),
                              ),
                          ],
                        ),
                      ),
                    if (message != null) Text(message!),
                    ExpansionTile(
                      title: const Text('Profit and loss'),
                      subtitle: const Text('Since the first manual journal'),
                      children: [
                        for (final line in {
                          'Revenue': statements.revenue,
                          'Expenses including cost of sales':
                              statements.expense,
                          'Net profit or loss': statements.profit,
                        }.entries)
                          ListTile(
                            title: Text(line.key),
                            subtitle: Text(
                              JournalStatements.format(line.value),
                            ),
                          ),
                      ],
                    ),
                    ExpansionTile(
                      title: const Text('Balance sheet'),
                      subtitle: const Text('At the latest manual posting'),
                      children: [
                        for (final line in {
                          'Assets': statements.assets,
                          'Liabilities': statements.liabilities,
                          'Owner equity before earnings':
                              statements.contributedEquity,
                          'Accumulated earnings': statements.profit,
                          'Total equity': statements.equity,
                          'Total liabilities and equity':
                              statements.liabilities + statements.equity,
                        }.entries)
                          ListTile(
                            title: Text(line.key),
                            subtitle: Text(
                              JournalStatements.format(line.value),
                            ),
                          ),
                      ],
                    ),
                    ExpansionTile(
                      title: const Text('Chart of accounts and trial balance'),
                      children: [
                        for (final account in accounts)
                          ListTile(
                            title: Text(
                              '${account['name']} · ${account['type']}',
                            ),
                            trailing: IconButton(
                              onPressed: busy || pending != null
                                  ? null
                                  : () => renameAccount(account),
                              tooltip: 'Rename ${account['name']}',
                              icon: const Icon(Icons.edit_outlined),
                            ),
                            subtitle: Text(
                              [
                                'Debits ${amount(account['debitMinor'])}',
                                'Credits ${amount(account['creditMinor'])}',
                                (account['debitMinor'] as num) >=
                                        (account['creditMinor'] as num)
                                    ? 'Debit balance ${amount((account['debitMinor'] as num) - (account['creditMinor'] as num))}'
                                    : 'Credit balance ${amount((account['creditMinor'] as num) - (account['debitMinor'] as num))}',
                              ].join(' · '),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Recent journals',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    if (journals.isEmpty) const Text('No journal entries yet.'),
                    for (final entry in journals)
                      Card(
                        child: ExpansionTile(
                          title: Text(entry['memo'] as String),
                          subtitle: Text(
                            [
                              DateFormat.yMMMd().format(
                                IndiaBusinessTime.calendarTime(
                                  DateTime.fromMillisecondsSinceEpoch(
                                    (entry['postedAt'] as num).toInt(),
                                  ),
                                ),
                              ),
                              if (entry['reversalOf'] != null) 'Reversal',
                              if (entry['reversedByEntry'] != null) 'Reversed',
                              if (_cashActivities[entry['cashActivity']]
                                  case final String label)
                                '$label cash flow',
                            ].join(' · '),
                          ),
                          children: [
                            for (final line
                                in (entry['lines'] as List).cast<Map>())
                              ListTile(
                                title: Text(names[line['accountId']] as String),
                                subtitle: Text(
                                  'Debit ${amount(line['debitMinor'])} · Credit ${amount(line['creditMinor'])}',
                                ),
                              ),
                            if (entry['reversalOf'] == null &&
                                entry['reversedByEntry'] == null)
                              TextButton(
                                onPressed: busy || pending != null
                                    ? null
                                    : () => reverse(entry['id'] as String),
                                child: const Text('Reverse entry'),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            );
          },
        );
  }
}

class _EntryDialog extends StatefulWidget {
  const _EntryDialog({required this.accounts});
  final List<Map> accounts;

  @override
  State<_EntryDialog> createState() => _EntryDialogState();
}

class _JournalLine {
  String? account;
  bool credit = false;
  String amount = '';
}

class _EntryDialogState extends State<_EntryDialog> {
  final lines = [_JournalLine(), _JournalLine()..credit = true];
  final form = GlobalKey<FormState>();
  var memo = '';
  String? error;
  String? activity;

  int parseAmount(String value) => MoneyUtils.fromMajorUnits(value);

  void confirm() {
    if (!form.currentState!.validate()) return;
    var debits = BigInt.zero, credits = BigInt.zero;
    var cashMovement = BigInt.zero;
    final entries = <Map<String, Object?>>[];
    for (final line in lines) {
      final amount = parseAmount(line.amount);
      if (line.credit) {
        credits += BigInt.from(amount);
      } else {
        debits += BigInt.from(amount);
      }
      if (line.account == 'cash') {
        cashMovement += BigInt.from(line.credit ? -amount : amount);
      }
      entries.add({
        'accountId': line.account,
        'debitMinor': line.credit ? 0 : amount,
        'creditMinor': line.credit ? amount : 0,
      });
    }
    if (debits != credits ||
        debits > BigInt.from(MoneyUtils.maxMinorUnits) ||
        lines.map((line) => line.account).toSet().length < 2) {
      setState(
        () =>
            error = 'Balance debits and credits across at least two accounts.',
      );
      return;
    }
    if (activity != null && cashMovement == BigInt.zero) {
      setState(
        () => error = 'Choose Unclassified when there is no net cash movement.',
      );
      return;
    }
    Navigator.pop(context, <String, Object?>{
      'memo': memo,
      'lines': entries,
      'cashActivity': ?activity,
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Post journal entry'),
      scrollable: true,
      content: SizedBox(
        width: 420,
        child: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                decoration: const InputDecoration(labelText: 'Memo'),
                maxLength: 300,
                onChanged: (value) => memo = value.trim(),
                validator: (_) => memo.isEmpty ? 'Enter a memo.' : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String?>(
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Cash flow type'),
                items: [
                  const DropdownMenuItem(child: Text('Unclassified')),
                  for (final entry in _cashActivities.entries)
                    DropdownMenuItem(
                      value: entry.key,
                      child: Text(entry.value),
                    ),
                ],
                onChanged: (value) => activity = value,
              ),
              const SizedBox(height: 12),
              for (final line in lines)
                Padding(
                  key: ObjectKey(line),
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    children: [
                      DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: line.account,
                        decoration: const InputDecoration(
                          labelText: 'Ledger account',
                        ),
                        items: [
                          for (final account in widget.accounts)
                            DropdownMenuItem(
                              value: account['id'] as String,
                              child: Text(
                                account['name'] as String,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        validator: (value) =>
                            value == null ? 'Select an account.' : null,
                        onChanged: (value) => line.account = value,
                      ),
                      DropdownButtonFormField<bool>(
                        isExpanded: true,
                        initialValue: line.credit,
                        decoration: const InputDecoration(labelText: 'Side'),
                        items: const [
                          DropdownMenuItem(value: false, child: Text('Debit')),
                          DropdownMenuItem(value: true, child: Text('Credit')),
                        ],
                        onChanged: (value) => line.credit = value!,
                      ),
                      TextFormField(
                        initialValue: line.amount,
                        decoration: const InputDecoration(
                          labelText: 'Amount (INR)',
                        ),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (value) => line.amount = value,
                        validator: (value) {
                          try {
                            if (parseAmount(value ?? '') > 0) return null;
                          } on FormatException {
                            return 'Enter a positive INR amount.';
                          }
                          return 'Enter a positive INR amount.';
                        },
                      ),
                      if (lines.length > 2)
                        TextButton(
                          onPressed: () => setState(() => lines.remove(line)),
                          child: const Text('Remove line'),
                        ),
                    ],
                  ),
                ),
              TextButton(
                onPressed: lines.length >= 20
                    ? null
                    : () => setState(() => lines.add(_JournalLine())),
                child: const Text('Add line'),
              ),
              if (error != null) Text(error!),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: confirm, child: const Text('Post journal')),
      ],
    );
  }
}
