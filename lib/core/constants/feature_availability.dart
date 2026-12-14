import 'package:flutter/foundation.dart';

abstract final class FeatureAvailability {
  /// Debug/profile builds show the original development module entry points.
  /// Public builds can leave them hidden through the same compile-time flag.
  static const showDevelopmentModules = bool.fromEnvironment(
    'NEXU_SHOW_DEVELOPMENT_MODULES',
    defaultValue: !kReleaseMode,
  );
}
