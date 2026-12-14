import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/utils/app_validators.dart';
import '../../../core/widgets/app_widgets.dart';

import 'providers/auth_provider.dart';
import 'widgets/auth_layout.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();

  final _emailController = TextEditingController();

  Future<void> _resetPassword() async {
    if (!_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();

    final success = await ref
        .read(authProvider.notifier)
        .resetPassword(email: _emailController.text);

    if (!mounted) return;

    if (success) {
      AppSnackbar.success(
        context,
        'If an account exists, a password reset '
        'link will be sent to your email.',
      );

      context.go(AppRoutes.login);
    } else {
      AppSnackbar.error(
        context,
        ref.read(authProvider).error ?? 'Unable to reset password',
      );
    }
  }

  @override
  void dispose() {
    _emailController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);

    return AuthLayout(
      title: 'Reset your password.',

      subtitle:
          'Enter your registered email address '
          'to request a password reset link.',

      onBack: auth.isLoading ? null : () => context.go(AppRoutes.login),

      child: Form(
        key: _formKey,

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,

          children: [
            AppTextField(
              controller: _emailController,

              label: 'Email address',
              hint: 'you@business.com',

              prefixIcon: Icons.email_outlined,

              keyboardType: TextInputType.emailAddress,

              enabled: !auth.isLoading,

              validator: AppValidators.email,

              textInputAction: TextInputAction.done,

              onSubmitted: (_) {
                if (!auth.isLoading) {
                  _resetPassword();
                }
              },
            ),

            const SizedBox(height: 24),

            AppButton(
              label: 'Send reset link',

              type: AppButtonType.gradient,

              trailingIcon: Icons.send_outlined,

              isLoading: auth.isLoading,

              onPressed: auth.isLoading ? null : _resetPassword,
            ),

            const SizedBox(height: 16),

            TextButton(
              onPressed: auth.isLoading
                  ? null
                  : () {
                      context.go(AppRoutes.login);
                    },

              child: const Text('Back to sign in'),
            ),
          ],
        ),
      ),
    );
  }
}
