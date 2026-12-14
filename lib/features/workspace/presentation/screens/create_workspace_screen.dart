import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/app_dialog.dart';
import '../../../../core/widgets/app_snackbar.dart';

import '../../domain/models/business_type.dart';
import '../../domain/models/business_validators.dart';

import '../controllers/workspace_controller.dart';

class CreateWorkspaceScreen extends ConsumerStatefulWidget {
  final ValueChanged<String> onWorkspaceCreated;

  const CreateWorkspaceScreen({super.key, required this.onWorkspaceCreated});

  @override
  ConsumerState<CreateWorkspaceScreen> createState() =>
      _CreateWorkspaceScreenState();
}

class _CreateWorkspaceScreenState extends ConsumerState<CreateWorkspaceScreen> {
  final _identityKey = GlobalKey<FormState>();
  final _detailsKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _legalNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _gstinController = TextEditingController();

  BusinessType? _businessType;

  int _step = 0;

  bool _submitting = false;
  bool _completed = false;
  bool _allowPop = false;

  static const _titles = [
    'Business identity',
    'Business details',
    'Review & create',
  ];

  static const _descriptions = [
    'Letâ€™s start with the basics of your business.',
    'Add your business contact and tax information.',
    'Review your information before creating your workspace.',
  ];

  static const _icons = [
    LucideIcons.building2,
    LucideIcons.contact,
    LucideIcons.clipboardCheck,
  ];

  @override
  void dispose() {
    _nameController.dispose();
    _legalNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _gstinController.dispose();

    super.dispose();
  }

  String? _optional(String value) {
    final text = value.trim();

    return text.isEmpty ? null : text;
  }

  bool get _hasChanges =>
      _nameController.text.isNotEmpty ||
      _legalNameController.text.isNotEmpty ||
      _emailController.text.isNotEmpty ||
      _phoneController.text.isNotEmpty ||
      _addressController.text.isNotEmpty ||
      _gstinController.text.isNotEmpty ||
      _businessType != null;

  void _next() {
    if (_submitting || _completed) return;

    FocusScope.of(context).unfocus();

    if (_step == 0) {
      if (!(_identityKey.currentState?.validate() ?? false)) {
        return;
      }

      if (_businessType == null) {
        AppSnackbar.warning(context, 'Please select your business type.');

        return;
      }
    }

    if (_step == 1) {
      if (!(_detailsKey.currentState?.validate() ?? false)) {
        return;
      }
    }

    if (_step < 2) {
      setState(() => _step++);
    }
  }

