import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/security/app_permission.dart';
import '../../../core/services/firebase_callable_client.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../finance/domain/utils/money_utils.dart';
import '../../inventory/data/inventory_repository.dart';
import '../../inventory/presentation/inventory_provider.dart';
import '../../workspace/presentation/providers/workspace_provider.dart';
import '../domain/invoice_pdf.dart';

final invoiceHistoryProvider = FutureProvider.autoDispose
    .family<List<Map>, InventoryScope>((ref, scope) async {
      final repository = ref.watch(inventoryRepositoryProvider);
      repository.check(scope);
      final result = await FirebaseCallableClient().call('invoiceList', {
        'organizationId': scope.organizationId,
      });
      repository.check(scope);
      return (result as List).cast<Map>();
    });

class InvoiceScreen extends ConsumerWidget {
  const InvoiceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scope = ref.watch(inventoryScopeProvider);
    final allowed = ref.watch(
      hasPermissionProvider(AppPermission.cancelInvoice),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Invoices')),
      body: SafeArea(
        child: scope == null || !allowed
            ? const Center(
                child: Text('Invoice access requires an owner or admin.'),
              )
            : _InvoiceHistory(key: ValueKey(scope), scope: scope),
      ),
    );
  }
}

class _InvoiceHistory extends ConsumerStatefulWidget {
  const _InvoiceHistory({super.key, required this.scope});

  final InventoryScope scope;

  @override
  ConsumerState<_InvoiceHistory> createState() => _InvoiceHistoryState();
}

class _InvoiceHistoryState extends ConsumerState<_InvoiceHistory> {
  bool _busy = false;
  String _query = '';
  String? _status;

