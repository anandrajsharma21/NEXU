import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Brand colors
  static const Color primary = Color(0xFF635BFF);
  static const Color primaryLight = Color(0xFF9B95FF);
  static const Color primaryDark = Color(0xFF4338CA);
  static const Color secondary = Color(0xFF8B5CF6);

  // Status colors
  static const Color success = Color(0xFF10B981);
  static const Color error = Color(0xFFEF4444);
  static const Color warning = Color(0xFFF59E0B);
  static const Color info = Color(0xFF3B82F6);

  // Light theme
  static const Color lightBackground = Color(0xFFF6F7FB);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightText = Color(0xFF111827);
  static const Color lightTextSecondary = Color(0xFF64748B);
  static const Color lightBorder = Color(0xFFE2E8F0);

  // Dark theme
  static const Color darkBackground = Color(0xFF0B101B);
  static const Color darkSurface = Color(0xFF161E2E);
  static const Color darkText = Color(0xFFF8FAFC);
  static const Color darkTextSecondary = Color(0xFF94A3B8);
  static const Color darkBorder = Color(0xFF293548);

  // Common colors
  static const Color white = Colors.white;
  static const Color black = Colors.black;
  static const Color transparent = Colors.transparent;

  // Financial colors
  static const Color income = success;
  static const Color expense = error;
  static const Color transfer = info;
  static const Color pending = warning;

  // Primary gradient
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFF635BFF), Color(0xFF4338CA)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // Premium gradient
  static const LinearGradient premiumGradient = LinearGradient(
    colors: [Color(0xFF635BFF), Color(0xFF8B5CF6), Color(0xFFEC4899)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // Dark gradient
  static const LinearGradient darkGradient = LinearGradient(
    colors: [Color(0xFF161E2E), Color(0xFF0B101B)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}
