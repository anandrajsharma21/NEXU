import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/security/app_permission.dart';
import '../../../core/services/firebase_environment.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../workspace/presentation/providers/workspace_provider.dart';
import '../domain/models/supplier.dart';
import '../domain/repositories/supplier_repository.dart';
import 'providers/supplier_provider.dart';

class SuppliersScreen extends ConsumerWidget {
  const SuppliersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scope = ref.watch(supplierScopeProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Suppliers')),
      body: SafeArea(
        child: scope == null
            ? const Center(child: Text('Supplier access is required.'))
            : _SupplierList(key: ValueKey(scope), scope: scope),
      ),
    );
  }
}

class _SupplierList extends ConsumerStatefulWidget {
  const _SupplierList({super.key, required this.scope});
  final SupplierScope scope;

  @override
  ConsumerState<_SupplierList> createState() => _SupplierListState();
}

class _SupplierListState extends ConsumerState<_SupplierList> {
  SupplierScope get scope => widget.scope;
  String query = '';
  String filter = 'active';

  Future<void> open(BuildContext context, {Supplier? supplier, bool archive = false}) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _SupplierDialog(scope: scope, supplier: supplier, archive: archive),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(suppliersProvider(scope));
    final create = ref.watch(hasPermissionProvider(AppPermission.createSupplier));
    final edit = ref.watch(hasPermissionProvider(AppPermission.editSupplier));
    final archive = ref.watch(hasPermissionProvider(AppPermission.deleteSupplier));
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 950),
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const AppSectionHeader(title: 'Supplier directory',
                subtitle: 'Manage your business contacts'),
            const SizedBox(height: 16),
            if (create)
              Align(
                alignment: Alignment.centerLeft,
                child: AppButton(label: 'Add supplier', icon: Icons.add_rounded,
                    isFullWidth: false, onPressed: () => open(context)),
              ),
            const SizedBox(height: 16),
            TextField(
              decoration: const InputDecoration(labelText: 'Search loaded suppliers', prefixIcon: Icon(Icons.search)),
              onChanged: (value) => setState(() => query = value.trim().toLowerCase()),
            ),
            const SizedBox(height: 12),
            Wrap(spacing: 8, children: [
              for (final status in ['active', 'archived', 'all'])
                ChoiceChip(label: Text(status[0].toUpperCase() + status.substring(1)),
                  selected: filter == status,
                  onSelected: (_) => setState(() => filter = status)),
            ]),
            const SizedBox(height: 12),
            if (state.asData?.value.skipped case final count? when count > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  count == 1
                      ? 'One supplier record could not be read.'
                      : '$count supplier records could not be read.',
                ),
              ),
            state.when(
              skipLoadingOnRefresh: false,
              loading: () => const LinearProgressIndicator(),
              error: (_, _) => AppErrorState(title: 'Suppliers unavailable',
                  onRetry: () => ref.invalidate(suppliersProvider(scope))),
              data: (records) {
                final visible = records.items.where((c) =>
                  (filter == 'all' || c.isArchived == (filter == 'archived')) &&
                  [c.name, c.contactPerson, c.email, c.phone, c.gstin].whereType<String>()
                    .any((v) => v.toLowerCase().contains(query))).toList();
                return visible.isEmpty
                  ? const AppCard(child: AppEmptyState(icon: Icons.people_outline,
                      title: 'No matching suppliers',
                      description: 'Try another filter or search. A server connection is required.'))
                  : Column(children: [
                      const Text('Showing up to 100 suppliers'),
                      for (final supplier in visible)
                        AppDirectoryCard(
                          name: supplier.name,
                          onOpen: () => showDialog<void>(context: context, builder: (_) => _SupplierProfile(scope: scope, id: supplier.id)),
                          details: [
                            if (supplier.phone != null) supplier.phone!,
                            if (supplier.email != null) supplier.email!,
                            if (supplier.isArchived) 'Archived',
                          ],
                          onEdit: edit && !supplier.isArchived ? () => open(context, supplier: supplier) : null,
                          onArchive: archive && !supplier.isArchived ? () => open(context, supplier: supplier, archive: true) : null,
                        ),
                    ]);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _SupplierDialog extends ConsumerStatefulWidget {
  const _SupplierDialog({required this.scope, this.supplier, required this.archive});
  final SupplierScope scope;
  final Supplier? supplier;
  final bool archive;

  @override
  ConsumerState<_SupplierDialog> createState() => _SupplierDialogState();
}

class _SupplierDialogState extends ConsumerState<_SupplierDialog> {
  final form = GlobalKey<FormState>();
  late final Map<String, TextEditingController> fields;
  late final String id = widget.supplier?.id ?? _newId();
  late final String requestId = _newId();
  bool busy = false;
  bool attempted = false;
  String? error;
  Supplier? pending;

  @override
  void initState() {
    super.initState();
    final c = widget.supplier;
    fields = {
      'Name': TextEditingController(text: c?.name),
      'Contact person': TextEditingController(text: c?.contactPerson),
      'Email': TextEditingController(text: c?.email),
      'Phone': TextEditingController(text: c?.phone),
      'Billing address': TextEditingController(text: c?.billingAddress),
      'GSTIN': TextEditingController(text: c?.gstin),
      'Notes': TextEditingController(text: c?.notes),
    };
  }

  String _newId() =>
      FirebaseEnvironment.firestore.collection('organizations').doc().id;

  @override
  void dispose() {
    for (final field in fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  String? value(String key) {
    final text = fields[key]!.text.trim();
    return text.isEmpty ? null : text;
  }

  AppPermission get permission => widget.archive ? AppPermission.deleteSupplier :
      widget.supplier == null ? AppPermission.createSupplier : AppPermission.editSupplier;

  Future<void> save() async {
    if (busy || ref.read(supplierScopeProvider) != widget.scope ||
        !ref.read(hasPermissionProvider(permission))) {
      return;
    }
    if (!widget.archive && !(form.currentState?.validate() ?? false)) {
      return;
    }
    try {
      final now = DateTime.now().toUtc();
      final old = widget.supplier;
      final supplier = pending ?? (widget.archive ? old! : Supplier(
        id: id, organizationId: widget.scope.organizationId,
        name: value('Name') ?? '', contactPerson: value('Contact person'),
        email: value('Email'), phone: value('Phone'),
        billingAddress: value('Billing address'), gstin: value('GSTIN')?.toUpperCase(),
        notes: value('Notes'), createdBy: old?.createdBy ?? widget.scope.userId,
        createdAt: old?.createdAt ?? now, updatedAt: now,
        version: old?.version ?? 1,
      ));
      SupplierValidators.validate(supplier);
      setState(() { busy = true; attempted = true; error = null; pending = supplier; });
      final repo = ref.read(supplierRepositoryProvider);
      if (widget.archive) {
        await repo.archive(widget.scope, supplier, requestId);
      } else if (old == null) {
        await repo.create(widget.scope, supplier, requestId);
      } else {
        await repo.edit(widget.scope, supplier, requestId);
      }
      if (mounted) {
        Navigator.of(context).pop();
      }
    } on FormatException {
      if (mounted) {
        setState(() { error = 'Check the supplier details.'; });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          error = 'Unable to confirm the operation. Retry unchanged or close and refresh.';
        });
      }
    } finally {
      if (mounted) {
        setState(() { busy = false; });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final allowed =
        ref.watch(supplierScopeProvider) == widget.scope &&
        ref.watch(hasPermissionProvider(permission));
    return PopScope(
      canPop: !busy,
      child: AppFormDialog(
        title: widget.archive
            ? 'Archive supplier'
            : widget.supplier == null
            ? 'Add supplier'
            : 'Edit supplier',
        content: !allowed
            ? const Text('Workspace or permissions changed. Close this dialog.')
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (widget.archive)
                    const Text(
                      'Archive this supplier? Existing records will be retained.',
                    )
                  else
                    Form(
                      key: form,
                      child: AppFormLayout(
                        children: [
                          for (final entry in fields.entries)
                            TextFormField(
                              controller: entry.value,
                              enabled: !attempted,
                              keyboardType: switch (entry.key) {
                                'Email' => TextInputType.emailAddress,
                                'Phone' => TextInputType.phone,
                                _ => TextInputType.text,
                              },
                              decoration: InputDecoration(labelText: entry.key),
                              validator: (text) =>
                                  entry.key == 'Name' &&
                                      (text == null || text.trim().isEmpty)
                                  ? 'Name is required'
                                  : null,
                            ),
                        ],
                      ),
                    ),
                  if (error != null)
                    Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                ],
              ),
        actions: [
          TextButton(
            onPressed: busy ? null : () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
          FilledButton(
            onPressed: busy || !allowed ? null : save,
            child: Text(
              busy
                  ? 'Saving…'
                  : attempted
                  ? 'Retry'
                  : widget.archive
                  ? 'Archive'
                  : 'Save',
            ),
          ),
        ],
      ),
    );
  }
}

class _SupplierProfile extends ConsumerWidget {
  const _SupplierProfile({required this.scope, required this.id});
  final SupplierScope scope;
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final allowed = ref.watch(supplierScopeProvider) == scope;
    final items = allowed
        ? ref.watch(suppliersProvider(scope)).asData?.value.items
        : null;
    Supplier? selected;
    for (final supplier in items ?? const <Supplier>[]) {
      if (supplier.id == id) selected = supplier;
    }
    final c = selected;
    return AppFormDialog(
      title: c?.name ?? 'Supplier profile',
      content: c == null
          ? const Text('Supplier information unavailable.')
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(c.isArchived ? 'Archived' : 'Active'),
                for (final entry in {
                  'Contact person': c.contactPerson,
                  'Email': c.email,
                  'Phone': c.phone,
                  'Billing address': c.billingAddress,
                  'GSTIN': c.gstin,
                  'Notes': c.notes,
                }.entries)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(entry.key),
                    subtitle: Text(entry.value ?? 'Not provided'),
                  ),
              ],
            ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }
}
