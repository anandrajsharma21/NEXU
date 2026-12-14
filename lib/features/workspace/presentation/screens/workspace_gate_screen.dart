import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/widgets/app_logo.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_snackbar.dart';

import '../../../auth/presentation/providers/auth_provider.dart';

import '../controllers/workspace_controller.dart';
import '../providers/workspace_initialization_provider.dart';

class WorkspaceGateScreen extends ConsumerWidget {
  const WorkspaceGateScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final workspace = ref.watch(workspaceInitializationProvider);

    final auth = ref.watch(authProvider);
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const AppLogo(size: 88),

                  const SizedBox(height: 32),

                  if (workspace.hasError) ...[
                    Icon(
                      Icons.cloud_off_rounded,
                      size: 48,
                      color: theme.colorScheme.error,
                    ),

                    const SizedBox(height: 20),

                    Text(
                      'Unable to load workspace',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall,
                    ),

                    const SizedBox(height: 12),

                    Text(
                      workspace.errorMessage ?? 'Please check your connection.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium,
                    ),

                    const SizedBox(height: 24),

                    AppButton(
                      label: 'Try again',
                      icon: Icons.refresh_rounded,
                      onPressed: auth.isLoading
                          ? null
                          : () {
                              ref
                                  .read(workspaceControllerProvider.notifier)
                                  .retry();
                            },
                    ),
                  ] else ...[
                    const CircularProgressIndicator(),

                    const SizedBox(height: 24),

                    Text(
                      'Preparing your workspace',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleLarge,
                    ),

                    const SizedBox(height: 10),

                    Text(
                      'Connecting to your business...',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],

                  const SizedBox(height: 24),

                  AppButton(
                    label: 'Sign out',
                    type: AppButtonType.text,
                    onPressed: auth.isLoading
                        ? null
                        : () async {
                            final success = await ref
                                .read(authProvider.notifier)
                                .signOut();

                            if (!context.mounted) return;

                            if (!success) {
                              AppSnackbar.error(context, 'Unable to sign out.');
                            }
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
