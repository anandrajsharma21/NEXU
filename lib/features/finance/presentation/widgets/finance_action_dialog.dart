import 'dart:math';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/security/app_permission.dart';
import '../../../../core/utils/india_business_time.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../workspace/presentation/providers/workspace_provider.dart';
import '../../data/models/financial_account.dart';
import '../../data/models/financial_transaction.dart';
import '../../data/models/transaction_category.dart';
import '../../domain/enums/financial_account_type.dart';
import '../../domain/enums/transaction_type.dart';
import '../../domain/utils/money_utils.dart';
import '../providers/finance_provider.dart';

enum FinanceAction {
  addAccount('Add account', 'Account created', AppPermission.manageAccounts),
  renameAccount(
    'Rename account',
    'Account renamed',
    AppPermission.manageAccounts,
  ),
  setDefaultAccount(
    'Set as default',
    'Default account updated',
    AppPermission.manageAccounts,
  ),
  postTransaction(
    'Record transaction',
    'Transaction recorded',
    AppPermission.createTransaction,
  ),
  initializeCategories(
    'Set up categories',
    'Categories are ready',
    AppPermission.manageAccounts,
  ),
  addCategory('Add category', 'Category saved', AppPermission.manageAccounts),
  restoreCategory(
    'Restore category',
    'Category restored',
    AppPermission.manageAccounts,
  ),
  archiveCategory(
    'Archive category',
    'Category archived',
    AppPermission.manageAccounts,
  ),
  archiveAccount(
    'Archive account',
    'Account archived',
    AppPermission.manageAccounts,
  ),
  reverseTransaction(
    'Reverse transaction',
    'Reversal recorded',
    AppPermission.reverseTransaction,
  );

  const FinanceAction(this.label, this.successMessage, this.permission);

  final String label;
  final String successMessage;
  final AppPermission permission;
}

class FinanceActionDialog extends ConsumerStatefulWidget {
  const FinanceActionDialog({
    super.key,
    required this.scope,
    required this.action,
    required this.accounts,
    this.account,
    this.category,
    this.transaction,
  });

  final FinanceScope scope;
  final FinanceAction action;
  final List<FinancialAccount> accounts;
  final FinancialAccount? account;
  final TransactionCategory? category;
  final FinancialTransaction? transaction;

  @override
  ConsumerState<FinanceActionDialog> createState() =>
      _FinanceActionDialogState();
}

