import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_snackbar.dart';

import '../../domain/models/workspace_access.dart';

import '../controllers/workspace_controller.dart';
import '../providers/workspace_provider.dart';

import 'workspace_tile.dart';

class WorkspaceSwitcher extends ConsumerWidget {
  final VoidCallback onCreateWorkspace;
  final ValueChanged<String> onWorkspaceChanged;

  const WorkspaceSwitcher({
    super.key,
    required this.onCreateWorkspace,
    required this.onWorkspaceChanged,
  });

  Future<void> _open(BuildContext context) async {
    final result = await showModalBottomSheet<_WorkspaceSwitchResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => const _WorkspaceSwitcherSheet(),
    );

    if (!context.mounted || result == null) return;

    if (result.createNew) {
      onCreateWorkspace();
      return;
    }

    final id = result.organizationId;

    if (id != null) {
      onWorkspaceChanged(id);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final workspace = ref.watch(currentWorkspaceProvider);

    if (workspace == null || !workspace.isAccessible) {
      return const SizedBox.shrink();
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _open(context),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colors.primary,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  workspace.organization.initials,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: colors.onPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),

              const SizedBox(width: 10),

              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Current business',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),

                    Text(
                      workspace.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 8),

              Icon(
                LucideIcons.chevronsUpDown,
                color: colors.onSurfaceVariant,
                size: 18,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WorkspaceSwitchResult {
  final String? organizationId;
  final bool createNew;

  const _WorkspaceSwitchResult({this.organizationId, this.createNew = false});
}

class _WorkspaceSwitcherSheet extends ConsumerStatefulWidget {
  const _WorkspaceSwitcherSheet();

  @override
  ConsumerState<_WorkspaceSwitcherSheet> createState() =>
      _WorkspaceSwitcherSheetState();
}

class _WorkspaceSwitcherSheetState
    extends ConsumerState<_WorkspaceSwitcherSheet> {
  bool _busy = false;

  Future<void> _select(WorkspaceAccess workspace) async {
    if (_busy || !workspace.isAccessible) return;

    final current = ref.read(currentWorkspaceProvider);

    if (current?.organizationId == workspace.organizationId) {
      Navigator.of(context).pop();
      return;
    }

    setState(() => _busy = true);

    try {
      final success = await ref
          .read(workspaceControllerProvider.notifier)
          .selectWorkspace(workspace.organizationId);

      if (!mounted) return;

      if (!success) {
        AppSnackbar.error(
          context,
          ref.read(workspaceControllerProvider).error ??
              'Unable to switch business.',
        );

        return;
      }

      Navigator.of(
        context,
      ).pop(_WorkspaceSwitchResult(organizationId: workspace.organizationId));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final current = ref.watch(currentWorkspaceProvider);

    final workspaces = ref.watch(availableWorkspacesProvider);

    final action = ref.watch(workspaceControllerProvider);

    final busy = _busy || action.isLoading;

    return SafeArea(
      top: false,
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.65,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Switch workspace',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),

                  const SizedBox(height: 8),

                  Text(
                    'Manage all your businesses.',
                    style: theme.textTheme.bodyMedium,
                  ),

                  const SizedBox(height: 24),

                  Expanded(
                    child: workspaces.when(
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),

                      error: (error, stackTrace) => Center(
                        child: AppButton(
                          label: 'Retry',
                          type: AppButtonType.outlined,
                          onPressed: busy
                              ? null
                              : () {
                                  ref
                                      .read(
                                        workspaceControllerProvider.notifier,
                                      )
                                      .retry();
                                },
                        ),
                      ),

                      data: (items) {
                        final accessible = items
                            .where((item) => item.isAccessible)
                            .toList();

                        if (accessible.isEmpty) {
                          return const Center(
                            child: Text('No accessible businesses.'),
                          );
                        }

                        return ListView.separated(
                          itemCount: accessible.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            final workspace = accessible[index];

                            return WorkspaceTile(
                              workspace: workspace,
                              selected:
                                  workspace.organizationId ==
                                  current?.organizationId,
                              enabled: !busy,
                              onTap: () => _select(workspace),
                            );
                          },
                        );
                      },
                    ),
                  ),

                  if (busy) const LinearProgressIndicator(),

                  const SizedBox(height: 16),

                  AppButton(
                    label: 'Create new business',
                    icon: LucideIcons.plus,
                    type: AppButtonType.outlined,
                    onPressed: busy
                        ? null
                        : () {
                            Navigator.of(context).pop(
                              const _WorkspaceSwitchResult(createNew: true),
                            );
                          },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
