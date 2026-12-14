import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/app_theme_context.dart';

class AppGlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double blur;
  final double? borderRadius;
  final Color? tintColor;

  const AppGlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.blur = 16,
    this.borderRadius,
    this.tintColor,
  });

  @override
  Widget build(BuildContext context) {
    final radius = borderRadius == null
        ? context.cardRadius
        : BorderRadius.circular(borderRadius!);

    final tint =
        tintColor ?? (context.isDark ? Colors.white : context.colors.surface);

    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: tint.withValues(alpha: context.isDark ? 0.10 : 0.72),
            borderRadius: radius,
            border: Border.all(
              color: Colors.white.withValues(
                alpha: context.isDark ? 0.16 : 0.8,
              ),
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}
