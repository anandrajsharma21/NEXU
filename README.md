# NEXU ERP

[![Verify NEXU](https://github.com/anandrajsharma21/NEXU/actions/workflows/verify.yml/badge.svg?branch=main&event=push)](https://github.com/anandrajsharma21/NEXU/actions/workflows/verify.yml)
[![License: GPL v3](https://img.shields.io/badge/License-GPL%20v3-2563eb)](LICENSE)
[![Flutter](https://img.shields.io/badge/Flutter-3.47.9-02569B)](https://flutter.dev/)
[![Dart](https://img.shields.io/badge/Dart-3.13.7-0175C2)](https://dart.dev/)
[![Firebase](https://img.shields.io/badge/Firebase-Emulator%20Suite-FF9100)](https://firebase.google.com/docs/emulator-suite)
[![TypeScript](https://img.shields.io/badge/TypeScript-Functions-3178C6)](https://www.typescriptlang.org/)

NEXU is an open-source, cross-platform enterprise resource planning (ERP) and business management platform built with Flutter and Firebase. Its goal is to give retailers, entrepreneurs, and growing organizations one workspace for day-to-day operations and financial records, with consistent workflows across mobile and desktop.

**Status:** Active development. The public release is intended for local evaluation and contributions using synthetic data. Current financial workflows use INR. See [known limitations](docs/KNOWN_ISSUES.md) and the [roadmap](docs/ROADMAP.md) for unfinished work.

## Implemented features

| Area | Available in the public release |
| --- | --- |
| Accounts and workspaces | Email sign-in, verification and recovery, personal profile export, workspace switching, invitations, roles, membership management, and ownership transfer |
| Customer and supplier directories | Contact records, customer receivables, supplier payables, and outstanding refund balances |
| Inventory | Products and categories, searchable stock records, warehouse stock and transfers, movement history, and estimated stock cost |
| Sales | Paid and credit sales, checkout recovery, customer collections, eligible returns and refunds, and filtered sales history |
| Purchases | Purchase orders, receiving, supplier payments, purchase returns and refunds, and purchase history |
| Documents | Invoice drafts, numbering and issuance, invoice PDF export, and credit notes on eligible paid returns |
| Finance and accounting | Accounts, income, expenses, transfers, transaction categories, balanced manual journals and reversals, and a trial balance |
| Budgets and reporting | Monthly and category expense budgets, monthly activity CSV, current outstanding balances, manual-ledger profit and loss, balance sheet, and classified cash flow |
| Workforce | Employee profiles, attendance, and a role-restricted monthly payroll register |
| Dashboard and settings | Workspace dashboard, business profile, adaptive navigation, and light, dark, and system appearance |
| Subscription entitlements | Read-only plan and feature grant information |

The [feature guide](docs/FEATURES.md) describes workflow boundaries. Work under development includes GST documents and reporting, cross-module general-ledger and invoice reconciliation, payroll disbursement, full workspace backup and restore, and account deletion and workspace archival. Live billing is disabled. Tax compliance outside the current development scope and multi-currency workflows remain unverified.

## Platforms

| Platform | Verification | Development command |
| --- | --- | --- |
| Android | Debug and unsigned release builds compiled, including the App Bundle | `flutter run -d <android-device-id>` |
| Windows | Debug build compiled | `flutter run -d windows` |
| Web | Web build compiled | `flutter run -d chrome` |
| iOS, macOS, Linux | Runner source is included. Builds and plugin compatibility remain unverified. | See [platform setup](docs/SETUP.md) |

Signed-in coverage varies by platform. Build verification confirms compilation. See [known limitations](docs/KNOWN_ISSUES.md) for device testing status. The repository currently has no cleared demo screenshots.

## Architecture and stack

Flutter and Dart provide the application. Riverpod and GoRouter handle state and routes. Firebase Authentication handles identity, Cloud Firestore stores workspace records, and TypeScript Cloud Functions enforce role checks and business rules. Financial and inventory operations use server-side transactions where supported. The Windows client uses the authenticated Firebase callable protocol.

| Path | Contents |
| --- | --- |
| [lib/](lib/) | Flutter app, feature modules, and shared UI and services |
| [functions/](functions/) | TypeScript backend and backend tests |
| [firestore.rules](firestore.rules) and [firestore.indexes.json](firestore.indexes.json) | Database permissions and indexes |
| [test/](test/) and [firestore-tests/](firestore-tests/) | Flutter and Firestore rules tests |
| [android/](android/), [windows/](windows/), [web/](web/), [ios/](ios/), [macos/](macos/), [linux/](linux/) | Platform runners |
| [assets/](assets/), [licenses/](licenses/), and [docs/](docs/) | Assets, notices, and guides |

## Run locally

Install Git, Flutter **3.47.9** with Dart **3.13.7**, Node.js **24** with npm, JDK **21**, and the Firebase CLI. Run `flutter doctor -v` and resolve toolchain issues for your target.

- **Android Studio**. Open the cloned repository, install the Flutter and Dart plugins and the Android SDK, and accept Android SDK licenses. Start a virtual device and select it from `flutter devices`.
- **Windows**. Install Visual Studio with the Desktop development with C++ workload.
- **Web**. Install Chrome for Flutter’s Chrome development target.

```sh
git clone https://github.com/anandrajsharma21/NEXU.git
cd NEXU
flutter pub get --enforce-lockfile
npm --prefix functions ci
npm --prefix functions run build
firebase emulators:start --project demo-nexu --only auth,firestore,functions
```

Keep the emulators running and launch your target in a second terminal using the platform table. Local Windows and web use `127.0.0.1`. Android virtual devices use `10.0.2.2`. See [platform setup](docs/SETUP.md) and [Firebase setup](docs/FIREBASE_SETUP.md) for emulator ports, device routing, and email verification.

To use a Firebase project you own, follow the [hosted Firebase setup](docs/FIREBASE_SETUP.md#use-your-own-firebase-project). Generate your own platform configuration with FlutterFire CLI before explicitly disabling emulator mode. Keep hosted credentials and business records outside public contributions.

## Build and test

```sh
flutter analyze
flutter test
npm --prefix functions run lint
npm --prefix functions run build
flutter build apk --debug
flutter build windows --debug
flutter build web
```

Choose builds supported by your host. The [testing guide](docs/TESTING.md) includes the emulator integration and Firestore rules commands. Use `flutter run` for an emulator-connected demo. Release-mode builds require developer-owned Firebase configuration to run.

## Security, contributions, and project links

Firebase Authentication, Firestore rules, and callable role checks enforce workspace boundaries. Develop with the `demo-nexu` emulators and synthetic records. Follow the [security policy](SECURITY.md) to report a vulnerability privately.

- [Setup](docs/SETUP.md), [Firebase configuration](docs/FIREBASE_SETUP.md), and [testing](docs/TESTING.md)
- [Architecture](docs/ARCHITECTURE.md), [database schema](docs/DATABASE_SCHEMA.md), and [API contracts](docs/API_CONTRACTS.md)
- [Features](docs/FEATURES.md), [roadmap](docs/ROADMAP.md), [known limitations](docs/KNOWN_ISSUES.md), and [changelog](CHANGELOG.md)
- [Contributing](CONTRIBUTING.md), [public release process](docs/RELEASE_PROCESS.md), [issues](https://github.com/anandrajsharma21/NEXU/issues), and [pull requests](https://github.com/anandrajsharma21/NEXU/pulls)

Maintainer [anandrajsharma21](https://github.com/anandrajsharma21) · [GitHub repository](https://github.com/anandrajsharma21/NEXU)

NEXU application source is distributed under the [GNU General Public License v3](LICENSE). The invoice font carries a separate [SIL Open Font License](assets/invoices/OFL.txt). See [third-party notices](THIRD_PARTY_NOTICES.md) for platform assets and dependency licenses.
