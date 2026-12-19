# NEXU

NEXU is a Flutter business management app for Indian businesses. It uses Firebase Authentication, Cloud Firestore and Cloud Functions. The current implementation includes workspace onboarding and invitations, a Finance ledger, and appearance settings. The [master task register](docs/MASTER_TASKS.md) records remaining launch work.

## Local development

Use a Flutter SDK with the Dart version required by `pubspec.yaml`, Node 24 for Functions, and the Firebase CLI plus a supported JDK for the Firestore emulator.

```powershell
flutter pub get
npm.cmd --prefix functions ci
npm.cmd --prefix functions run build
firebase.cmd emulators:start --project demo-nexu --only auth,firestore,functions
```

In another terminal, run the app against that emulator project.

```powershell
flutter run --dart-define=NEXU_FIREBASE_EMULATOR=true
```

See the [test report](docs/TEST_REPORT.md) for verification commands, [architecture](docs/ARCHITECTURE.md) for component boundaries and [release checklist](docs/RELEASE_CHECKLIST.md) for signing and staging requirements.
