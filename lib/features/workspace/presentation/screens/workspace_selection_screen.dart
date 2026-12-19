import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/widgets/app_logo.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_dialog.dart';
import '../../../../core/widgets/app_snackbar.dart';

import '../../../auth/presentation/providers/auth_provider.dart';

import '../../domain/models/workspace_access.dart';

import '../controllers/workspace_controller.dart';
import '../providers/workspace_provider.dart';
import '../widgets/workspace_tile.dart';
import '../widgets/workspace_invitation_button.dart';
import '../widgets/workspace_archive_button.dart';

class WorkspaceSelectionScreen extends ConsumerStatefulWidget {
  final VoidCallback onCreateWorkspace;
  final ValueChanged<String> onWorkspaceSelected;

  const WorkspaceSelectionScreen({
    super.key,
    required this.onCreateWorkspace,
    required this.onWorkspaceSelected,
  });

  @override
  ConsumerState<WorkspaceSelectionScreen> createState() =>
      _WorkspaceSelectionScreenState();
}

class _WorkspaceSelectionScreenState
    extends ConsumerState<WorkspaceSelectionScreen> {
  bool _busy = false;

  Future<void> _select(WorkspaceAccess workspace) async {
    if (_busy || !workspace.isAccessible) return;

    setState(() => _busy = true);

    try {
      final success = await ref
          .read(workspaceControllerProvider.notifier)
          .selectWorkspace(workspace.organizationId);

      if (!mounted) return;

      if (!success) {
        final error = ref.read(workspaceControllerProvider).error;

        AppSnackbar.error(context, error ?? 'Unable to select workspace.');

        return;
      }

      widget.onWorkspaceSelected(workspace.organizationId);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _logout() async {
    if (_busy) return;

    setState(() => _busy = true);

    try {
      final confirmed = await AppDialog.confirm(
        context,
        title: 'Sign out?',
        message:
            'You can access your businesses '
            'when you sign in again.',
        confirmLabel: 'Sign out',
        isDanger: true,
      );

      if (!confirmed || !mounted) return;

      final success = await ref.read(authProvider.notifier).signOut();

      if (!mounted) return;

      if (!success) {
        AppSnackbar.error(context, 'Unable to sign out.');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final workspacesAsync = ref.watch(availableWorkspacesProvider);

    final action = ref.watch(workspaceControllerProvider);

    final busy = _busy || action.isLoading;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Row(
                    children: [
                      const AppLogo(size: 44, showShadow: false),

                      const SizedBox(width: 12),

                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            'nexu.',
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              letterSpacing: -1.5,
                            ),
                          ),
                        ),
                      ),

                      IconButton(
                        tooltip: 'Sign out',
                        onPressed: busy ? null : _logout,
                        icon: const Icon(LucideIcons.logOut),
                      ),
                    ],
                  ),
                ),

                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'YOUR WORKSPACES',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: colors.primary,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.8,
                          ),
                        ),

                        const SizedBox(height: 12),

                        Text(
                          'Choose your business.',
                          style: theme.textTheme.displaySmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            letterSpacing: -1.5,
                          ),
                        ),

                        const SizedBox(height: 12),

                        Text(
                          'Select the business you want '
                          'to manage.',
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),

                        const SizedBox(height: 32),

                        workspacesAsync.when(
                          loading: () => const Padding(
                            padding: EdgeInsets.all(40),
                            child: Center(child: CircularProgressIndicator()),
                          ),

                          error: (error, stackTrace) => _buildError(context),

                          data: (workspaces) {
                            final accessible = workspaces
                                .where((item) => item.isAccessible)
                                .toList();

                            if (accessible.isEmpty) {
                              return Padding(
                                padding: const EdgeInsets.all(20),
                                child: Text(
                                  'No accessible businesses '
                                  'found. Create a business '
                                  'to get started.',
                                  style: theme.textTheme.bodyLarge,
                                ),
                              );
                            }

                            return Column(
                              children: [
                                for (final workspace in accessible)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: WorkspaceTile(
                                      workspace: workspace,
                                      enabled: !busy,
                                      onTap: () => _select(workspace),
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 12),
                        TextButton(
                          onPressed: busy
                              ? null
                              : () =>
                                    ref.invalidate(availableWorkspacesProvider),
                          child: const Text('Refresh workspaces'),
                        ),
                        const WorkspaceArchiveButton(),
                      ],
                    ),
                  ),
                ),

                if (busy) const LinearProgressIndicator(),

                Padding(
                  padding: const EdgeInsets.all(24),
                  child: AppButton(
                    label: 'Create another business',
                    icon: LucideIcons.plus,
                    type: AppButtonType.outlined,
                    onPressed: busy ? null : widget.onCreateWorkspace,
                  ),
                ),
                const SizedBox(height: 8),
                const WorkspaceInvitationButton(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildError(BuildContext context) {
    return Column(
      children: [
        const Icon(LucideIcons.alertCircle, size: 40),

        const SizedBox(height: 16),

        const Text(
          'Unable to load your businesses.',
          textAlign: TextAlign.center,
        ),

        const SizedBox(height: 12),

        AppButton(
          label: 'Try again',
          type: AppButtonType.outlined,
          onPressed: _busy
              ? null
              : () {
                  ref.read(workspaceControllerProvider.notifier).retry();
                },
        ),
      ],
    );
  }
}
