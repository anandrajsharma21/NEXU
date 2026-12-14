# Development setup

Run `flutter doctor -v` and address issues for your target. The dependency lockfiles expect Flutter 3.47.9, Dart 3.13.7 and Node.js 24. Use JDK 21 for the Firebase CLI and Firestore emulator.

- **Android**. Open the Flutter project in Android Studio, install the Flutter and Dart plugins, install the SDK and accept its licenses. Start an Android virtual device and select it with `flutter devices`. Flutter generates local Gradle wrapper files when needed. The default emulator host is `10.0.2.2`.
- **Windows**. Install Visual Studio with Desktop development with C++. Run `flutter run -d windows` or `flutter build windows --debug`.
- **Web**. Install Chrome and run `flutter run -d chrome`. Use `flutter build web` to verify web compilation.
- **Apple and Linux**. Runner sources are present. Check plugin support and tooling before selecting these targets.

See [Firebase setup](FIREBASE_SETUP.md) before launching and [testing](TESTING.md) before submitting a change.
