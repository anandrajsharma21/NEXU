import 'package:firebase_core/firebase_core.dart';

/// Local development defaults. Generate this file with FlutterFire CLI when
/// configuring a separate Firebase project that you own.
abstract final class DefaultFirebaseOptions {
  static const currentPlatform = FirebaseOptions(
    apiKey: 'demo-api-key',
    appId: '1:123456789:web:0000000000000000',
    messagingSenderId: '123456789',
    projectId: 'demo-nexu',
  );
}
