import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/app_snackbar.dart';

import '../../../../core/database/models/database_failure.dart';

import '../../domain/models/business_type.dart';
import '../../domain/models/business_validators.dart';
import '../../domain/models/organization.dart';
import '../../domain/models/workspace_access.dart';

import '../providers/workspace_provider.dart';
import '../providers/workspace_repository_provider.dart';

class BusinessProfileScreen extends ConsumerWidget {
  const BusinessProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final workspace = ref.watch(currentWorkspaceProvider);

    if (workspace == null || !workspace.isAccessible) {
      return Scaffold(
        appBar: AppBar(title: const Text('Business settings')),
        body: const Center(child: Text('Workspace unavailable.')),
      );
    }

    return _BusinessProfileForm(
      key: ValueKey(
        '${workspace.member.userId}:'
        '${workspace.organizationId}',
      ),
      workspace: workspace,
    );
  }
}

class _BusinessProfileForm extends ConsumerStatefulWidget {
  final WorkspaceAccess workspace;

  const _BusinessProfileForm({super.key, required this.workspace});

  @override
  ConsumerState<_BusinessProfileForm> createState() =>
      _BusinessProfileFormState();
}

class _BusinessProfileFormState extends ConsumerState<_BusinessProfileForm> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _name;
  late final TextEditingController _legalName;
  late final TextEditingController _email;
  late final TextEditingController _phone;
  late final TextEditingController _address;
  late final TextEditingController _gstin;

  late BusinessType _businessType;
  late Organization _original;

  bool _saving = false;
  bool _dirty = false;

  Organization get _organization => widget.workspace.organization;

  bool get _canEdit =>
      widget.workspace.member.isOwner || widget.workspace.member.isAdmin;

  @override
  void initState() {
    super.initState();

    final organization = _original = _organization;

    _name = TextEditingController(text: organization.name);

    _legalName = TextEditingController(text: organization.legalName ?? '');

    _email = TextEditingController(text: organization.email ?? '');

    _phone = TextEditingController(text: organization.phone ?? '');

    _address = TextEditingController(text: organization.address ?? '');

    _gstin = TextEditingController(text: organization.gstin ?? '');

    _businessType = organization.businessType;
  }

  @override
  void didUpdateWidget(covariant _BusinessProfileForm oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (!_dirty && !_saving) {
      final organization = _original = _organization;

      _name.text = organization.name;
      _legalName.text = organization.legalName ?? '';
      _email.text = organization.email ?? '';
      _phone.text = organization.phone ?? '';
      _address.text = organization.address ?? '';
      _gstin.text = organization.gstin ?? '';

      _businessType = organization.businessType;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _legalName.dispose();
    _email.dispose();
    _phone.dispose();
    _address.dispose();
    _gstin.dispose();

    super.dispose();
  }

  String? _optional(String value) {
    final text = value.trim();

    return text.isEmpty ? null : text;
  }

  void _markDirty(String value) {
    if (!_dirty) {
      setState(() => _dirty = true);
    }
  }

  Future<void> _save() async {
    if (_saving || !_canEdit || !_dirty) return;

    FocusScope.of(context).unfocus();

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    // Recheck current workspace before saving.
    final current = ref.read(currentWorkspaceProvider);

    if (current == null ||
        !current.isAccessible ||
        current.organizationId != widget.workspace.organizationId ||
        current.member.userId != widget.workspace.member.userId ||
        !(current.member.isOwner || current.member.isAdmin)) {
      AppSnackbar.error(
        context,
        'You no longer have permission '
        'to edit this business.',
      );

      return;
    }

    setState(() => _saving = true);

    try {
      final original = current.organization;

      final updated = Organization(
        id: original.id,
        ownerId: original.ownerId,

        name: _name.text.trim(),

        legalName: _optional(_legalName.text),

        businessType: _businessType,

        email: _optional(_email.text),

        phone: _optional(_phone.text),

        address: _optional(_address.text),

        gstin: _optional(_gstin.text.toUpperCase()),

        currency: original.currency,
        country: original.country,
        timezone: original.timezone,

        status: original.status,

        createdAt: original.createdAt,
        updatedAt: original.updatedAt,

        schemaVersion: original.schemaVersion,
      );

      final repository = ref.read(organizationRepositoryProvider);

      await repository.updateOrganization(updated, original: _original);

      if (!mounted) return;

      final active = ref.read(currentWorkspaceProvider);

      if (active == null ||
          active.organizationId != original.id ||
          active.member.userId != current.member.userId) {
        return;
      }

      setState(() => _dirty = false);

      AppSnackbar.success(context, 'Business profile updated successfully.');

      Navigator.of(context).pop();
    } on DatabaseFailure catch (error) {
      if (!mounted) return;

      AppSnackbar.error(context, error.message);
    } catch (_) {
      if (!mounted) return;

      AppSnackbar.error(context, 'Unable to update business profile.');
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final editable = _canEdit && !_saving;

    return PopScope<Object?>(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Business settings'),
          centerTitle: true,
        ),

        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),

              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.all(24),

                child: Form(
                  key: _formKey,

                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,

                    children: [
                      _buildBusinessHeader(context),

                      const SizedBox(height: 28),

                      if (!_canEdit) ...[
                        _buildReadOnlyNotice(context),

                        const SizedBox(height: 24),
                      ],

                      _sectionTitle(context, 'Business identity'),

                      const SizedBox(height: 16),

                      AppTextField(
                        controller: _name,
                        label: 'Business name',
                        prefixIcon: LucideIcons.building2,
                        enabled: editable,
                        maxLength: 100,
                        validator: BusinessValidators.businessName,
                        onChanged: _markDirty,
                      ),

                      const SizedBox(height: 16),

                      AppTextField(
                        controller: _legalName,
                        label: 'Legal name (optional)',
                        prefixIcon: LucideIcons.fileText,
                        enabled: editable,
                        maxLength: 200,
                        validator: BusinessValidators.legalName,
                        onChanged: _markDirty,
                      ),

                      const SizedBox(height: 16),

                      Text(
                        'Business category',
                        style: theme.textTheme.titleSmall,
                      ),

                      const SizedBox(height: 12),

                      Wrap(
                        spacing: 8,
                        runSpacing: 8,

                        children: BusinessType.values.map((type) {
                          return ChoiceChip(
                            label: Text(type.label),

                            selected: _businessType == type,

                            onSelected: editable
                                ? (selected) {
                                    if (!selected) return;

                                    setState(() {
                                      _businessType = type;
                                      _dirty = true;
                                    });
                                  }
                                : null,
                          );
                        }).toList(),
                      ),

                      const SizedBox(height: 32),

                      _sectionTitle(context, 'Contact & taxation'),

                      const SizedBox(height: 16),

                      AppTextField(
                        controller: _email,
                        label: 'Business email',
                        prefixIcon: LucideIcons.mail,
                        enabled: editable,
                        keyboardType: TextInputType.emailAddress,
                        validator: BusinessValidators.email,
                        onChanged: _markDirty,
                      ),

                      const SizedBox(height: 16),

                      AppTextField(
                        controller: _phone,
                        label: 'Phone number',
                        prefixIcon: LucideIcons.phone,
                        enabled: editable,
                        keyboardType: TextInputType.phone,
                        validator: BusinessValidators.phone,
                        onChanged: _markDirty,
                      ),

                      const SizedBox(height: 16),

                      AppTextField(
                        controller: _address,
                        label: 'Business address',
                        prefixIcon: LucideIcons.mapPin,
                        enabled: editable,
                        maxLines: 3,
                        validator: BusinessValidators.address,
                        onChanged: _markDirty,
                      ),

                      const SizedBox(height: 16),

                      AppTextField(
                        controller: _gstin,
                        label: 'GSTIN (optional)',
                        prefixIcon: LucideIcons.fileText,
                        enabled: editable,
                        maxLength: 15,
                        validator: BusinessValidators.gstin,
                        onChanged: _markDirty,
                      ),

                      const SizedBox(height: 32),

                      _sectionTitle(context, 'Workspace preferences'),

                      const SizedBox(height: 16),

                      Card(
                        margin: EdgeInsets.zero,

                        child: Padding(
                          padding: const EdgeInsets.all(20),

                          child: Column(
                            children: [
                              _preference(
                                context,
                                'Currency',
                                _organization.currency,
                              ),

                              const Divider(),

                              _preference(
                                context,
                                'Country',
                                _organization.country,
                              ),

                              const Divider(),

                              _preference(
                                context,
                                'Time zone',
                                _organization.timezone,
                              ),

                              const Divider(),

                              _preference(
                                context,
                                'Your role',
                                widget.workspace.roleLabel,
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 16),

                      Text(
                        'Workspace preferences are '
                        'currently read-only.',

                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),

                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),

        bottomNavigationBar: _canEdit
            ? SafeArea(
                top: false,

                child: Padding(
                  padding: const EdgeInsets.all(20),

                  child: AppButton(
                    label: 'Save changes',
                    icon: LucideIcons.save,
                    type: AppButtonType.gradient,
                    isLoading: _saving,

                    onPressed: _saving || !_dirty ? null : _save,
                  ),
                ),
              )
            : null,
      ),
    );
  }

  Widget _buildBusinessHeader(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Card(
      margin: EdgeInsets.zero,

      child: Padding(
        padding: const EdgeInsets.all(28),

        child: Column(
          children: [
            Container(
              width: 84,
              height: 84,

              alignment: Alignment.center,

              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [colors.primary, colors.secondary],
                ),

                borderRadius: BorderRadius.circular(24),
              ),

              child: Text(
                _organization.initials,

                style: theme.textTheme.headlineMedium?.copyWith(
                  color: colors.onPrimary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),

            const SizedBox(height: 20),

            Text(
              _organization.name,
              textAlign: TextAlign.center,

              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),

            const SizedBox(height: 6),

            Text(
              _organization.businessType.label,
              style: theme.textTheme.bodyMedium,
            ),

            const SizedBox(height: 16),

            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,

              children: [
                Icon(LucideIcons.shieldCheck, color: colors.primary, size: 18),

                Text(
                  'Active workspace',
                  textAlign: TextAlign.center,

                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.primary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String title) {
    return Text(
      title,

      style: Theme.of(context).textTheme.titleLarge
          ?.copyWith(fontWeight: FontWeight.w700),
    );
  }

  Widget _preference(BuildContext context, String label, String value) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),

      child: Row(
        children: [
          Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),

          const SizedBox(width: 12),

          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,

              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReadOnlyNotice(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(16),

      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: 0.08),

        borderRadius: BorderRadius.circular(16),
      ),

      child: Row(
        children: [
          Icon(LucideIcons.lock, color: colors.primary),

          const SizedBox(width: 12),

          const Expanded(
            child: Text(
              'You have read-only access to '
              'this business profile.',
            ),
          ),
        ],
      ),
    );
  }
}