  Future<void> _savePdf(Map invoice) async {
    if (_busy || ref.read(inventoryScopeProvider) != widget.scope) return;
    setState(() => _busy = true);
    try {
      final bytes = await buildInvoicePdf(invoice);
      if (!mounted || ref.read(inventoryScopeProvider) != widget.scope) {
        return;
      }
      final number = (invoice['invoiceNumber'] as String).replaceAll('/', '-');
      await FilePicker.saveFile(
        fileName: 'Invoice-$number.pdf',
        bytes: bytes,
        mimeType: 'application/pdf',
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save the invoice PDF.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editDraft(Map invoice) async {
    var reference = invoice['reference'] as String;
    var paymentTerms = invoice['paymentTerms'] as String;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Edit invoice draft'),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              initialValue: reference,
              decoration: const InputDecoration(
                labelText: 'Customer reference',
              ),
              maxLength: 120,
              onChanged: (value) => reference = value,
            ),
            TextFormField(
              initialValue: paymentTerms,
              decoration: const InputDecoration(labelText: 'Payment terms'),
              maxLength: 500,
              maxLines: 3,
              onChanged: (value) => paymentTerms = value,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Back'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Save details'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _updateDraft('invoiceEdit', {
      'invoiceId': invoice['id'],
      'revision': invoice['revision'],
      'reference': reference,
      'paymentTerms': paymentTerms,
    }, 'Could not confirm the edit. Refresh the draft before retrying.');
  }

  Future<void> _voidDraft(String invoiceId) async {
    final form = GlobalKey<FormState>();
    var reason = '';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Void invoice draft?'),
        scrollable: true,
        content: Form(
          key: form,
          child: TextFormField(
            decoration: const InputDecoration(labelText: 'Reason'),
            maxLength: 500,
            onChanged: (value) => reason = value.trim(),
            validator: (_) => reason.isEmpty ? 'Enter a reason.' : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Back'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(dialog, true);
            },
            child: const Text('Void draft'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _updateDraft('invoiceVoid', {
      'invoiceId': invoiceId,
      'reason': reason,
    }, 'Could not confirm that the draft was voided.');
  }

  Future<void> _updateDraft(
    String function,
    Map<String, Object?> data,
    String error,
  ) async {
    if (!mounted ||
        _busy ||
        ref.read(inventoryScopeProvider) != widget.scope ||
        !ref.read(hasPermissionProvider(AppPermission.cancelInvoice))) {
      return;
    }
    setState(() => _busy = true);
    try {
      await ref
          .read(inventoryRepositoryProvider)
          .mutate(widget.scope, function, data);
      if (mounted) ref.invalidate(invoiceHistoryProvider(widget.scope));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = invoiceHistoryProvider(widget.scope);
    return ref
        .watch(provider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => SingleChildScrollView(
            child: AppErrorState(
              title: 'Invoices unavailable',
              onRetry: () => ref.invalidate(provider),
            ),
          ),
          data: (invoices) {
            final visible = invoices.where((invoice) {
              final matchesStatus =
                  _status == null || invoice['status'] == _status;
              return matchesStatus &&
                  [
                    invoice['invoiceNumber'],
                    invoice['draftNumber'],
                    invoice['reference'],
                  ].whereType<String>().any(
                    (value) => value.toLowerCase().contains(_query),
                  );
            });
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1000),
                child: RefreshIndicator(
                  onRefresh: () async {
                    ref.invalidate(provider);
                    await ref
                        .read(provider.future)
                        .then<void>((_) {}, onError: (Object _) {});
                  },
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.all(20),
                    children: [
                      if (invoices.isEmpty)
                        const AppEmptyState(
                          icon: Icons.receipt_long_outlined,
                          title: 'No invoices',
                          description: 'Create a draft from a completed sale.',
                        )
                      else
                        const AppSectionHeader(
                          title: 'Recent invoices',
                          subtitle: 'Search and filter the latest 100',
                        ),
                      if (invoices.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        TextFormField(
                          initialValue: _query,
                          decoration: const InputDecoration(
                            labelText: 'Find invoices',
                            hintText: 'Invoice number or customer reference',
                            prefixIcon: Icon(Icons.search),
                          ),
                          onChanged: (value) => setState(
                            () => _query = value.trim().toLowerCase(),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final (status, title) in <(String?, String)>[
                              (null, 'All'),
                              ('draft', 'Draft'),
                              ('issued', 'Issued'),
                              ('void', 'Voided'),
                            ])
                              ChoiceChip(
                                label: Text(title),
                                selected: _status == status,
                                onSelected: (_) =>
                                    setState(() => _status = status),
                              ),
                          ],
                        ),
                        if (visible.isEmpty)
                          const ListTile(title: Text('No matching invoices')),
                      ],
                      for (final invoice in visible)
                        AppCard(
                          child: ExpansionTile(
                            title: Text(
                              (invoice['invoiceNumber'] ??
                                      invoice['draftNumber'])
                                  as String,
                            ),
                            subtitle: Text(
                              "${switch (invoice['status']) {
                                'void' => 'Voided',
                                'issued' => 'Issued',
                                _ => 'Draft',
                              }} · "
                              "${MoneyUtils.format((invoice['totalMinor'] as num).toInt())}",
                            ),
                            children: [
                              if (invoice['status'] == 'issued')
                                TextButton.icon(
                                  onPressed: _busy
                                      ? null
                                      : () => _savePdf(invoice),
                                  icon: const Icon(
                                    Icons.picture_as_pdf_outlined,
                                  ),
                                  label: const Text('Save PDF'),
                                ),
                              if ((invoice['creditNoteCount'] as num? ?? 0) > 0)
                                ListTile(
                                  title: Text(
                                    "Credit notes (${invoice['creditNoteCount']})",
                                  ),
                                  subtitle: Text(
                                    MoneyUtils.format(
                                      (invoice['creditedMinor'] as num).toInt(),
                                    ),
                                  ),
                                ),
                              for (final line
                                  in (invoice['lines'] as List).cast<Map>())
                                ListTile(
                                  title: Text(line['productName'].toString()),
                                  subtitle: Text("${line['quantity']} units"),
                                ),
                              ListTile(
                                title: Text(
                                  'Tax ${MoneyUtils.format((invoice['taxMinor'] as num).toInt())}',
                                ),
                              ),
                              if (invoice['reference']
                                  case final String reference
                                  when reference.isNotEmpty)
                                ListTile(
                                  title: const Text('Customer reference'),
                                  subtitle: Text(reference),
                                ),
                              if (invoice['paymentTerms']
                                  case final String terms when terms.isNotEmpty)
                                ListTile(
                                  title: const Text('Payment terms'),
                                  subtitle: Text(terms),
                                ),
                              if (invoice['status'] == 'draft')
                                Wrap(
                                  children: [
                                    TextButton(
                                      onPressed: _busy
                                          ? null
                                          : () => _editDraft(invoice),
                                      child: const Text('Edit details'),
                                    ),
                                    TextButton(
                                      onPressed: _busy
                                          ? null
                                          : () async {
                                              final issue =
                                                  await showDialog<bool>(
                                                    context: context,
                                                    builder: (dialog) =>
                                                        AlertDialog(
                                                          scrollable: true,
                                                          title: const Text(
                                                            'Issue this invoice?',
                                                          ),
                                                          content: const Text(
                                                            'Issuing assigns a final number and locks the draft.',
                                                          ),
                                                          actions: [
                                                            TextButton(
                                                              onPressed: () =>
                                                                  Navigator.pop(
                                                                    dialog,
                                                                  ),
                                                              child: const Text(
                                                                'Back',
                                                              ),
                                                            ),
                                                            FilledButton(
                                                              onPressed: () =>
                                                                  Navigator.pop(
                                                                    dialog,
                                                                    true,
                                                                  ),
                                                              child: const Text(
                                                                'Issue invoice',
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                  );
                                              if (issue == true) {
                                                await _updateDraft(
                                                  'invoiceIssue',
                                                  {
                                                    'invoiceId': invoice['id'],
                                                    'revision':
                                                        invoice['revision'],
                                                  },
                                                  'Could not confirm issuance. Refresh the invoice.',
                                                );
                                              }
                                            },
                                      child: const Text('Issue invoice'),
                                    ),
                                    TextButton(
                                      onPressed: _busy
                                          ? null
                                          : () => _voidDraft(
                                              invoice['id'] as String,
                                            ),
                                      child: const Text('Void draft'),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
  }
}
