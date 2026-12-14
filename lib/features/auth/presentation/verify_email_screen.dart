import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme_context.dart';
import '../../../core/widgets/app_widgets.dart';

import '../domain/auth_repository.dart';

import 'providers/auth_provider.dart';
import 'providers/auth_session_provider.dart';
import 'providers/email_verification_provider.dart';

class VerifyEmailScreen extends ConsumerStatefulWidget {
  const VerifyEmailScreen({super.key});

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen>
    with WidgetsBindingObserver {
  Timer? _verificationTimer;
  Timer? _cooldownTimer;

  DateTime? _resendAvailableAt;

  int _remainingSeconds = 0;

  bool _isChecking = false;
  bool _isSending = false;

  // ==================================================
  // INITIALIZATION
  // ==================================================

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    _verificationTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) {
        _checkVerification(silent: true);
      }
    });
  }

  // ==================================================
  // CHECK WHEN APP RETURNS TO FOREGROUND
  // ==================================================

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _updateCooldown();
      _checkVerification(silent: true);
    }
  }

  // ==================================================
  // RESEND COOLDOWN
  // ==================================================

  void _startCooldown() {
    _cooldownTimer?.cancel();

    _resendAvailableAt = DateTime.now().add(const Duration(seconds: 60));

    _updateCooldown();

    _cooldownTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _updateCooldown(),
    );
  }

  void _updateCooldown() {
    if (!mounted) return;

    final availableAt = _resendAvailableAt;

    if (availableAt == null) return;

    final milliseconds = availableAt.difference(DateTime.now()).inMilliseconds;

    final remaining = milliseconds <= 0 ? 0 : (milliseconds / 1000).ceil();

    setState(() {
      _remainingSeconds = remaining;
    });

    if (remaining == 0) {
      _cooldownTimer?.cancel();
    }
  }

  // ==================================================
  // CHECK VERIFICATION
  // ==================================================

  Future<void> _checkVerification({bool silent = false}) async {
    if (!mounted || _isChecking || _isSending) {
      return;
    }

    setState(() {
      _isChecking = true;
    });

    try {
      final verified = await ref
          .read(emailVerificationServiceProvider)
          .checkVerification();

      if (!mounted) return;

      if (verified) {
        _verificationTimer?.cancel();

        ref.invalidate(authSessionProvider);
        ref.invalidate(authUserProvider);

        // GoRouter handles dashboard navigation.
        return;
      }

      if (!silent) {
        AppSnackbar.info(
          context,
          'Your email is not verified yet. '
          'Please check your inbox.',
        );
      }
    } on AuthFailure catch (error) {
      if (mounted && !silent) {
        AppSnackbar.error(context, error.message);
      }
    } catch (_) {
      if (mounted && !silent) {
        AppSnackbar.error(context, 'Unable to check verification status.');
      }
    } finally {
      if (mounted) {
        setState(() {
          _isChecking = false;
        });
      }
    }
  }

  // ==================================================
  // RESEND EMAIL
  // ==================================================

  Future<void> _resendEmail() async {
    if (_isSending || _isChecking || _remainingSeconds > 0) {
      return;
    }

    setState(() {
      _isSending = true;
    });

    try {
      await ref.read(emailVerificationServiceProvider).sendVerificationEmail();

      if (!mounted) return;

      _startCooldown();

      AppSnackbar.success(
        context,
        'Verification email sent. '
        'Please check your inbox.',
      );
    } on AuthFailure catch (error) {
      if (!mounted) return;

      AppSnackbar.error(context, error.message);
    } catch (_) {
      if (!mounted) return;

      AppSnackbar.error(context, 'Unable to send verification email.');
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
        });
      }
    }
  }

  // ==================================================
  // SIGN OUT
  // ==================================================

  Future<void> _signOut() async {
    final success = await ref.read(authProvider.notifier).signOut();

    if (!mounted) return;

    if (!success) {
      AppSnackbar.error(
        context,
        ref.read(authProvider).error ?? 'Unable to sign out.',
      );
    }
  }

  // ==================================================
  // DISPOSE
  // ==================================================

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);

    _verificationTimer?.cancel();
    _cooldownTimer?.cancel();

    super.dispose();
  }

  // ==================================================
  // USER INTERFACE
  // ==================================================

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);

    final auth = ref.watch(authProvider);

    final email = user?.email ?? 'Your email address';

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),

            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),

              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,

                children: [
                  // BRANDING

                  const Row(
                    mainAxisAlignment: MainAxisAlignment.center,

                    children: [
                      AppLogo(size: 42, showShadow: false),

                      SizedBox(width: 12),

                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'nexu.',
                            style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),

                  // VERIFICATION ILLUSTRATION
                  const _VerificationIllustration(),

                  const SizedBox(height: 28),

                  Text(
                    'ONE LAST STEP',

                    textAlign: TextAlign.center,

                    style: context.typography.labelSmall?.copyWith(
                      color: context.primary,
                      letterSpacing: 2.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),

                  const SizedBox(height: 12),

                  Text(
                    'Verify your email.',

                    textAlign: TextAlign.center,

                    style: context.typography.headlineLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),

                  const SizedBox(height: 12),

                  Text(
                    'Open the verification link in '
                    'your inbox to activate your '
                    'NEXU account.',

                    textAlign: TextAlign.center,

                    style: context.typography.bodyMedium?.copyWith(
                      color: context.secondaryText,
                      height: 1.7,
                    ),
                  ),

                  const SizedBox(height: 24),

                  // EMAIL CARD
                  AppCard(
                    child: Row(
                      children: [
                        Icon(Icons.email_outlined, color: context.primary),

                        const SizedBox(width: 12),

                        Expanded(
                          child: Text(
                            email,

                            style: context.typography.titleSmall,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // VERIFY BUTTON
                  AppButton(
                    label: "I've verified my email",

                    icon: Icons.verified_outlined,

                    type: AppButtonType.gradient,

                    isLoading: _isChecking,

                    onPressed: _isChecking || _isSending || auth.isLoading
                        ? null
                        : () => _checkVerification(),
                  ),

                  const SizedBox(height: 12),

                  // RESEND BUTTON
                  AppButton(
                    label: _remainingSeconds > 0
                        ? 'Resend in '
                              '${_remainingSeconds}s'
                        : 'Resend verification email',

                    type: AppButtonType.outlined,

                    icon: Icons.refresh_rounded,

                    isLoading: _isSending,

                    onPressed:
                        _remainingSeconds > 0 ||
                            _isSending ||
                            _isChecking ||
                            auth.isLoading
                        ? null
                        : _resendEmail,
                  ),

                  const SizedBox(height: 16),

                  Text(
                    "Didn't receive the email? "
                    'Check your spam or junk folder.',

                    textAlign: TextAlign.center,

                    style: context.typography.bodySmall?.copyWith(
                      color: context.secondaryText,
                    ),
                  ),

                  const SizedBox(height: 20),

                  // SIGN OUT
                  TextButton.icon(
                    onPressed: auth.isLoading ? null : _signOut,

                    icon: const Icon(Icons.logout_rounded, size: 18),

                    label: const Text('Sign out'),
                  ),

                  const SizedBox(height: 24),

                  const Divider(),

                  const SizedBox(height: 16),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,

                    children: [
                      Icon(
                        Icons.shield_outlined,

                        size: 18,

                        color: context.secondaryText,
                      ),

                      const SizedBox(width: 8),

                      Flexible(
                        child: Text(
                          'Your business. Protected.',
                          style: context.typography.bodySmall?.copyWith(
                            color: context.secondaryText,
                          ),
                        ),
                      ),
                    ],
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

// ==================================================
// PREMIUM VERIFICATION ILLUSTRATION
// ==================================================

class _VerificationIllustration extends StatelessWidget {
  const _VerificationIllustration();

  @override
  Widget build(BuildContext context) {
    final primary = context.primary;

    return Center(
      child: SizedBox(
        width: 200,
        height: 180,

        child: Stack(
          alignment: Alignment.center,

          children: [
            // OUTER RING

            Container(
              width: 174,
              height: 174,

              decoration: BoxDecoration(
                shape: BoxShape.circle,

                border: Border.all(color: primary.withValues(alpha: 0.12)),
              ),
            ),

            // INNER RING
            Container(
              width: 144,
              height: 144,

              decoration: BoxDecoration(
                shape: BoxShape.circle,

                color: primary.withValues(alpha: 0.05),

                border: Border.all(color: primary.withValues(alpha: 0.15)),
              ),
            ),

            // EMAIL ICON
            Container(
              width: 112,
              height: 112,

              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(32),

                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,

                  colors: [
                    primary.withValues(alpha: 0.25),
                    primary.withValues(alpha: 0.08),
                  ],
                ),

                border: Border.all(color: primary.withValues(alpha: 0.30)),
              ),

              child: Icon(
                Icons.mark_email_unread_outlined,

                size: 58,

                color: primary,
              ),
            ),

            // SECURITY BADGE
            Positioned(
              right: 30,
              bottom: 24,

              child: Container(
                width: 40,
                height: 40,

                decoration: BoxDecoration(
                  color: const Color(0xFF059669),

                  shape: BoxShape.circle,

                  border: Border.all(color: context.background, width: 4),
                ),

                child: const Icon(
                  Icons.shield_outlined,

                  color: Colors.white,

                  size: 21,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
