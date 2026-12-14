import 'package:flutter/material.dart';

extension AppThemeContext on BuildContext {
  ThemeData get theme => Theme.of(this);

  ColorScheme get colors => theme.colorScheme;

  TextTheme get typography => theme.textTheme;

  bool get isDark => theme.brightness == Brightness.dark;

  bool get reduceMotion => MediaQuery.of(this).disableAnimations;

  double get screenWidth => MediaQuery.sizeOf(this).width;

  bool get isMobile => screenWidth < 600;

  bool get isTablet => screenWidth >= 600 && screenWidth < 1024;

  bool get isDesktop => screenWidth >= 1024;

  Color get surface => colors.surface;

  Color get primary => colors.primary;

  Color get secondaryText => colors.onSurfaceVariant;

  Color get background => theme.scaffoldBackgroundColor;

  BorderRadius get cardRadius {
    final shape = theme.cardTheme.shape;

    if (shape is RoundedRectangleBorder) {
      return shape.borderRadius.resolve(Directionality.of(this));
    }

    return BorderRadius.circular(20);
  }
}
