import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTypography {
  AppTypography._();

  static TextTheme textTheme(Color textColor) {
    return TextTheme(
      displayLarge: _style(48, FontWeight.w800, textColor),
      displayMedium: _style(40, FontWeight.w800, textColor),
      displaySmall: _style(32, FontWeight.w700, textColor),

      headlineLarge: _style(30, FontWeight.w800, textColor),
      headlineMedium: _style(26, FontWeight.w700, textColor),
      headlineSmall: _style(24, FontWeight.w700, textColor),

      titleLarge: _style(22, FontWeight.w700, textColor),
      titleMedium: _style(18, FontWeight.w600, textColor),
      titleSmall: _style(16, FontWeight.w600, textColor),

      bodyLarge: _style(16, FontWeight.w400, textColor),
      bodyMedium: _style(14, FontWeight.w400, textColor),
      bodySmall: _style(12, FontWeight.w400, textColor),

      labelLarge: _style(16, FontWeight.w700, textColor),
      labelMedium: _style(14, FontWeight.w600, textColor),
      labelSmall: _style(11, FontWeight.w600, textColor),
    );
  }

  static TextStyle _style(double size, FontWeight weight, Color color) {
    return GoogleFonts.manrope(
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: 1.4,
    );
  }
}
