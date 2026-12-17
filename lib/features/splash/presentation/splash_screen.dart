import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/providers/appearance_provider.dart';
import '../../../core/theme/app_design_style.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/widgets/app_logo.dart';

class SplashScreen extends ConsumerStatefulWidget {
  final Widget? nextScreen;
  final VoidCallback? onFinished;

  const SplashScreen({super.key, this.nextScreen, this.onFinished})
    : assert(nextScreen != null || onFinished != null);

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _revealController;
  late final AnimationController _orbitController;
  late final AnimationController _progressController;

  late final Animation<double> _logoScale;
  late final Animation<double> _logoOpacity;
  late final Animation<double> _textOpacity;
  late final Animation<Offset> _textSlide;

  Timer? _timer;

  bool _started = false;
  bool _navigated = false;

  static const _duration = Duration(milliseconds: 2600);

  @override
  void initState() {
    super.initState();

    _revealController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );

    _orbitController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    );

    _progressController = AnimationController(vsync: this, duration: _duration);

    _logoScale = Tween<double>(begin: 0.72, end: 1).animate(
      CurvedAnimation(
        parent: _revealController,
        curve: const Interval(0, 0.75, curve: Curves.easeOutCubic),
      ),
    );

    _logoOpacity = CurvedAnimation(
      parent: _revealController,
      curve: const Interval(0, 0.55, curve: Curves.easeOut),
    );

    _textOpacity = CurvedAnimation(
      parent: _revealController,
      curve: const Interval(0.30, 1, curve: Curves.easeOut),
    );

    _textSlide = Tween<Offset>(begin: const Offset(0, 0.25), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: _revealController,
            curve: const Interval(0.30, 1, curve: Curves.easeOutCubic),
          ),
        );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (_started) return;

    _started = true;

    final reduceMotion = MediaQuery.of(context).disableAnimations;

    if (reduceMotion) {
      _revealController.value = 1;
      _progressController.value = 1;

      _timer = Timer(const Duration(milliseconds: 400), _navigateNext);
    } else {
      _revealController.forward();
      _orbitController.repeat();
      _progressController.forward();

      _timer = Timer(_duration, _navigateNext);
    }
  }

  void _navigateNext() {
    if (!mounted || _navigated || ModalRoute.isCurrentOf(context) == false) {
      return;
    }

    _navigated = true;

    final onFinished = widget.onFinished;
    if (onFinished != null) {
      onFinished();
      return;
    }

    final reduceMotion = MediaQuery.of(context).disableAnimations;

    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 450),

        pageBuilder: (context, animation, secondaryAnimation) {
          return widget.nextScreen!;
        },

        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();

    _revealController.dispose();
    _orbitController.dispose();
    _progressController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appearance = ref.watch(appearanceProvider);

    final brightness = Theme.of(context).brightness;

    final palette = AppPalette.resolve(appearance.designStyle, brightness);

    final isDark = brightness == Brightness.dark;

    final isMinimal = appearance.designStyle == AppDesignStyle.minimal;

    final reduceMotion = MediaQuery.of(context).disableAnimations;

    final background = isMinimal
        ? palette.background
        : isDark
        ? const Color(0xFF090C15)
        : palette.background;

    final foreground = palette.textPrimary;

    final accent = palette.primary;

    return Scaffold(
      backgroundColor: background,

      body: Stack(
        fit: StackFit.expand,

        children: [
          // BACKGROUND GLOW

          if (!isMinimal)
            IgnorePointer(
              child: CustomPaint(
                painter: _SplashBackgroundPainter(
                  color: accent,
                  isDark: isDark,
                ),
              ),
            ),

          // MAIN CONTENT
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxHeight < 500;

                final logoAreaSize = compact ? 140.0 : 250.0;

                return Column(
                  children: [
                    const Spacer(flex: 2),

                    // ANIMATED LOGO
                    SizedBox(
                      width: logoAreaSize,
                      height: logoAreaSize,

                      child: Stack(
                        alignment: Alignment.center,

                        children: [
                          if (!isMinimal)
                            Positioned.fill(
                              child: AnimatedBuilder(
                                animation: _orbitController,

                                builder: (context, child) {
                                  return CustomPaint(
                                    painter: _OrbitalPainter(
                                      progress: reduceMotion
                                          ? 0
                                          : _orbitController.value,
                                      color: accent,
                                    ),
                                  );
                                },
                              ),
                            ),

                          FadeTransition(
                            opacity: _logoOpacity,

                            child: ScaleTransition(
                              scale: _logoScale,

                              child: AppLogo(
                                size: compact ? 100 : 150,

                                showBackground: false,

                                showShadow: !isMinimal,

                                monochrome: isMinimal,

                                foregroundColor: isMinimal
                                    ? foreground
                                    : accent,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // BRAND NAME
                    FadeTransition(
                      opacity: _textOpacity,

                      child: SlideTransition(
                        position: _textSlide,

                        child: Column(
                          children: [
                            Text(
                              'NEXU',

                              style: TextStyle(
                                color: foreground,

                                fontSize: compact ? 32 : 42,

                                fontWeight: FontWeight.w800,

                                letterSpacing: isMinimal ? 5 : 11,
                              ),
                            ),

                            const SizedBox(height: 12),

                            Text(
                              AppConstants.tagline,

                              textAlign: TextAlign.center,

                              style: TextStyle(
                                color: palette.textSecondary,

                                fontSize: 15,

                                fontWeight: FontWeight.w500,

                                letterSpacing: 0.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const Spacer(),

                    // LOADING PROGRESS
                    FadeTransition(
                      opacity: _textOpacity,

                      child: Column(
                        children: [
                          SizedBox(
                            width: 100,

                            child: AnimatedBuilder(
                              animation: _progressController,

                              builder: (context, child) {
                                return ClipRRect(
                                  borderRadius: BorderRadius.circular(100),

                                  child: LinearProgressIndicator(
                                    value: _progressController.value,

                                    minHeight: 3,

                                    backgroundColor: accent.withValues(
                                      alpha: 0.12,
                                    ),

                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      accent,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),

                          const SizedBox(height: 18),

                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),

                            child: Text(
                              'POWERING YOUR AMBITIONS',

                              textAlign: TextAlign.center,

                              style: TextStyle(
                                color: palette.textSecondary,

                                fontSize: 10,

                                fontWeight: FontWeight.w600,

                                letterSpacing: 2,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const Spacer(),

                    // APPLICATION VERSION
                    Padding(
                      padding: const EdgeInsets.only(bottom: 20),

                      child: Text(
                        'VERSION '
                        '${AppConstants.appVersion}',

                        style: TextStyle(
                          color: palette.textSecondary,

                          fontSize: 10,

                          letterSpacing: 1.5,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ==================================================
// BACKGROUND GLOW PAINTER
// ==================================================

class _SplashBackgroundPainter extends CustomPainter {
  final Color color;
  final bool isDark;

  const _SplashBackgroundPainter({required this.color, required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.40);

    final radius = size.shortestSide * 0.75;

    final paint = Paint()
      ..shader = RadialGradient(
        colors: [
          color.withValues(alpha: isDark ? 0.20 : 0.10),
          color.withValues(alpha: 0),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius));

    canvas.drawCircle(center, radius, paint);
  }

  @override
  bool shouldRepaint(covariant _SplashBackgroundPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.isDark != isDark;
  }
}

// ==================================================
// ANIMATED ORBITAL RINGS
// ==================================================

class _OrbitalPainter extends CustomPainter {
  final double progress;
  final Color color;

  const _OrbitalPainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);

    final maxRadius = size.shortestSide / 2;

    final ringPaint = Paint()
      ..color = color.withValues(alpha: 0.13)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    final radii = [maxRadius * 0.60, maxRadius * 0.78, maxRadius * 0.96];

    for (final radius in radii) {
      canvas.drawCircle(center, radius, ringPaint);
    }

    for (int i = 0; i < radii.length; i++) {
      final direction = i.isEven ? 1 : -1;

      final angle = progress * math.pi * 2 * direction + i * 2.1;

      final point = Offset(
        center.dx + radii[i] * math.cos(angle),
        center.dy + radii[i] * math.sin(angle),
      );

      final glowPaint = Paint()
        ..color = color.withValues(alpha: 0.20)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);

      canvas.drawCircle(point, 6, glowPaint);

      final particlePaint = Paint()..color = color.withValues(alpha: 0.85);

      canvas.drawCircle(point, i == 1 ? 3 : 2, particlePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _OrbitalPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.color != color;
  }
}
