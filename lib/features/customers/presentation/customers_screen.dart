import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/security/app_permission.dart';
import '../../../core/services/firebase_environment.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../workspace/presentation/providers/workspace_provider.dart';
import '../domain/models/customer.dart';
import '../domain/repositories/customer_repository.dart';
import 'providers/customer_provider.dart';

class CustomersScreen extends ConsumerWidget {
  const CustomersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scope = ref.watch(customerScopeProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Customers')),
      body: SafeArea(
        child: scope == null
            ? const Center(child: Text('Customer access is required.'))
            : _CustomerList(key: ValueKey(scope), scope: scope),
      ),
    );
  }
}

class _CustomerList extends ConsumerStatefulWidget {
  const _CustomerList({super.key, required this.scope});
  final CustomerScope scope;

  @override
  ConsumerState<_CustomerList> createState() => _CustomerListState();
}

class _CustomerListState extends ConsumerState<_CustomerList> {
  CustomerScope get scope => widget.scope;
  String query = '';
  String filter = 'active';

  Future<void> open(BuildContext context, {Customer? customer, bool archive = false}) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _CustomerDialog(scope: scope, customer: customer, archive: archive),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(customersProvider(scope));
    final create = ref.watch(hasPermissionProvider(AppPermission.createCustomer));
    final edit = ref.watch(hasPermissionProvider(AppPermission.editCustomer));
    final archive = ref.watch(hasPermissionProvider(AppPermission.deleteCustomer));
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 950),
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const AppSectionHeader(title: 'Customer directory',
                subtitle: 'Manage your business contacts'),
            const SizedBox(height: 16),
            if (create)
              Align(
                alignment: Alignment.centerLeft,
                child: AppButton(label: 'Add customer', icon: Icons.add_rounded,
                    isFullWidth: false, onPressed: () => open(context)),
              ),
            const SizedBox(height: 16),
            TextField(
              decoration: const InputDecoration(labelText: 'Search loaded customers', prefixIcon: Icon(Icons.search)),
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
                      ? 'One customer record could not be read.'
                      : '$count customer records could not be read.',
                ),
              ),
            state.when(
              skipLoadingOnRefresh: false,
              loading: () => const LinearProgressIndicator(),
              error: (_, _) => AppErrorState(title: 'Customers unavailable',
                  onRetry: () => ref.invalidate(customersProvider(scope))),
              data: (records) {
                final visible = records.items.where((c) =>
                  (filter == 'all' || c.isArchived == (filter == 'archived')) &&
                  [c.name, c.contactPerson, c.email, c.phone, c.gstin].whereType<String>()
                    .any((v) => v.toLowerCase().contains(query))).toList();
                return visible.isEmpty
                  ? const AppCard(child: AppEmptyState(icon: Icons.people_outline,
                      title: 'No matching customers',
                      description: 'Try another filter or search. A server connection is required.'))
                  : Column(children: [
                      const Text('Showing up to 100 customers'),
                      for (final customer in visible)
                        AppDirectoryCard(
                          name: customer.name,
                          onOpen: () => showDialog<void>(context: context, builder: (_) => _CustomerProfile(scope: scope, id: customer.id)),
                          details: [
                            if (customer.phone != null) customer.phone!,
                            if (customer.email != null) customer.email!,
                            if (customer.isArchived) 'Archived',
                          ],
                          onEdit: edit && !customer.isArchived ? () => open(context, customer: customer) : null,
                          onArchive: archive && !customer.isArchived ? () => open(context, customer: customer, archive: true) : null,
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

class _CustomerDialog extends ConsumerStatefulWidget {
  const _CustomerDialog({required this.scope, this.customer, required this.archive});
  final CustomerScope scope;
  final Customer? customer;
  final bool archive;

  @override
  ConsumerState<_CustomerDialog> createState() => _CustomerDialogState();
}

class _CustomerDialogState extends ConsumerState<_CustomerDialog> {
  final form = GlobalKey<FormState>();
  late final Map<String, TextEditingController> fields;
  late final String id = widget.customer?.id ?? _newId();
  late final String requestId = _newId();
  bool busy = false;
  bool attempted = false;
  String? error;
  Customer? pending;

  @override
  void initState() {
    super.initState();
    final c = widget.customer;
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

  AppPermission get permission => widget.archive ? AppPermission.deleteCustomer :
      widget.customer == null ? AppPermission.createCustomer : AppPermission.editCustomer;

  Future<void> save() async {
    if (busy || ref.read(customerScopeProvider) != widget.scope ||
        !ref.read(hasPermissionProvider(permission))) {
      return;
    }
    if (!widget.archive && !(form.currentState?.validate() ?? false)) {
      return;
    }
    try {
      final now = DateTime.now().toUtc();
      final old = widget.customer;
      final customer = pending ?? (widget.archive ? old! : Customer(
        id: id, organizationId: widget.scope.organizationId,
        name: value('Name') ?? '', contactPerson: value('Contact person'),
        email: value('Email'), phone: value('Phone'),
        billingAddress: value('Billing address'), gstin: value('GSTIN')?.toUpperCase(),
        notes: value('Notes'), createdBy: old?.createdBy ?? widget.scope.userId,
        createdAt: old?.createdAt ?? now, updatedAt: now,
        version: old?.version ?? 1,
      ));
      CustomerValidators.validate(customer);
      setState(() { busy = true; attempted = true; error = null; pending = customer; });
      final repo = ref.read(customerRepositoryProvider);
      if (widget.archive) {
        await repo.archive(widget.scope, customer, requestId);
      } else if (old == null) {
        await repo.create(widget.scope, customer, requestId);
      } else {
        await repo.edit(widget.scope, customer, requestId);
      }
      if (mounted) {
        Navigator.of(context).pop();
      }
    } on FormatException {
      if (mounted) {
        setState(() { error = 'Check the customer details.'; });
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
        ref.watch(customerScopeProvider) == widget.scope &&
        ref.watch(hasPermissionProvider(permission));
    return PopScope(
      canPop: !busy,
      child: AppFormDialog(
        title: widget.archive
            ? 'Archive customer'
            : widget.customer == null
            ? 'Add customer'
            : 'Edit customer',
        content: !allowed
            ? const Text('Workspace or permissions changed. Close this dialog.')
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (widget.archive)
                    const Text(
                      'Archive this customer? Existing records will be retained.',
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

class _CustomerProfile extends ConsumerWidget {
  const _CustomerProfile({required this.scope, required this.id});
  final CustomerScope scope;
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final allowed = ref.watch(customerScopeProvider) == scope;
    final items = allowed
        ? ref.watch(customersProvider(scope)).asData?.value.items
        : null;
    Customer? selected;
    for (final customer in items ?? const <Customer>[]) {
      if (customer.id == id) selected = customer;
    }
    final c = selected;
    return AppFormDialog(
      title: c?.name ?? 'Customer profile',
      content: c == null
          ? const Text('Customer information unavailable.')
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
