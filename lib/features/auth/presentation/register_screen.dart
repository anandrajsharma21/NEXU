import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/utils/app_validators.dart';
import '../../../core/widgets/app_widgets.dart';

import 'providers/auth_provider.dart';
import 'widgets/auth_layout.dart';
import 'widgets/password_strength.dart';
import 'widgets/google_sign_in_button.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();

  final _emailController = TextEditingController();

  final _passwordController = TextEditingController();

  final _confirmPasswordController = TextEditingController();

  String _password = '';

  // ==================================================
  // REGISTER ACCOUNT
  // ==================================================

  Future<void> _register() async {
    if (ref.read(authProvider).isLoading) {
      return;
    }

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    FocusScope.of(context).unfocus();

    final success = await ref
        .read(authProvider.notifier)
        .register(
          name: _nameController.text.trim(),
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );

    if (!mounted) return;

    if (!success) {
      AppSnackbar.error(
        context,
        ref.read(authProvider).error ?? 'Unable to create your account.',
      );
    }

    // GoRouter automatically redirects users
    // to email verification or the dashboard.
  }

  // ==================================================
  // DISPOSE CONTROLLERS
  // ==================================================

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();

    super.dispose();
  }

  // ==================================================
  // BUILD REGISTRATION SCREEN
  // ==================================================

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);

    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return AuthLayout(
      title: 'Build your future.',

      subtitle:
          'Create your NEXU account and take '
          'control of your business.',

      onBack: auth.isLoading ? null : () => context.go(AppRoutes.login),

      child: Form(
        key: _formKey,

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,

          children: [
            // FULL NAME

            AppTextField(
              controller: _nameController,

              label: 'Full name',

              hint: 'Enter your full name',

              prefixIcon: Icons.person_outline_rounded,

              textInputAction: TextInputAction.next,

              enabled: !auth.isLoading,

              validator: AppValidators.name,
            ),

            const SizedBox(height: 18),

            // EMAIL ADDRESS
            AppTextField(
              controller: _emailController,

              label: 'Email address',

              hint: 'you@example.com',

              prefixIcon: Icons.mail_outline_rounded,

              keyboardType: TextInputType.emailAddress,

              textInputAction: TextInputAction.next,

              enabled: !auth.isLoading,

              validator: AppValidators.email,
            ),

            const SizedBox(height: 18),

            // PASSWORD
            AppTextField(
              controller: _passwordController,

              label: 'Password',

              hint: 'Create a strong password',

              prefixIcon: Icons.lock_outline_rounded,

              isPassword: true,

              enabled: !auth.isLoading,

              textInputAction: TextInputAction.next,

              validator: AppValidators.password,

              onChanged: (value) {
                setState(() {
                  _password = value;
                });
              },
            ),

            // PASSWORD STRENGTH INDICATOR
            if (_password.isNotEmpty) ...[
              const SizedBox(height: 12),

              PasswordStrength(password: _password),
            ],

            const SizedBox(height: 18),

            // CONFIRM PASSWORD
            AppTextField(
              controller: _confirmPasswordController,

              label: 'Confirm password',

              hint: 'Re-enter your password',

              prefixIcon: Icons.lock_outline_rounded,

              isPassword: true,

              enabled: !auth.isLoading,

              textInputAction: TextInputAction.done,

              validator: (value) {
                return AppValidators.confirmPassword(
                  value,
                  _passwordController.text,
                );
              },

              onSubmitted: (_) => _register(),
            ),

            const SizedBox(height: 24),

            // CREATE ACCOUNT BUTTON
            AppButton(
              label: 'Create account',

              type: AppButtonType.gradient,

              icon: Icons.arrow_forward_rounded,

              isLoading: auth.isRegisterLoading,

              onPressed: auth.isLoading ? null : _register,
            ),

            const SizedBox(height: 28),

            // GOOGLE REGISTRATION
            const GoogleSignInButton(),

            const SizedBox(height: 28),

            // EXISTING ACCOUNT
            Wrap(
              alignment: WrapAlignment.center,

              crossAxisAlignment: WrapCrossAlignment.center,

              children: [
                Text(
                  'Already have an account?',

                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),

                TextButton(
                  onPressed: auth.isLoading
                      ? null
                      : () {
                          context.go(AppRoutes.login);
                        },

                  child: const Text('Sign in'),
                ),
              ],
            ),

            const SizedBox(height: 20),

            // SECURITY INFORMATION
            Row(
              mainAxisAlignment: MainAxisAlignment.center,

              children: [
                Icon(
                  Icons.verified_user_outlined,

                  size: 16,

                  color: colors.onSurfaceVariant,
                ),

                const SizedBox(width: 8),

                Flexible(
                  child: Text(
                    'Secure account creation',

                    textAlign: TextAlign.center,

                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
