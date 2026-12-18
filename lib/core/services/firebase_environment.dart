import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../firebase_options.dart';

abstract final class FirebaseEnvironment {
  static const emulator = bool.fromEnvironment(
    'NEXU_FIREBASE_EMULATOR',
    defaultValue: true,
  );
  static const project = 'demo-nexu';
  static const _emulatorAppName = 'nexu-local';
  static const _demoOptions = FirebaseOptions(
    apiKey: 'demo-api-key',
    appId: '1:123456789:web:0000000000000000',
    messagingSenderId: '123456789',
    projectId: project,
  );

  static FirebaseApp? _emulatorApp;
  static const functionRegion = 'us-central1';
  static const authPort = 9099;
  static const firestorePort = 8080;
  static const functionsPort = 5001;
  static const _configuredHost = String.fromEnvironment('NEXU_EMULATOR_HOST');

  static bool get usesHttpCallable =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.windows ||
          (emulator && defaultTargetPlatform == TargetPlatform.android));

  static String get emulatorHost {
    if (_configuredHost.isNotEmpty) return _configuredHost;
    return !kIsWeb && defaultTargetPlatform == TargetPlatform.android
        ? '10.0.2.2'
        : '127.0.0.1';
  }

  static FirebaseApp get app => _emulatorApp ?? Firebase.app();

  static FirebaseAuth get auth => FirebaseAuth.instanceFor(app: app);

  static FirebaseFirestore get firestore =>
      FirebaseFirestore.instanceFor(app: app);

  static FirebaseFunctions get functions =>
      FirebaseFunctions.instanceFor(app: app, region: functionRegion);

  static Future<void> initialize() async {
    if (kReleaseMode && emulator) {
      throw StateError('Emulator mode requires a development build.');
    }
    if (!emulator) {
      final options = DefaultFirebaseOptions.currentPlatform;
      if (options.projectId.startsWith('demo-')) {
        throw StateError(
          'Configure your Firebase project before switching off emulator mode.',
        );
      }
      await Firebase.initializeApp(options: options);
      return;
    }

    if (_emulatorApp == null) {
      // Loading the named app also discovers any default app provided by the
      // native runner. Firestore's platform factory expects a default app
      // even when the caller passes an explicit app.
      final named = await Firebase.initializeApp(
        name: _emulatorAppName,
        options: _demoOptions,
      );
      final hasDefault = Firebase.apps.any((app) => app.name == '[DEFAULT]');
      _emulatorApp = hasDefault
          ? named
          : await Firebase.initializeApp(options: _demoOptions);
    }
    // emulatorHost has already picked the default for each platform. An
    // explicit loopback host also supports ADB reverse on a physical device.
    await auth.useAuthEmulator(
      emulatorHost,
      authPort,
      automaticHostMapping: false,
    );
    firestore.useFirestoreEmulator(
      emulatorHost,
      firestorePort,
      automaticHostMapping: false,
    );
    if (!usesHttpCallable) {
      functions.useFunctionsEmulator(emulatorHost, functionsPort);
    }
  }
}
