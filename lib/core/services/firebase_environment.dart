import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../firebase_options.dart';
import '../../firebase_options_beta.dart';
import '../../firebase_options_beta_desktop.dart' as beta_desktop;

import 'package:flutter/services.dart' show appFlavor;

abstract final class FirebaseEnvironment {
  static const emulator = bool.fromEnvironment('NEXU_FIREBASE_EMULATOR');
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
      final isAndroid =
          !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

      const betaFlag = bool.fromEnvironment('NEXU_BETA');

      if (isAndroid && betaFlag && appFlavor != 'beta') {
        throw StateError('Android Beta requires the beta flavor.');
      }

      final isBeta = appFlavor == 'beta' || betaFlag;

      final options = isBeta
          ? (isAndroid
                ? BetaFirebaseOptions.android
                : beta_desktop.DefaultFirebaseOptions.currentPlatform)
          : DefaultFirebaseOptions.currentPlatform;

      final firebaseApp = await Firebase.initializeApp(options: options);

      final expectedProject = isBeta ? 'nexu-beta-anandraj' : 'anandraj-nexu';

      if (firebaseApp.options.projectId != expectedProject) {
        throw StateError('Firebase environment mismatch.');
      }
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
    await auth.useAuthEmulator(emulatorHost, authPort);
    firestore.useFirestoreEmulator(emulatorHost, firestorePort);
    if (!usesHttpCallable) {
      functions.useFunctionsEmulator(emulatorHost, functionsPort);
    }
  }
}
