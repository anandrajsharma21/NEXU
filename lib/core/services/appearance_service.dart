import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme/app_design_style.dart';

class AppearanceService {
  AppearanceService._();

  static final SharedPreferencesAsync _preferences = SharedPreferencesAsync();

  static const String _styleKey = 'nexu_design_style';
  static const String _modeKey = 'nexu_theme_mode';

  static Future<AppDesignStyle> getDesignStyle() async {
    final value = await _preferences.getString(_styleKey);

    return AppDesignStyle.values.firstWhere(
      (style) => style.name == value,
      orElse: () => AppDesignStyle.luxury,
    );
  }

  static Future<ThemeMode> getThemeMode() async {
    final value = await _preferences.getString(_modeKey);

    return ThemeMode.values.firstWhere(
      (mode) => mode.name == value,
      orElse: () => ThemeMode.system,
    );
  }

  static Future<void> saveDesignStyle(AppDesignStyle style) async {
    await _preferences.setString(_styleKey, style.name);
  }

  static Future<void> saveThemeMode(ThemeMode mode) async {
    await _preferences.setString(_modeKey, mode.name);
  }

  static Future<void> reset() async {
    await _preferences.remove(_styleKey);
    await _preferences.remove(_modeKey);
  }
}
