import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/language_picker.dart';
import '../../../app/router/app_routes.dart';
import '../../../core/utils/app_validators.dart';
import '../../../core/widgets/app_widgets.dart';

import 'providers/auth_provider.dart';
import 'widgets/auth_layout.dart';
import 'widgets/google_sign_in_button.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();

  final _emailController = TextEditingController();

  final _passwordController = TextEditingController();

  // ==================================================
  // EMAIL AND PASSWORD SIGN IN
  // ==================================================

  Future<void> _signIn() async {
    if (ref.read(authProvider).isLoading) {
      return;
    }

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    FocusScope.of(context).unfocus();

    final success = await ref
        .read(authProvider.notifier)
        .signIn(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );

    if (!mounted) return;

    if (!success) {
      AppSnackbar.error(
        context,
        ref.read(authProvider).error ?? 'Unable to sign in. Please try again.',
      );
    }

    // Existing GoRouter authentication guard
    // automatically handles navigation.
  }

  // ==================================================
  // DISPOSE CONTROLLERS
  // ==================================================

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();

    super.dispose();
  }

  // ==================================================
  // BUILD LOGIN SCREEN
  // ==================================================

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);

    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return AuthLayout(
      title: 'Welcome back.',
      subtitle:
          'Sign in to manage your business, '
          'finances and everything in between.',

      child: Form(
        key: _formKey,

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,

          children: [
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

            const SizedBox(height: 20),

            // PASSWORD
            AppTextField(
              controller: _passwordController,

              label: 'Password',

              hint: 'Enter your password',

              prefixIcon: Icons.lock_outline_rounded,

              isPassword: true,

              enabled: !auth.isLoading,

              textInputAction: TextInputAction.done,

              validator: AppValidators.loginPassword,

              onSubmitted: (_) => _signIn(),
            ),

            const SizedBox(height: 8),

            // FORGOT PASSWORD
            Align(
              alignment: Alignment.centerRight,

              child: TextButton(
                onPressed: auth.isLoading
                    ? null
                    : () {
                        context.push(AppRoutes.forgotPassword);
                      },

                child: const Text('Forgot password?'),
              ),
            ),

            const SizedBox(height: 16),

            // EMAIL SIGN IN BUTTON
            AppButton(
              label: 'Sign in',

              type: AppButtonType.gradient,

              icon: Icons.login_rounded,

              isLoading: auth.isLoginLoading,

              onPressed: auth.isLoading ? null : _signIn,
            ),

            const SizedBox(height: 28),

            // GOOGLE SIGN IN
            const GoogleSignInButton(),

            const SizedBox(height: 28),

            // CREATE NEW ACCOUNT
            Wrap(
              alignment: WrapAlignment.center,

              crossAxisAlignment: WrapCrossAlignment.center,

              children: [
                Text(
                  'New to NEXU?',

                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),

                TextButton(
                  onPressed: auth.isLoading
                      ? null
                      : () {
                          context.push(AppRoutes.register);
                        },

                  child: const Text('Create account'),
                ),
              ],
            ),

            const SizedBox(height: 20),

            const LanguagePicker(),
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
                    'Secure authentication',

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
