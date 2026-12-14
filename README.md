# NEXU ERP

NEXU is a multi-workspace ERP application for inventory, sales, purchasing and finance. This source snapshot is intended for local development and evaluation. See the [known issues](docs/KNOWN_ISSUES.md) before relying on a workflow for business records.

- Manage workspace memberships, roles, customers and suppliers.
- Manage products, warehouse stock, movements, sales, returns and purchases.
- Prepare invoices and PDFs, track credit payments and post manual journals.
- Record employee attendance and payroll register entries, and review reports.

The app uses Flutter, Dart, Riverpod and GoRouter. Firebase Authentication and Cloud Firestore handle authentication and storage. TypeScript Cloud Functions enforce workspace permissions and commit business transactions. See the [architecture](docs/ARCHITECTURE.md).

## Run locally

Install Flutter 3.47.9 with Dart 3.13.7, Node.js 24, JDK 21 and the Firebase CLI. Install the Android SDK, Visual Studio C++ desktop workloads or Chrome for your target. See [setup](docs/SETUP.md) for platform instructions.

```sh
flutter pub get
npm --prefix functions ci
npm --prefix functions run build
firebase emulators:start --project demo-nexu --only auth,firestore,functions
```

In another terminal, run `flutter run -d chrome`, `flutter run -d windows` or `flutter run -d <android-device-id>`. Use synthetic records with the included demo configuration. See [Firebase setup](docs/FIREBASE_SETUP.md) to connect a project you own.

## Build and test

```sh
flutter analyze
flutter test
flutter build apk --debug
flutter build windows --debug
flutter build web
```

Build only platforms available on your host. See [testing](docs/TESTING.md) for Functions and Firestore rules verification. View the [feature list](docs/FEATURES.md) and [roadmap](docs/ROADMAP.md).

[Contributing](CONTRIBUTING.md) · [Security reporting](SECURITY.md) · [Changelog](CHANGELOG.md)

NEXU is distributed under the [GNU General Public License v3](LICENSE). The invoice font carries its own [SIL Open Font License](assets/invoices/OFL.txt). Dependencies retain their respective licenses.

See the [third-party notices](THIRD_PARTY_NOTICES.md) for platform assets and fonts.

[Database schema](docs/DATABASE_SCHEMA.md) · [API contracts](docs/API_CONTRACTS.md) · [Public source updates](docs/RELEASE_PROCESS.md)