class _FinanceActionDialogState extends ConsumerState<FinanceActionDialog> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _amount = TextEditingController();
  final _note = TextEditingController();
  final _reference = TextEditingController();
  FinancialAccountType _accountType = FinancialAccountType.cash;
  TransactionType _type = TransactionType.income;
  String? _source;
  String? _destination;
  String? _category;
  DateTime? _selectedDate;
  bool _busy = false;
  String? _error;
  Future<void> Function()? _retry;

  @override
  void initState() {
    super.initState();
    if (widget.action == FinanceAction.renameAccount) {
      _title.text = widget.account!.name;
    }
    if (widget.action == FinanceAction.postTransaction) {
      _source = widget.accounts
          .where((account) => account.isActive && account.isDefault)
          .firstOrNull
          ?.id;
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    _note.dispose();
    _reference.dispose();
    super.dispose();
  }

  String? _optional(TextEditingController controller) {
    final value = controller.text.trim();
    return value.isEmpty ? null : value;
  }

  String _id() {
    final random = Random.secure();
    return List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }

  String? _validateAmount(String? value) {
    final opening = widget.action == FinanceAction.addAccount;
    if (opening && (value == null || value.trim().isEmpty)) return null;
    try {
      final amount = MoneyUtils.fromMajorUnits(value ?? '');
      if (opening && (amount >= 0 || _accountType.isLiability)) return null;
      if (!opening && amount > 0) return null;
    } on FormatException {
      return 'Enter a valid amount in rupees.';
    }
    return opening
        ? 'Opening balance must be zero or more.'
        : 'Enter a positive amount.';
  }

  Future<void> Function() _operation() {
    final repo = ref.read(financeRepositoryProvider);
    final (organizationId: org, userId: uid) = widget.scope;
    final now = DateTime.now().toUtc();
    switch (widget.action) {
      case FinanceAction.addAccount:
        final account = FinancialAccount.create(
          id: _id(),
          organizationId: org,
          name: _title.text,
          type: _accountType,
          createdBy: uid,
          openingBalanceMinor: _amount.text.trim().isEmpty
              ? 0
              : MoneyUtils.fromMajorUnits(_amount.text),
        );
        return () => repo.createAccount(account);
      case FinanceAction.renameAccount:
        final name = _title.text.trim();
        final requestId = _id();
        return () => repo.renameAccount(
          account: widget.account!,
          name: name,
          requestId: requestId,
        );
      case FinanceAction.postTransaction:
        final transaction = FinancialTransaction(
          id: _id(),
          organizationId: org,
          accountId: _source!,
          destinationAccountId: _type.isTransfer ? _destination : null,
          categoryId: _type.isTransfer ? null : _category,
          type: _type,
          amountMinor: MoneyUtils.fromMajorUnits(_amount.text),
          title: _title.text.trim(),
          description: _optional(_note),
          referenceNumber: _optional(_reference),
          transactionDate: _selectedDate == null
              ? now
              : IndiaBusinessTime.startOfDay(_selectedDate!),
          createdBy: uid,
          createdAt: now,
          updatedAt: now,
        );
        final store = ref.read(financeAttemptStoreProvider(widget.scope));
        return () async {
          await store.remember(transaction.id);
          if (!mounted) return;
          ref.invalidate(financeAttemptsProvider(widget.scope));
          if (ref.read(financeScopeProvider) != widget.scope ||
              !ref.read(hasPermissionProvider(widget.action.permission))) {
            throw StateError('Finance scope changed.');
          }
          await repo.createTransaction(transaction);
          await store.forget(transaction.id);
          if (mounted) ref.invalidate(financeAttemptsProvider(widget.scope));
        };
      case FinanceAction.setDefaultAccount:
        final requestId = _id();
        return () => repo.setDefaultAccount(
          account: widget.account!,
          requestId: requestId,
        );
      case FinanceAction.initializeCategories:
        return () => repo.initializeCategories(org);
      case FinanceAction.addCategory:
        final requestId = _id();
        final name = _title.text.trim();
        final type = _type;
        return () => repo.addCategory(
          organizationId: org,
          requestId: requestId,
          name: name,
          type: type,
        );
      case FinanceAction.archiveCategory:
      case FinanceAction.restoreCategory:
        final requestId = _id();
        return () => repo.setCategoryArchived(
          organizationId: org,
          requestId: requestId,
          categoryId: widget.category!.id,
          archived: widget.action == FinanceAction.archiveCategory,
        );
      case FinanceAction.archiveAccount:
        return () => repo.archiveAccount(
          organizationId: org,
          accountId: widget.account!.id,
        );
      case FinanceAction.reverseTransaction:
        final reason = _note.text.trim();
        return () => repo.reverseTransaction(
          organizationId: org,
          transactionId: widget.transaction!.id,
          reason: reason,
        );
    }
  }

  Future<void> _submit() async {
    if (_busy) return;
    if (ref.read(financeScopeProvider) != widget.scope ||
        !ref.read(hasPermissionProvider(widget.action.permission))) {
      setState(() => _error = 'Your workspace or permissions changed.');
      return;
    }
    if (_retry == null && !_form.currentState!.validate()) return;
    setState(() {
      _error = null;
      _busy = true;
    });

    try {
      _retry ??= _operation();
      await _retry!();
      if (mounted) Navigator.of(context).pop(true);
    } on FirebaseFunctionsException catch (error) {
      if (!mounted) return;
      final definitive = const {
        'invalid-argument',
        'unauthenticated',
        'permission-denied',
        'failed-precondition',
        'already-exists',
      }.contains(error.code);
      setState(() {
        if (definitive && widget.action != FinanceAction.postTransaction) {
          _retry = null;
        }
        _error = definitive
            ? error.message ?? 'The operation was declined.'
            : 'Confirmation is unavailable. Retry to check the same request.';
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Confirmation is unavailable. Retry to check the same request.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _chooseDate() async {
    final today = IndiaBusinessTime.calendarTime(DateTime.now());
    final selected = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? today,
      firstDate: DateTime(2000),
      lastDate: today,
    );
    if (mounted && selected != null) {
      setState(
        () => _selectedDate = DateUtils.isSameDay(selected, today)
            ? null
            : selected,
      );
    }
  }

  TextFormField _field(
    TextEditingController controller,
    String label,
    int limit, {
    bool required = false,
  }) {
    return TextFormField(
      controller: controller,
      decoration: InputDecoration(labelText: label),
      maxLength: limit,
      validator: required
          ? (value) => value == null || value.trim().isEmpty ? 'Required' : null
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final access =
        ref.watch(financeScopeProvider) == widget.scope &&
        ref.watch(hasPermissionProvider(widget.action.permission));
    final adding = widget.action == FinanceAction.addAccount;
    final renaming = widget.action == FinanceAction.renameAccount;
    final posting = widget.action == FinanceAction.postTransaction;
    final transfer = _type.isTransfer;
    final categories = posting && access
        ? ref.watch(transactionCategoriesProvider(widget.scope))
        : const AsyncData(<TransactionCategory>[]);
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        title: Text(widget.action.label),
        scrollable: true,
        content: SizedBox(
          width: 420,
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!access)
                  const Text('Your workspace or permissions changed.')
                else if (_retry != null)
                  const Text(
                    'Retry sends the same request without creating a second entry.',
                  )
                else ...[
                  if (adding || renaming || posting) ...[
                    _field(
                      _title,
                      posting ? 'Title' : 'Account name',
                      posting ? 150 : 80,
                      required: true,
                    ),
                    if (adding)
                      DropdownButtonFormField<FinancialAccountType>(
                        isExpanded: true,
                        initialValue: _accountType,
                        decoration: const InputDecoration(
                          labelText: 'Account type',
                        ),
                        items: FinancialAccountType.values
                            .map(
                              (type) => DropdownMenuItem(
                                value: type,
                                child: Text(type.label),
                              ),
                            )
                            .toList(),
                        onChanged: (type) =>
                            setState(() => _accountType = type!),
                      ),
                    if (posting) ...[
                      DropdownButtonFormField<TransactionType>(
                        isExpanded: true,
                        initialValue: _type,
                        decoration: const InputDecoration(labelText: 'Type'),
                        items: TransactionType.values
                            .map(
                              (type) => DropdownMenuItem(
                                value: type,
                                child: Text(type.name),
                              ),
                            )
                            .toList(),
                        onChanged: (type) => setState(() {
                          _type = type!;
                          _category = null;
                          _destination = null;
                        }),
                      ),
                      DropdownButtonFormField<String>(
                        initialValue: _source,
                        decoration: const InputDecoration(labelText: 'Account'),
                        isExpanded: true,
                        items: _accountChoices(widget.accounts),
                        validator: (value) =>
                            value == null ? 'Select an account' : null,
                        onChanged: (value) => setState(() {
                          _source = value;
                          _destination = null;
                        }),
                      ),
                      if (transfer)
                        DropdownButtonFormField<String>(
                          key: ValueKey(_source),
                          decoration: const InputDecoration(
                            labelText: 'Destination account',
                          ),
                          isExpanded: true,
                          items: _accountChoices(
                            widget.accounts.where((a) => a.id != _source),
                          ),
                          validator: (value) =>
                              value == null ? 'Select a destination' : null,
                          onChanged: (value) => _destination = value,
                        ),
                      if (!transfer) _categoryField(context, categories),
                      TextButton.icon(
                        onPressed: _chooseDate,
                        icon: const Icon(Icons.calendar_today_outlined),
                        label: Text(
                          MaterialLocalizations.of(context).formatMediumDate(
                            _selectedDate ??
                                IndiaBusinessTime.calendarTime(DateTime.now()),
                          ),
                        ),
                      ),
                    ],
                    if (adding || posting)
                      TextFormField(
                        controller: _amount,
                        keyboardType: TextInputType.numberWithOptions(
                          decimal: true,
                          signed: adding && _accountType.isLiability,
                        ),
                        decoration: InputDecoration(
                          labelText: adding
                              ? 'Opening balance (INR)'
                              : 'Amount (INR)',
                        ),
                        validator: _validateAmount,
                      ),
                  ],
                  if (posting) ...[
                    _field(_note, 'Notes', 500),
                    _field(_reference, 'Reference', 100),
                  ],
                  if (widget.action == FinanceAction.initializeCategories)
                    const Text('Add standard income and expense categories?'),
                  if (widget.action == FinanceAction.addCategory) ...[
                    _field(_title, 'Category name', 80, required: true),
                    DropdownButtonFormField<TransactionType>(
                      initialValue: _type,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Category type',
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: TransactionType.income,
                          child: Text('Income'),
                        ),
                        DropdownMenuItem(
                          value: TransactionType.expense,
                          child: Text('Expense'),
                        ),
                      ],
                      onChanged: (value) => setState(() => _type = value!),
                    ),
                  ],
                  if (widget.action == FinanceAction.archiveCategory)
                    Text(
                      'Archive ${widget.category!.name}? Existing transactions keep their category.',
                    ),
                  if (widget.action == FinanceAction.restoreCategory)
                    Text(
                      'Make ${widget.category!.name} available for new transactions?',
                    ),
                  if (widget.action == FinanceAction.archiveAccount)
                    Text(
                      'Archive ${widget.account!.name}? Its history will stay visible.',
                    ),
                  if (widget.action == FinanceAction.setDefaultAccount)
                    Text(
                      'Preselect ${widget.account!.name} when recording a transaction?',
                    ),
                  if (widget.action == FinanceAction.reverseTransaction) ...[
                    Text('Post a reversal for ${widget.transaction!.title}?'),
                    _field(_note, 'Reason', 500, required: true),
                  ],
                ],
                if (_error != null)
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                if (_busy) const LinearProgressIndicator(),
              ],
            ),
          ),
        ),
        actions: [
          AppButton(
            label: _retry == null ? 'Cancel' : 'Close',
            type: AppButtonType.text,
            isFullWidth: false,
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
          ),
          AppButton(
            label: _retry == null ? widget.action.label : 'Retry',
            isFullWidth: false,
            onPressed: access && !_busy ? _submit : null,
          ),
        ],
      ),
    );
  }

  List<DropdownMenuItem<String>> _accountChoices(
    Iterable<FinancialAccount> accounts,
  ) {
    return accounts
        .map(
          (a) => DropdownMenuItem(
            value: a.id,
            child: Text(a.name, overflow: TextOverflow.ellipsis),
          ),
        )
        .toList();
  }

  Widget _categoryField(
    BuildContext context,
    AsyncValue<List<TransactionCategory>> categories,
  ) {
    return categories.when(
      loading: () => const LinearProgressIndicator(),
      error: (_, _) => TextButton(
        onPressed: () =>
            ref.invalidate(transactionCategoriesProvider(widget.scope)),
        child: const Text('Retry category loading'),
      ),
      data: (items) {
        final matching = items
            .where((category) => category.type == _type && category.isActive)
            .toList();
        return DropdownButtonFormField<String>(
          key: ValueKey((
            _type,
            matching.any((category) => category.id == _category),
          )),
          initialValue: matching.any((category) => category.id == _category)
              ? _category
              : null,
          decoration: const InputDecoration(labelText: 'Category'),
          isExpanded: true,
          items: [
            const DropdownMenuItem(value: '', child: Text('Uncategorized')),
            for (final item in matching)
              DropdownMenuItem(value: item.id, child: Text(item.name)),
          ],
          onChanged: (value) => _category = value == '' ? null : value,
        );
      },
    );
  }
}
