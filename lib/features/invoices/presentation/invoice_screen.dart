import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/security/app_permission.dart';
import '../../../core/services/firebase_callable_client.dart';
import '../../../core/utils/india_business_time.dart';
import '../../../core/widgets/app_date_range_picker.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../finance/domain/utils/money_utils.dart';
import '../../inventory/data/inventory_repository.dart';
import '../../inventory/presentation/inventory_provider.dart';
import '../../sales/presentation/credit_collection_button.dart';
import '../../workspace/presentation/providers/workspace_provider.dart';
import '../domain/invoice_pdf.dart';
import '../domain/gst_register_csv.dart';
import '../domain/gst_input_credit.dart';
import '../domain/gst_return_review.dart';
import '../domain/gstr1_offline_csv.dart';
import '../domain/gstr3b_outward_csv.dart';
import 'gst_invoice_dialog.dart';
import 'gst_input_credit_dialog.dart';
import 'gst_portal_dialog.dart';

enum _GstRegisterReport { outward, review, hsnB2b, hsnB2c, documents, gstr3b }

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
  bool _loadingEarlier = false;
  bool _endOfHistory = false;
  final _earlier = <Map>[];
  int _historyVersion = 0;
  String _query = '';
  String? _status;

  void _refreshHistory() {
    setState(() {
      _historyVersion++;
      _loadingEarlier = false;
      _endOfHistory = false;
      _earlier.clear();
    });
    ref.invalidate(invoiceHistoryProvider(widget.scope));
  }

  Future<void> _loadEarlier(String cursor) async {
    if (_loadingEarlier) return;
    final version = _historyVersion;
    setState(() => _loadingEarlier = true);
    try {
      final repository = ref.read(inventoryRepositoryProvider);
      repository.check(widget.scope);
      final result = await FirebaseCallableClient().call('invoiceList', {
        'organizationId': widget.scope.organizationId,
        'afterInvoice': cursor,
      });
      if (!mounted || version != _historyVersion) return;
      repository.check(widget.scope);
      final page = (result as List).cast<Map>();
      setState(() {
        _earlier.addAll(page);
        _endOfHistory = page.length < 100;
      });
    } catch (_) {
      if (mounted && version == _historyVersion) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not load earlier invoices.')),
        );
      }
    } finally {
      if (mounted && version == _historyVersion) {
        setState(() => _loadingEarlier = false);
      }
    }
  }

  Future<void> _savePdf(Map invoice, {Map? creditNote, Map? correction}) async {
    if (_busy || ref.read(inventoryScopeProvider) != widget.scope) return;
    setState(() => _busy = true);
    try {
      final bytes = correction == null
          ? await buildInvoicePdf(invoice, creditNote: creditNote)
          : await buildInvoiceCorrectionPdf(invoice, correction);
      if (!mounted || ref.read(inventoryScopeProvider) != widget.scope) {
        return;
      }
      final number =
          ((creditNote?['number'] ?? invoice['invoiceNumber']) as String)
              .replaceAll('/', '-');
      await FilePicker.saveFile(
        fileName: switch ((correction, creditNote)) {
          (final Map addendum, _) =>
            'Correction-$number-${addendum['revision']}.pdf',
          (_, final Map _) => 'Credit-note-$number.pdf',
          _ => 'Invoice-$number.pdf',
        },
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

  Future<void> _issueTaxInvoice(Map invoice) async {
    final supplier = ref.read(currentWorkspaceProvider)?.organization;
    final buyer = invoice['gstBuyer'] as Map?;
    final details = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (_) => GstInvoiceDialog(
        invoice: invoice,
        defaults: {
          'sellerName': supplier?.legalName ?? supplier?.name,
          'sellerGstin': supplier?.gstin,
          'sellerAddress': supplier?.address,
          'buyerName': buyer?['name'] as String?,
          'buyerGstin': buyer?['gstin'] as String?,
          'buyerAddress': buyer?['address'] as String?,
        },
      ),
    );
    if (details == null) return;
    await _updateDraft('invoiceIssue', {
      'invoiceId': invoice['id'],
      'revision': invoice['revision'],
      'gst': details,
    }, 'Could not confirm issuance. Refresh the invoice.');
  }

  Future<void> _showCreditNotes(Map invoice) async {
    final selected = await showDialog<Map>(
      context: context,
      builder: (_) => _CreditNotesDialog(
        load: (after) async {
          final repository = ref.read(inventoryRepositoryProvider);
          repository.check(widget.scope);
          final result = await FirebaseCallableClient().call('invoiceList', {
            'organizationId': widget.scope.organizationId,
            'creditNotesFor': invoice['id'],
            'after': ?after,
          });
          repository.check(widget.scope);
          return result as Map;
        },
      ),
    );
    if (mounted && selected != null) {
      await _savePdf(invoice, creditNote: selected);
    }
  }

  Future<void> _prepareGstPortal(
    Map invoice, {
    bool standaloneEway = false,
  }) async {
    final request = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (_) =>
          GstPortalDialog(invoice: invoice, standaloneEway: standaloneEway),
    );
    if (request == null ||
        !mounted ||
        ref.read(inventoryScopeProvider) != widget.scope) {
      return;
    }
    try {
      final number = (invoice['invoiceNumber'] as String).replaceAll('/', '-');
      await FilePicker.saveFile(
        fileName:
            "${standaloneEway ? 'E-way-bill' : 'IRP'}-request-$number.json",
        mimeType: 'application/json',
        bytes: utf8.encode(const JsonEncoder.withIndent('  ').convert(request)),
      );
    } catch (_) {
      if (mounted) {
        AppSnackbar.error(context, 'Could not save the IRP request.');
      }
    }
  }

  Future<void> _reviewInputCredit({bool comparePurchases = true}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final file = await FilePicker.pickFile(
        dialogTitle: 'Open GSTR-2B JSON',
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (file == null || !mounted) return;
      final bytes = BytesBuilder(copy: false);
      await for (final chunk in file.readAsByteStream()) {
        if (bytes.length + chunk.length > 5 * 1024 * 1024) {
          throw const FormatException('Choose a GSTR-2B JSON up to 5 MB.');
        }
        bytes.add(chunk);
      }
      final statement = readGstr2b(utf8.decode(bytes.takeBytes()));
      if (statement.bills.isEmpty &&
          (comparePurchases || statement.otherSections.isEmpty)) {
        if (mounted) {
          AppSnackbar.info(context, 'No B2B bills in this statement.');
        }
        return;
      }
      if (!mounted) return;
      final repository = ref.read(inventoryRepositoryProvider);
      final client = FirebaseCallableClient();
      final matches = comparePurchases ? <Map>[] : null;
      for (
        var start = 0;
        matches != null && start < statement.bills.length;
        start += 50
      ) {
        repository.check(widget.scope);
        final rows = statement.bills
            .skip(start)
            .take(50)
            .map(
              (bill) => {
                for (final key in [
                  'supplierGstin',
                  'number',
                  'billDate',
                  'totalMinor',
                  'taxMinor',
                ])
                  key: bill[key],
              },
            )
            .toList();
        final result = await client.call('invoiceList', {
          'organizationId': widget.scope.organizationId,
          'gstInputCredit': {'gstin': statement.gstin, 'rows': rows},
        });
        if (!mounted) return;
        repository.check(widget.scope);
        final batch = (result as List).cast<Map>();
        if (batch.length != rows.length) {
          throw const FormatException(
            'The purchase review is incomplete. Try again.',
          );
        }
        matches.addAll(batch);
      }
      if (!mounted) return;
      repository.check(widget.scope);
      final summary = inputCreditReviewSummary(statement, matches);
      final scope = widget.scope;
      final save = await showDialog<bool>(
        context: context,
        builder: (context) => Consumer(
          builder: (context, ref, _) {
            if (ref.watch(inventoryScopeProvider) != scope ||
                !ref.watch(
                  hasPermissionProvider(AppPermission.cancelInvoice),
                )) {
              return AlertDialog(
                title: const Text('Invoice access changed'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Close'),
                  ),
                ],
              );
            }
            return GstInputCreditDialog(
              statement: statement,
              summary: summary,
              statementOnly: !comparePurchases,
            );
          },
        ),
      );
      if (!mounted ||
          save != true ||
          !ref.read(hasPermissionProvider(AppPermission.cancelInvoice))) {
        return;
      }
      repository.check(widget.scope);
      await FilePicker.saveFile(
        fileName:
            'NEXU-GSTR-2B-${comparePurchases ? 'review' : 'statement'}-${statement.period}.csv',
        mimeType: 'text/csv',
        bytes: utf8.encode(inputCreditReviewCsv(statement, matches)),
      );
    } on FormatException catch (error) {
      if (mounted) AppSnackbar.error(context, error.message);
    } on FirebaseFunctionsException catch (error) {
      if (mounted) {
        AppSnackbar.error(
          context,
          error.code == 'invalid-argument'
              ? error.message ?? 'Check the GSTR-2B file.'
              : 'Could not review the GSTR-2B statement.',
        );
      }
    } catch (_) {
      if (mounted) {
        AppSnackbar.error(context, 'Could not save the GSTR-2B review.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _invoiceHistoryStatus(Widget status) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          OutlinedButton.icon(
            onPressed: _busy
                ? null
                : () => _reviewInputCredit(comparePurchases: false),
            icon: const Icon(Icons.upload_file_outlined),
            label: const Text('Review GSTR-2B file'),
          ),
          const SizedBox(height: 16),
          status,
        ],
      ),
    ),
  );

  Future<void> _exportGstRegister({
    _GstRegisterReport report = _GstRegisterReport.outward,
    Gstr1Section? section,
  }) async {
    final hsn =
        report == _GstRegisterReport.hsnB2b ||
        report == _GstRegisterReport.hsnB2c;
    final gstr3b = report == _GstRegisterReport.gstr3b;
    final reportingSection =
        section != null ||
        hsn ||
        gstr3b ||
        report == _GstRegisterReport.documents;
    final today = IndiaBusinessTime.calendarTime(DateTime.now());
    final lastDate = DateTime(today.year, today.month, today.day);
    final period = await showAppDateRangePicker(
      context: context,
      firstDate: hsn ? DateTime(2025, 5) : DateTime(2017, 7),
      lastDate: lastDate,
      initialDateRange: DateTimeRange(
        start: DateTime(today.year, today.month),
        end: lastDate,
      ),
      helpText: gstr3b
          ? 'GSTR-3B reporting period'
          : reportingSection
          ? 'GSTR-1 reporting period'
          : 'GST register period',
    );
    if (!mounted ||
        period == null ||
        _busy ||
        ref.read(inventoryScopeProvider) != widget.scope) {
      return;
    }
    setState(() => _busy = true);
    try {
      final repository = ref.read(inventoryRepositoryProvider);
      final gstin = ref.read(currentWorkspaceProvider)?.organization.gstin;
      if (reportingSection && (gstin == null || gstin.trim().isEmpty)) {
        throw const FormatException(
          'Set the supplier GSTIN in Business Profile.',
        );
      }
      if ((section == Gstr1Section.b2cl || section == Gstr1Section.b2cs) &&
          period.start.isBefore(gstr1B2clThresholdChange) &&
          !period.end.isBefore(gstr1B2clThresholdChange)) {
        throw const FormatException(
          'Export July 2024 and earlier separately from August 2024 onward.',
        );
      }
      final start = IndiaBusinessTime.startOfDay(period.start);
      final end = IndiaBusinessTime.startOfDay(period.end)
          .add(const Duration(days: 1));
      final documents = <Map>[];
      final client = FirebaseCallableClient();
      String? after;
      do {
        repository.check(widget.scope);
        final page = await client.call('invoiceList', {
          'organizationId': widget.scope.organizationId,
          'gstRegister': {
            'start': start.millisecondsSinceEpoch,
            'end': end.millisecondsSinceEpoch,
            'after': ?after,
            if (section?.needsConsumerCreditOrigins ?? false)
              'includeConsumerCreditOrigins': true,
          },
        }) as Map;
        if (!mounted) return;
        repository.check(widget.scope);
        documents.addAll((page['documents'] as List).cast<Map>());
        after = page['next'] as String?;
        if (documents.length >= 10000 && after != null) {
          throw StateError('Choose a shorter period to export the register.');
        }
      } while (after != null);
      if (documents.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No GST documents in this period.')),
        );
        return;
      }
      final (fileName, csv) = switch (section) {
        final Gstr1Section kind => (
          'NEXU-GSTR1-${kind.name}.csv',
          gstr1OfflineCsv(
            documents,
            gstin: gstin!,
            section: kind,
            periodEnd: period.end,
          ),
        ),
        null => switch (report) {
          _GstRegisterReport.hsnB2b => (
            'NEXU-GSTR1-hsn-b2b.csv',
            gstHsnOfflineCsv(documents, gstin: gstin!, registered: true),
          ),
          _GstRegisterReport.hsnB2c => (
            'NEXU-GSTR1-hsn-b2c.csv',
            gstHsnOfflineCsv(documents, gstin: gstin!, registered: false),
          ),
          _GstRegisterReport.documents => (
            'NEXU-GSTR1-documents-issued.csv',
            gstIssuedDocumentsOfflineCsv(documents, gstin!),
          ),
          _GstRegisterReport.gstr3b => (
            'NEXU-GSTR3B-outward-${period.start.toIso8601String().substring(0, 10)}'
                '-to-${period.end.toIso8601String().substring(0, 10)}.csv',
            gstr3bOutwardCsv(documents, gstin: gstin!),
          ),
          _GstRegisterReport.review => (
            'NEXU-GST-return-review.csv',
            gstReturnReviewCsv(documents),
          ),
          _GstRegisterReport.outward => (
            'NEXU-outward-GST-register.csv',
            gstRegisterCsv(documents),
          ),
        },
      };
      await FilePicker.saveFile(
        fileName: fileName,
        mimeType: 'text/csv',
        bytes: utf8.encode(csv),
      );
    } on FirebaseFunctionsException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error.code == 'failed-precondition' &&
                      (section?.needsConsumerCreditOrigins ?? false)
                  ? 'Check the original invoices for the consumer credit notes.'
                  : error.code == 'invalid-argument'
                  ? 'Choose a GST register period of up to 366 days.'
                  : 'Could not load the GST register.',
            ),
          ),
        );
      }
    } on FormatException catch (error) {
      if (mounted) AppSnackbar.error(context, error.message);
    } on StateError catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save the GST register.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editDraft(Map invoice, {bool correction = false}) async {
    final previous = correction
        ? invoice['commercialCorrection'] as Map?
        : null;
    final fields = previous ?? invoice;
    var reference = fields['reference'] as String;
    var paymentTerms = fields['paymentTerms'] as String;
    var reason = '';
    final form = GlobalKey<FormState>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(
          correction ? 'Record commercial correction' : 'Edit invoice draft',
        ),
        scrollable: true,
        content: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (correction) ...[
                const Text(
                  'Record a corrected reference or payment terms as an addendum.',
                ),
                const SizedBox(height: 12),
              ],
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
              if (correction)
                TextFormField(
                  decoration: const InputDecoration(
                    labelText: 'Correction reason',
                  ),
                  maxLength: 500,
                  maxLines: 2,
                  onChanged: (value) => reason = value,
                  validator: (value) => (value?.trim().isEmpty ?? true)
                      ? 'Enter a reason.'
                      : null,
                ),
            ],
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
            child: const Text('Save details'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _updateDraft('invoiceEdit', {
      'invoiceId': invoice['id'],
      'revision': correction
          ? (previous == null ? 0 : previous['revision'])
          : invoice['revision'],
      'reference': reference,
      'paymentTerms': paymentTerms,
      if (correction) 'correctionReason': reason,
    }, 'Could not confirm the edit. Refresh the invoice before retrying.');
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
      if (mounted) _refreshHistory();
    } on FirebaseFunctionsException catch (failure) {
      if (mounted) {
        final message = switch (failure.code) {
          'invalid-argument' ||
          'failed-precondition' ||
          'already-exists' => failure.message ?? error,
          _ => error,
        };
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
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
          loading: () =>
              _invoiceHistoryStatus(const CircularProgressIndicator()),
          error: (_, _) => _invoiceHistoryStatus(
            AppErrorState(
              title: 'Invoices unavailable',
              onRetry: () => ref.invalidate(provider),
            ),
          ),
          data: (invoices) {
            final recentIds = invoices.map((invoice) => invoice['id']).toSet();
            final history = [
              ...invoices,
              ..._earlier.where((item) => !recentIds.contains(item['id'])),
            ];
            final visible = history.where((invoice) {
              final matchesStatus =
                  _status == null || invoice['status'] == _status;
              return matchesStatus &&
                  [
                    invoice['invoiceNumber'],
                    invoice['draftNumber'],
                    invoice['reference'],
                    invoice['buyerName'],
                  ].whereType<String>().any(
                    (value) => value.toLowerCase().contains(_query),
                  );
            });
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1000),
                child: RefreshIndicator(
                  onRefresh: () async {
                    _refreshHistory();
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
                        const AppSectionHeader(title: 'Invoice history'),
                      if (invoices.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        TextFormField(
                          initialValue: _query,
                          decoration: const InputDecoration(
                            labelText: 'Find invoices',
                            hintText: 'Number, buyer or reference',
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
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: PopupMenuButton<VoidCallback>(
                          enabled: !_busy,
                          tooltip: 'GST reports',
                          onSelected: (action) => action(),
                          itemBuilder: (_) => [
                            PopupMenuItem(
                              value: _exportGstRegister,
                              child: const Text('Export outward GST register'),
                            ),
                            PopupMenuItem(
                              value: () => _exportGstRegister(
                                report: _GstRegisterReport.review,
                              ),
                              child: const Text('Export GST return review'),
                            ),
                            PopupMenuItem(
                              value: () =>
                                  _exportGstRegister(section: Gstr1Section.b2b),
                              child: const Text('GSTR-1 B2B invoices CSV'),
                            ),
                            PopupMenuItem(
                              value: () => _exportGstRegister(
                                section: Gstr1Section.b2cl,
                              ),
                              child: const Text(
                                'GSTR-1 B2C large invoices CSV',
                              ),
                            ),
                            PopupMenuItem(
                              value: () => _exportGstRegister(
                                section: Gstr1Section.cdnr,
                              ),
                              child: const Text(
                                'GSTR-1 registered credit notes CSV',
                              ),
                            ),
                            PopupMenuItem(
                              value: () => _exportGstRegister(
                                section: Gstr1Section.b2cs,
                              ),
                              child: const Text(
                                'GSTR-1 B2C other supplies CSV',
                              ),
                            ),
                            PopupMenuItem(
                              value: () => _exportGstRegister(
                                section: Gstr1Section.cdnur,
                              ),
                              child: const Text(
                                'GSTR-1 B2C large credit notes CSV',
                              ),
                            ),
                            PopupMenuItem(
                              value: _reviewInputCredit,
                              child: const Text('Match GSTR-2B purchases'),
                            ),
                            PopupMenuItem(
                              value: () =>
                                  _reviewInputCredit(comparePurchases: false),
                              child: const Text('Review GSTR-2B file'),
                            ),
                            PopupMenuItem(
                              value: () => _exportGstRegister(
                                report: _GstRegisterReport.hsnB2b,
                              ),
                              child: const Text('GSTR-1 B2B HSN summary CSV'),
                            ),
                            PopupMenuItem(
                              value: () => _exportGstRegister(
                                report: _GstRegisterReport.hsnB2c,
                              ),
                              child: const Text('GSTR-1 B2C HSN summary CSV'),
                            ),
                            PopupMenuItem(
                              value: () => _exportGstRegister(
                                report: _GstRegisterReport.documents,
                              ),
                              child: const Text(
                                'GSTR-1 issued tax documents CSV',
                              ),
                            ),
                            PopupMenuItem(
                              value: () => _exportGstRegister(
                                report: _GstRegisterReport.gstr3b,
                              ),
                              child: const Text('GSTR-3B outward GST review'),
                            ),
                          ],
                          child: const Padding(
                            padding: EdgeInsets.symmetric(
                              vertical: 12,
                              horizontal: 8,
                            ),
                            child: Text('GST reports'),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      CreditCollectionRecovery(
                        scope: widget.scope,
                        onRecorded: _refreshHistory,
                      ),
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
                              if (invoice['replacesDraftNumber']
                                  case final String number)
                                ListTile(title: Text('Replaces draft $number')),
                              if (invoice['voidReason']
                                  case final String reason)
                                ListTile(
                                  title: const Text('Reason for voiding'),
                                  subtitle: Text(reason),
                                ),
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
                              if (invoice['status'] == 'issued')
                                TextButton(
                                  onPressed: _busy
                                      ? null
                                      : () => _editDraft(
                                          invoice,
                                          correction: true,
                                        ),
                                  child: const Text(
                                    'Record commercial correction',
                                  ),
                                ),
                              if (invoice['commercialCorrection']
                                  case final Map correction) ...[
                                ListTile(
                                  title: Text(
                                    "Commercial correction ${correction['revision']}",
                                  ),
                                  subtitle: Text(
                                    [
                                      "Reference ${correction['reference']}",
                                      "Payment terms ${correction['paymentTerms']}",
                                      "${correction['reason']}",
                                    ].join('\n'),
                                  ),
                                ),
                                TextButton(
                                  onPressed: _busy
                                      ? null
                                      : () => _savePdf(
                                          invoice,
                                          correction: correction,
                                        ),
                                  child: const Text('Save correction PDF'),
                                ),
                              ],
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
                              if (invoice['creditBalance'] case {
                                'paidMinor': final num paid,
                                'dueMinor': final num due,
                              }) ...[
                                ListTile(
                                  title: const Text('Credit sale balance'),
                                  subtitle: Text(
                                    'Collected ${MoneyUtils.format(paid.toInt())}'
                                    '\nDue ${MoneyUtils.format(due.toInt())}',
                                  ),
                                ),
                                if ((invoice['saleId'] ?? invoice['id'])
                                    case final String id when due > 0)
                                  Align(
                                    alignment: AlignmentDirectional.centerStart,
                                    child: CreditCollectionButton(
                                      key: ValueKey(id),
                                      scope: widget.scope,
                                      saleId: id,
                                      outstanding: due.toInt(),
                                      onRecorded: _refreshHistory,
                                    ),
                                  ),
                              ],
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
                              if (invoice['gst'] case final Map gst)
                                ListTile(
                                  title: const Text('GST tax invoice'),
                                  subtitle: Text(
                                    "${gst['placeOfSupply']} (${gst['stateCode']})"
                                    "\n${gst['interstate'] == true ? 'IGST' : "CGST + ${gst['localTax']}"}",
                                  ),
                                ),
                              if (invoice['gst'] case {'buyerGstin': String()}
                                  when invoice['status'] == 'issued')
                                Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: TextButton(
                                    onPressed: _busy
                                        ? null
                                        : () => _prepareGstPortal(invoice),
                                    child: const Text('Prepare IRP request'),
                                  ),
                                ),
                              if (invoice['gst'] case Map()
                                  when invoice['status'] == 'issued')
                                Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: TextButton(
                                    onPressed: _busy
                                        ? null
                                        : () => _prepareGstPortal(
                                            invoice,
                                            standaloneEway: true,
                                          ),
                                    child: const Text(
                                      'Prepare e-way bill request',
                                    ),
                                  ),
                                ),
                              if (invoice['status'] == 'issued' &&
                                  (invoice['creditNoteCount'] as num? ?? 0) > 0)
                                Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: TextButton(
                                    onPressed: _busy
                                        ? null
                                        : () => _showCreditNotes(invoice),
                                    child: const Text('View credit notes'),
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
                                          : () => _issueTaxInvoice(invoice),
                                      child: const Text(
                                        'Issue GST tax invoice',
                                      ),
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
                      if (history.lastOrNull?['id'] case final String cursor
                          when !_endOfHistory && invoices.length == 100)
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton(
                            onPressed: _loadingEarlier
                                ? null
                                : () => _loadEarlier(cursor),
                            child: Text(
                              _loadingEarlier
                                  ? 'Loading earlier invoices…'
                                  : 'Load earlier invoices',
                            ),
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

class _CreditNotesDialog extends StatefulWidget {
  const _CreditNotesDialog({required this.load});

  final Future<Map> Function(String? after) load;

  @override
  State<_CreditNotesDialog> createState() => _CreditNotesDialogState();
}

class _CreditNotesDialogState extends State<_CreditNotesDialog> {
  final _notes = <Map>[];
  String? _next;
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final page = await widget.load(_next);
      if (!mounted) return;
      setState(() {
        _notes.addAll((page['notes'] as List).cast<Map>());
        _next = page['next'] as String?;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Credit notes'),
      scrollable: true,
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final note in _notes)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(note['number'].toString()),
                subtitle: Text(
                  "${note['productName']} · ${MoneyUtils.format((note['amountMinor'] as num).toInt())}",
                ),
                trailing: IconButton(
                  tooltip: 'Save credit note PDF',
                  onPressed: () => Navigator.pop(context, note),
                  icon: const Icon(Icons.download_outlined),
                ),
              ),
            if (_loading) const LinearProgressIndicator(),
            if (_failed) ...[
              const Text('Could not load credit notes.'),
              TextButton(onPressed: _load, child: const Text('Retry')),
            ] else if (!_loading && _next != null)
              TextButton(onPressed: _load, child: const Text('Load more')),
            if (!_loading && !_failed && _notes.isEmpty)
              const Text('No credit notes for this invoice.'),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }
}