  Future<void> _back() async {
    if (_submitting || _completed) return;

    FocusScope.of(context).unfocus();

    if (_step > 0) {
      setState(() => _step--);
      return;
    }

    if (_hasChanges) {
      final confirmed = await AppDialog.confirm(
        context,
        title: 'Discard business details?',
        message: 'Your unsaved information will be lost.',
        confirmLabel: 'Discard',
        cancelLabel: 'Keep editing',
        isDanger: true,
      );

      if (!confirmed || !mounted) return;
    }

    if (!mounted) return;

    setState(() => _allowPop = true);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Navigator.of(context).maybePop();
      }
    });
  }

  Future<void> _createWorkspace() async {
    if (_submitting || _completed || _businessType == null) {
      return;
    }

    FocusScope.of(context).unfocus();

    final identityError =
        BusinessValidators.businessName(_nameController.text) ??
        BusinessValidators.legalName(_legalNameController.text);

    if (identityError != null) {
      setState(() => _step = 0);

      AppSnackbar.error(context, identityError);

      return;
    }

    final detailsError =
        BusinessValidators.email(_emailController.text) ??
        BusinessValidators.phone(_phoneController.text) ??
        BusinessValidators.address(_addressController.text) ??
        BusinessValidators.gstin(_gstinController.text);

    if (detailsError != null) {
      setState(() => _step = 1);

      AppSnackbar.error(context, detailsError);

      return;
    }

    setState(() => _submitting = true);

    try {
      final controller = ref.read(workspaceControllerProvider.notifier);

      final organizationId = await controller.createWorkspace(
        name: _nameController.text.trim(),
        businessType: _businessType!,
        legalName: _optional(_legalNameController.text),
        email: _optional(_emailController.text),
        phone: _optional(_phoneController.text),
        address: _optional(_addressController.text),
        gstin: _optional(_gstinController.text.toUpperCase()),
      );

      if (!mounted) return;

      if (organizationId == null) {
        final error = ref.read(workspaceControllerProvider).error;

        AppSnackbar.error(context, error ?? 'Unable to create your workspace.');

        return;
      }

      setState(() {
        _completed = true;
        _allowPop = true;
      });

      AppSnackbar.success(context, 'Your business workspace is ready!');

      widget.onWorkspaceCreated(organizationId);
    } catch (_) {
      if (mounted && !_completed) {
        AppSnackbar.error(
          context,
          'Unable to complete the request. '
          'Please refresh before trying again.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final actionState = ref.watch(workspaceControllerProvider);

    final busy = _submitting || _completed || actionState.isLoading;

    return PopScope<Object?>(
      canPop: _allowPop,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && !busy) {
          _back();
        }
      },
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: IconButton(
            tooltip: 'Back',
            onPressed: busy ? null : _back,
            icon: const Icon(LucideIcons.arrowLeft),
          ),
          title: const Text('Create business'),
          centerTitle: false,
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 20),
              child: Center(
                child: Text(
                  '${_step + 1}/3',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 12, 24, 8),
                    child: _buildProgress(context),
                  ),

                  Expanded(
                    child: SingleChildScrollView(
                      key: ValueKey(_step),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildHeader(context),

                          const SizedBox(height: 32),

                          AbsorbPointer(
                            absorbing: busy,
                            child: switch (_step) {
                              0 => _buildIdentity(),
                              1 => _buildDetails(),
                              _ => _buildReview(context),
                            },
                          ),
                        ],
                      ),
                    ),
                  ),

                  _buildBottomActions(context, busy: busy),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProgress(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Semantics(
      label: 'Step ${_step + 1} of 3',
      child: Row(
        children: List.generate(3, (index) {
          return Expanded(
            child: AnimatedContainer(
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 250),
              height: 5,
              margin: EdgeInsets.only(right: index == 2 ? 0 : 8),
              decoration: BoxDecoration(
                color: index <= _step
                    ? colors.primary
                    : colors.outline.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(20),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: colors.primary.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Icon(_icons[_step], color: colors.primary, size: 30),
        ),

        const SizedBox(height: 24),

        Text(
          'STEP ${_step + 1} OF 3',
          style: theme.textTheme.labelMedium?.copyWith(
            color: colors.primary,
            letterSpacing: 1.6,
            fontWeight: FontWeight.w700,
          ),
        ),

        const SizedBox(height: 10),

        Text(
          _titles[_step],
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -1,
          ),
        ),

        const SizedBox(height: 10),

        Text(
          _descriptions[_step],
          style: theme.textTheme.bodyLarge?.copyWith(
            color: colors.onSurfaceVariant,
            height: 1.5,
          ),
        ),
      ],
    );
  }

  Widget _buildIdentity() {
    return Form(
      key: _identityKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            controller: _nameController,
            label: 'Business name',
            hint: 'Enter your business name',
            prefixIcon: LucideIcons.building2,
            maxLength: 100,
            textInputAction: TextInputAction.next,
            validator: BusinessValidators.businessName,
          ),

          const SizedBox(height: 20),

          AppTextField(
            controller: _legalNameController,
            label: 'Legal name (optional)',
            hint: 'Registered business name',
            prefixIcon: LucideIcons.fileText,
            maxLength: 200,
            textInputAction: TextInputAction.next,
            validator: BusinessValidators.legalName,
          ),

          const SizedBox(height: 24),

          Text(
            'Business category',
            style: Theme.of(context).textTheme.titleMedium,
          ),

          const SizedBox(height: 12),

          _buildBusinessTypes(),
        ],
      ),
    );
  }

  Widget _buildBusinessTypes() {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: BusinessType.values.map((type) {
        final selected = _businessType == type;

        return ChoiceChip(
          label: Text(type.label),
          selected: selected,
          showCheckmark: true,
          selectedColor: colors.primary.withValues(alpha: 0.12),
          labelStyle: theme.textTheme.bodyMedium?.copyWith(
            color: selected ? colors.primary : colors.onSurface,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
          onSelected: (value) {
            if (_submitting) return;

            setState(() {
              _businessType = value ? type : null;
            });
          },
        );
      }).toList(),
    );
  }

  Widget _buildDetails() {
    return Form(
      key: _detailsKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            controller: _emailController,
            label: 'Business email (optional)',
            hint: 'business@example.com',
            prefixIcon: LucideIcons.mail,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            validator: BusinessValidators.email,
          ),

          const SizedBox(height: 20),

          AppTextField(
            controller: _phoneController,
            label: 'Phone number (optional)',
            hint: '+91',
            prefixIcon: LucideIcons.phone,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
            validator: BusinessValidators.phone,
          ),

          const SizedBox(height: 20),

          AppTextField(
            controller: _addressController,
            label: 'Business address (optional)',
            hint: 'Enter business address',
            prefixIcon: LucideIcons.mapPin,
            maxLines: 3,
            validator: BusinessValidators.address,
          ),

          const SizedBox(height: 20),

          AppTextField(
            controller: _gstinController,
            label: 'GSTIN (optional)',
            hint: '15-character GSTIN',
            prefixIcon: LucideIcons.fileText,
            maxLength: 15,
            validator: BusinessValidators.gstin,
          ),

          const SizedBox(height: 20),

          _buildInfoCard(
            'You can update these details later '
            'from business settings.',
          ),
        ],
      ),
    );
  }

  Widget _buildReview(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildReviewCard(
          title: 'Business identity',
          editStep: 0,
          values: {
            'Business name': _nameController.text.trim(),
            'Legal name': _legalNameController.text.trim(),
            'Business category': _businessType?.label ?? '',
          },
        ),

        const SizedBox(height: 16),

        _buildReviewCard(
          title: 'Contact & tax information',
          editStep: 1,
          values: {
            'Email': _emailController.text.trim(),
            'Phone': _phoneController.text.trim(),
            'Address': _addressController.text.trim(),
            'GSTIN': _gstinController.text.trim().toUpperCase(),
          },
        ),

        const SizedBox(height: 16),

        _buildReviewCard(
          title: 'Workspace preferences',
          values: const {
            'Country': 'India',
            'Currency': 'INR (â‚¹)',
            'Time zone': 'Asia/Kolkata',
            'Your role': 'Owner',
          },
        ),

        const SizedBox(height: 20),

        _buildInfoCard(
          'Your business data will be stored in '
          'a separate workspace. You will have '
          'the owner role.',
        ),
      ],
    );
  }

  Widget _buildReviewCard({
    required String title,
    required Map<String, String> values,
    int? editStep,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),

                if (editStep != null)
                  TextButton(
                    onPressed: _submitting
                        ? null
                        : () {
                            setState(() => _step = editStep);
                          },
                    child: const Text('Edit'),
                  ),
              ],
            ),

            const SizedBox(height: 12),

            ...values.entries.map((entry) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.key,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),

                    const SizedBox(height: 4),

                    Text(
                      entry.value.isEmpty ? 'Not provided' : entry.value,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoCard(String message) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(LucideIcons.info, color: colors.primary, size: 20),

          const SizedBox(width: 12),

          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodySmall?.copyWith(height: 1.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomActions(BuildContext context, {required bool busy}) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          top: BorderSide(color: colors.outline.withValues(alpha: 0.12)),
        ),
      ),
      child: AppButton(
        label: _completed
            ? 'Workspace created'
            : _step == 2
            ? 'Create my business'
            : 'Continue',
        type: AppButtonType.gradient,
        trailingIcon: _step == 2 ? LucideIcons.check : LucideIcons.arrowRight,
        isLoading: _submitting,
        onPressed: busy
            ? null
            : _step == 2
            ? _createWorkspace
            : _next,
      ),
    );
  }
}
