import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/app_widgets.dart';

import 'providers/auth_session_provider.dart';

class SessionScreen extends ConsumerWidget {
  const SessionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authSessionProvider);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),

            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),

              child: Column(
                mainAxisSize: MainAxisSize.min,

                children: [
                  const AppLogo(size: 80, showShadow: false),

                  const SizedBox(height: 32),

                  if (session.hasError)
                    AppErrorState(
                      title: 'Unable to connect',

                      message:
                          'Unable to restore your session. '
                          'Please try again.',

                      onRetry: () {
                        ref.invalidate(authSessionProvider);
                      },
                    )
                  else ...[
                    const CircularProgressIndicator(),

                    const SizedBox(height: 24),

                    Text(
                      'Restoring session',

                      style: Theme.of(context).textTheme.titleLarge,
                    ),

                    const SizedBox(height: 8),

                    const Text(
                      'Getting your workspace ready.',

                      textAlign: TextAlign.center,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
