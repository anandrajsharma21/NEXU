import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/widgets/app_widgets.dart';

import '../../../auth/presentation/providers/auth_provider.dart';

class LogoutButton extends ConsumerWidget {
  const LogoutButton({super.key});

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final confirmed = await AppDialog.confirm(
      context,

      title: 'Sign out of NEXU?',

      message:
          'You will need to sign in again '
          'to access your business workspace.',

      confirmLabel: 'Sign out',

      cancelLabel: 'Cancel',

      isDanger: true,

      icon: Icons.logout_rounded,
    );

    if (!confirmed || !context.mounted) {
      return;
    }

    final success = await ref.read(authProvider.notifier).signOut();

    if (!context.mounted) return;

    if (!success) {
      AppSnackbar.error(
        context,

        ref.read(authProvider).error ?? 'Unable to sign out. Please try again.',
      );
    }

    // GoRouter automatically redirects to login
    // after Firebase reports a signed-out session.
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);

    final color = Theme.of(context).colorScheme.error;

    return SizedBox(
      width: double.infinity,
      height: 56,

      child: OutlinedButton.icon(
        onPressed: auth.isLoading ? null : () => _logout(context, ref),

        style: OutlinedButton.styleFrom(
          foregroundColor: color,

          side: BorderSide(color: color.withValues(alpha: 0.45)),
        ),

        icon: auth.isLoading
            ? const SizedBox(
                width: 20,
                height: 20,

                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.logout_rounded),

        label: Text(auth.isLoading ? 'Please wait...' : 'Sign out'),
      ),
    );
  }
}
