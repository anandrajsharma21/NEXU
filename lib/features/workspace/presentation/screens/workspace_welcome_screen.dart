import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/widgets/app_logo.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_dialog.dart';
import '../../../../core/widgets/app_snackbar.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../auth/presentation/providers/auth_session_provider.dart';

import '../widgets/workspace_illustration.dart';
import '../widgets/workspace_archive_button.dart';
import '../widgets/workspace_invitation_button.dart';
import '../widgets/workspace_option_card.dart';

class WorkspaceWelcomeScreen extends ConsumerStatefulWidget {
  final VoidCallback onCreateWorkspace;

  const WorkspaceWelcomeScreen({super.key, required this.onCreateWorkspace});

  @override
  ConsumerState<WorkspaceWelcomeScreen> createState() =>
      _WorkspaceWelcomeScreenState();
}

class _WorkspaceWelcomeScreenState
    extends ConsumerState<WorkspaceWelcomeScreen> {
  bool _logoutInProgress = false;

  Future<void> _logout() async {
    if (_logoutInProgress) return;

    setState(() {
      _logoutInProgress = true;
    });

    try {
      final confirmed = await AppDialog.confirm(
        context,
        title: 'Sign out?',
        message: 'You can sign in again whenever you are ready.',
        confirmLabel: 'Sign out',
        cancelLabel: 'Stay here',
        isDanger: true,
      );

      if (!confirmed || !mounted) return;

      final success = await ref.read(authProvider.notifier).signOut();

      if (!mounted) return;

      if (!success) {
        AppSnackbar.error(context, 'Unable to sign out. Please try again.');
      }
    } finally {
      if (mounted) {
        setState(() {
          _logoutInProgress = false;
        });
      }
    }
  }

  Widget _animate(BuildContext context, Widget child, {int delay = 0}) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return child;
    }

    return child
        .animate(delay: delay.ms)
        .fadeIn(duration: 350.ms)
        .slideY(
          begin: 0.06,
          end: 0,
          duration: 400.ms,
          curve: Curves.easeOutCubic,
        );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final user = ref.watch(currentUserProvider);

    final authState = ref.watch(authProvider);

    final displayName = user?.displayName?.trim() ?? '';

    final firstName = displayName.isEmpty
        ? ''
        : displayName.split(RegExp(r'\s+')).first;

    final greeting = firstName.isEmpty
        ? 'WELCOME TO NEXU'
        : 'WELCOME, ${firstName.toUpperCase()}';

    final busy = _logoutInProgress || authState.isLoading;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 900;

            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1200),
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: isWide ? 48 : 24,
                    vertical: 24,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildHeader(context, busy: busy),

                      SizedBox(height: isWide ? 64 : 28),

                      if (isWide)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(child: _buildHero(context, greeting)),

                            const SizedBox(width: 64),

                            Expanded(child: _buildActions(context, busy: busy)),
                          ],
                        )
                      else ...[
                        _buildHero(context, greeting),

                        const SizedBox(height: 30),

                        _buildActions(context, busy: busy),
                      ],

                      const SizedBox(height: 28),

                      _buildFooter(context),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, {required bool busy}) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Row(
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
          icon: Icon(LucideIcons.logOut, color: colors.onSurfaceVariant),
        ),
      ],
    );
  }

  Widget _buildHero(BuildContext context, String greeting) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Center(
          child: _animate(
            context,
            const FittedBox(
              fit: BoxFit.scaleDown,
              child: WorkspaceIllustration(),
            ),
          ),
        ),

        const SizedBox(height: 28),

        _animate(
          context,
          Text(
            greeting,
            style: theme.textTheme.labelMedium?.copyWith(
              color: colors.primary,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.8,
            ),
          ),
          delay: 80,
        ),

        const SizedBox(height: 12),

        _animate(
          context,
          Text(
            'Great businesses\nstart here.',
            style: theme.textTheme.displaySmall?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: -1.8,
              height: 1.12,
            ),
          ),
          delay: 140,
        ),

        const SizedBox(height: 16),

        _animate(
          context,
          Text(
            'Create your workspace and bring your '
            'finances, inventory, sales and team '
            'together in one powerful place.',
            style: theme.textTheme.bodyLarge?.copyWith(
              color: colors.onSurfaceVariant,
              height: 1.6,
            ),
          ),
          delay: 200,
        ),
      ],
    );
  }

  Widget _buildActions(BuildContext context, {required bool busy}) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Letâ€™s get started',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),

        const SizedBox(height: 16),

        _animate(
          context,
          WorkspaceOptionCard(
            title: 'Create a business',
            description:
                'Set up your own business workspace '
                'and start managing everything.',
            icon: LucideIcons.building2,
            selected: true,
            enabled: !busy,
            onTap: widget.onCreateWorkspace,
          ),
          delay: 240,
        ),

        const SizedBox(height: 24),

        _animate(
          context,
          AppButton(
            label: 'Create my workspace',
            trailingIcon: LucideIcons.arrowRight,
            type: AppButtonType.gradient,
            onPressed: busy ? null : widget.onCreateWorkspace,
          ),
          delay: 360,
        ),
        const SizedBox(height: 12),
        const WorkspaceInvitationButton(),
        const WorkspaceArchiveButton(),
      ],
    );
  }

  Widget _buildFooter(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 7,
      runSpacing: 6,
      children: [
        const Icon(LucideIcons.shieldCheck, size: 16, color: Color(0xFF10B981)),

        Text(
          'Your business. Your data.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
