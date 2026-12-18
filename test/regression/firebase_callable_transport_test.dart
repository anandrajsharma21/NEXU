import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexu/core/services/firebase_environment.dart';

void main() {
  for (final (platform, usesHttp) in [
    (TargetPlatform.android, FirebaseEnvironment.emulator),
    (TargetPlatform.windows, true),
    (TargetPlatform.iOS, false),
    (TargetPlatform.macOS, false),
    (TargetPlatform.linux, false),
    (TargetPlatform.fuchsia, false),
  ]) {
    test('selects the callable transport for ${platform.name}', () {
      final previousPlatform = debugDefaultTargetPlatformOverride;
      debugDefaultTargetPlatformOverride = platform;
      addTearDown(() => debugDefaultTargetPlatformOverride = previousPlatform);

      expect(FirebaseEnvironment.usesHttpCallable, !kIsWeb && usesHttp);
    });
  }
}
