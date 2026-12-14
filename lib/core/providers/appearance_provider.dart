import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/appearance_service.dart';
import '../theme/app_design_style.dart';

class AppearanceState {
  final AppDesignStyle designStyle;
  final ThemeMode themeMode;

  const AppearanceState({
    this.designStyle = AppDesignStyle.luxury,
    this.themeMode = ThemeMode.system,
  });

  AppearanceState copyWith({
    AppDesignStyle? designStyle,
    ThemeMode? themeMode,
  }) {
    return AppearanceState(
      designStyle: designStyle ?? this.designStyle,
      themeMode: themeMode ?? this.themeMode,
    );
  }
}

final appearanceProvider =
    NotifierProvider<AppearanceNotifier, AppearanceState>(
      AppearanceNotifier.new,
    );

class AppearanceNotifier extends Notifier<AppearanceState> {
  Future<void> _pendingWrite = Future<void>.value();
  AppearanceState _saved = const AppearanceState();
  int _designWriteVersion = 0;
  int _modeWriteVersion = 0;

  @override
  AppearanceState build() {
    return const AppearanceState();
  }

  Future<void> loadPreferences() async {
    final style = await AppearanceService.getDesignStyle();
    final mode = await AppearanceService.getThemeMode();
    if (!ref.mounted) return;
    _saved = AppearanceState(designStyle: style, themeMode: mode);
    state = _saved;
  }

  Future<void> setDesignStyle(AppDesignStyle style) {
    if (state.designStyle == style) return Future<void>.value();

    final version = ++_designWriteVersion;
    state = state.copyWith(designStyle: style);
    return _enqueue(() async {
      try {
        await AppearanceService.saveDesignStyle(style);
        _saved = _saved.copyWith(designStyle: style);
      } catch (_) {
        if (ref.mounted && version == _designWriteVersion) {
          state = state.copyWith(designStyle: _saved.designStyle);
        }
        rethrow;
      }
    });
  }

  Future<void> setThemeMode(ThemeMode mode) {
    if (state.themeMode == mode) return Future<void>.value();

    final version = ++_modeWriteVersion;
    state = state.copyWith(themeMode: mode);
    return _enqueue(() async {
      try {
        await AppearanceService.saveThemeMode(mode);
        _saved = _saved.copyWith(themeMode: mode);
      } catch (_) {
        if (ref.mounted && version == _modeWriteVersion) {
          state = state.copyWith(themeMode: _saved.themeMode);
        }
        rethrow;
      }
    });
  }

  Future<void> resetAppearance() {
    const defaults = AppearanceState();
    final designVersion = ++_designWriteVersion;
    final modeVersion = ++_modeWriteVersion;
    state = defaults;
    return _enqueue(() async {
      try {
        await AppearanceService.reset();
        _saved = defaults;
      } catch (_) {
        if (ref.mounted) {
          state = state.copyWith(
            designStyle: designVersion == _designWriteVersion ? _saved.designStyle : null,
            themeMode: modeVersion == _modeWriteVersion ? _saved.themeMode : null,
          );
        }
        rethrow;
      }
    });
  }

  Future<void> _enqueue(Future<void> Function() write) {
    final operation = _pendingWrite.then((_) => write());
    _pendingWrite = operation.then<void>((_) {}, onError: (Object _) {});
    return operation;
  }
}
