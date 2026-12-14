import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/widgets/app_snackbar.dart';

import '../../data/google_auth_service.dart';
import '../providers/auth_provider.dart';

// ==================================================
// GOOGLE SIGN-IN BUTTON
// ==================================================

class GoogleSignInButton extends ConsumerWidget {
  const GoogleSignInButton({super.key});

  // ==================================================
  // HANDLE GOOGLE AUTHENTICATION
  // ==================================================

  Future<void> _signIn(BuildContext context, WidgetRef ref) async {
    if (ref.read(authProvider).isLoading) {
      return;
    }

    FocusScope.of(context).unfocus();

    HapticFeedback.selectionClick();

    final success = await ref.read(authProvider.notifier).signInWithGoogle();

    if (!context.mounted) return;

    if (!success) {
      AppSnackbar.error(
        context,
        ref.read(authProvider).error ?? 'Unable to sign in with Google.',
      );
    }

    // GoRouter automatically handles navigation
    // after Firebase authentication succeeds.
  }

  // ==================================================
  // BUILD GOOGLE BUTTON
  // ==================================================

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!GoogleAuthService.supportsSignIn) {
      return Text(
        'Google Sign-In is available on Android and web.',
        style: Theme.of(context).textTheme.bodySmall,
        textAlign: TextAlign.center,
      );
    }

    final auth = ref.watch(authProvider);

    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final isGoogleLoading = auth.isGoogleLoading;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,

      children: [
        // AUTHENTICATION DIVIDER

        Row(
          children: [
            const Expanded(child: Divider()),

            Flexible(
              flex: 8,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),

                child: Text(
                  'OR CONTINUE WITH',
                  textAlign: TextAlign.center,

                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceVariant,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),

            const Expanded(child: Divider()),
          ],
        ),

        const SizedBox(height: 20),

        // GOOGLE BUTTON
        SizedBox(
          width: double.infinity,

          child: OutlinedButton(
            onPressed: auth.isLoading ? null : () => _signIn(context, ref),

            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 56),

              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),

              backgroundColor: colors.surface,

              foregroundColor: colors.onSurface,

              side: BorderSide(color: colors.outlineVariant),
            ),

            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,

              children: [
                // LOADING INDICATOR

                if (isGoogleLoading)
                  SizedBox(
                    width: 22,
                    height: 22,

                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: colors.primary,
                    ),
                  )
                else
                  const _GoogleLogo(),

                const SizedBox(width: 12),

                // BUTTON LABEL
                Flexible(
                  child: Text(
                    isGoogleLoading ? 'Signing in...' : 'Continue with Google',

                    textAlign: TextAlign.center,

                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ==================================================
// GOOGLE LOGO WIDGET
// ==================================================

class _GoogleLogo extends StatelessWidget {
  const _GoogleLogo();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 22,
      height: 22,

      child: CustomPaint(painter: _GoogleLogoPainter()),
    );
  }
}

// ==================================================
// GOOGLE LOGO PAINTER
// ==================================================

class _GoogleLogoPainter extends CustomPainter {
  const _GoogleLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();

    canvas.scale(size.width / 48, size.height / 48);

    final paint = Paint()
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    // RED SECTION

    final red = Path()
      ..moveTo(24, 9.5)
      ..cubicTo(27.54, 9.5, 30.71, 10.72, 33.21, 13.1)
      ..lineTo(40.06, 6.25)
      ..cubicTo(35.9, 2.38, 30.47, 0, 24, 0)
      ..cubicTo(14.62, 0, 6.51, 5.38, 2.56, 13.22)
      ..lineTo(10.54, 19.41)
      ..cubicTo(12.43, 13.72, 17.74, 9.5, 24, 9.5)
      ..close();

    paint.color = const Color(0xFFEA4335);

    canvas.drawPath(red, paint);

    // BLUE SECTION

    final blue = Path()
      ..moveTo(46.98, 24.55)
      ..cubicTo(46.98, 22.98, 46.83, 21.46, 46.6, 20)
      ..lineTo(24, 20)
      ..lineTo(24, 29.02)
      ..lineTo(36.94, 29.02)
      ..cubicTo(36.36, 31.98, 34.73, 34.5, 32.16, 36.2)
      ..lineTo(39.89, 42.2)
      ..cubicTo(44.4, 38.03, 46.98, 31.87, 46.98, 24.55)
      ..close();

    paint.color = const Color(0xFF4285F4);

    canvas.drawPath(blue, paint);

    // YELLOW SECTION

    final yellow = Path()
      ..moveTo(10.53, 28.59)
      ..cubicTo(10.05, 27.13, 9.75, 25.59, 9.75, 24)
      ..cubicTo(9.75, 22.41, 10.02, 20.87, 10.53, 19.41)
      ..lineTo(2.55, 13.22)
      ..cubicTo(0.92, 16.46, 0, 20.12, 0, 24)
      ..cubicTo(0, 27.87, 0.93, 31.53, 2.56, 34.78)
      ..lineTo(10.53, 28.59)
      ..close();

    paint.color = const Color(0xFFFBBC05);

    canvas.drawPath(yellow, paint);

    // GREEN SECTION

    final green = Path()
      ..moveTo(24, 48)
      ..cubicTo(30.48, 48, 35.93, 45.87, 39.91, 42.2)
      ..lineTo(32.18, 36.2)
      ..cubicTo(30.03, 37.65, 27.36, 38.5, 24, 38.5)
      ..cubicTo(17.74, 38.5, 12.43, 34.28, 10.53, 28.59)
      ..lineTo(2.55, 34.78)
      ..cubicTo(6.51, 42.62, 14.62, 48, 24, 48)
      ..close();

    paint.color = const Color(0xFF34A853);

    canvas.drawPath(green, paint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _GoogleLogoPainter oldDelegate) {
    return false;
  }
}
