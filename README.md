# NEXU

### Enterprise Resource Planning & Business Management

NEXU is a multiplatform business management application designed for Indian businesses, built using Flutter and Firebase.

**Release:** v0.1.0 Beta 1  
**Status:** Public Beta Preview  
**Platforms:** Android · Windows · Web

## Downloads

| Platform | Download |
|---|---|
| Android | [Signed APK](https://github.com/anandrajsharma21/NEXU/releases/download/v0.1.0-beta.1/NEXU-Beta-Android.apk) |
| Windows | [Desktop application](https://github.com/anandrajsharma21/NEXU/releases/download/v0.1.0-beta.1/NEXU-Beta-Windows.zip) |
| Web | [Web package](https://github.com/anandrajsharma21/NEXU/releases/download/v0.1.0-beta.1/NEXU-Beta-Web.zip) |
| Integrity | [SHA256 checksums](https://github.com/anandrajsharma21/NEXU/releases/download/v0.1.0-beta.1/SHA256SUMS.txt) |

## Core Modules

- Authentication and account management
- Organization and workspace management
- Customer and supplier management
- Inventory and warehouse management
- Sales and purchase management
- Finance and accounting
- GST invoicing
- Payment management
- Business dashboards
- Role-based access control
- Application appearance and language settings

Module availability and functionality may vary during Beta development.

## Technology Stack

| Component | Technology |
|---|---|
| Application | Flutter and Dart |
| Backend | Node.js and TypeScript |
| Authentication | Firebase Authentication |
| Database | Cloud Firestore |
| Backend services | Firebase Cloud Functions |
| State management | Riverpod |
| Version control | Git and GitHub |

## Installation

### Android

1. Download the signed APK.
2. Allow installation from the downloading application if prompted.
3. Install and launch NEXU Beta.

### Windows

1. Download and extract the Windows ZIP.
2. Keep all DLL files and application data together.
3. Launch `nexu.exe`.

### Web

1. Download and extract the Web ZIP.
2. Open a terminal inside the extracted folder.
3. Start a local web server:

```bash
python -m http.server 8085 --bind 127.0.0.1
```

4. Open `http://localhost:8085` in your browser.

## Local Development

### Requirements

- Compatible Flutter and Dart SDK
- Node.js 24
- Firebase CLI
- Supported Java Development Kit
- Android Studio for Android development
- Visual Studio C++ desktop development tools for Windows builds

### Setup

```bash
flutter pub get
npm --prefix functions ci
npm --prefix functions run build
```

### Firebase Emulator

```bash
firebase emulators:start --project demo-nexu --only auth,firestore,functions
```

In another terminal:

```bash
flutter run --dart-define=NEXU_FIREBASE_EMULATOR=true
```

### Build Beta Packages

```bash
flutter build apk --release --flavor beta --dart-define=NEXU_BETA=true

flutter build windows --release --dart-define=NEXU_BETA=true

flutter build web --release --dart-define=NEXU_BETA=true
```

Android distribution requires appropriate release signing.

## Testing

```bash
flutter analyze
flutter test
npm --prefix functions run lint
npm --prefix functions run build
```

415 Flutter tests passed during Beta release preparation.

## Security

NEXU uses Firebase Authentication, Firestore security rules, workspace isolation and role-based authorization mechanisms.

Production and Beta Firebase environments are configured separately.

Never commit private signing keys, service account credentials or passwords.

See [SECURITY.md](SECURITY.md) for security reporting information.

## Known Limitations

- Online backend hosting is pending.
- Backend-dependent business operations may be unavailable.
- Web hosting is not currently enabled.
- Complete end-to-end testing and security validation remain pending.
- Public release tags may not correspond exactly to the binary build source.
- This Beta is not intended for production operations or sensitive business data.

## Documentation

- [Architecture](docs/ARCHITECTURE.md)
- [Development task register](docs/MASTER_TASKS.md)
- [Test report](docs/TEST_REPORT.md)
- [Release checklist](docs/RELEASE_CHECKLIST.md)

## Feedback

Report bugs, feature requests and suggestions through [GitHub Issues](https://github.com/anandrajsharma21/NEXU/issues).

## License

See the [LICENSE](LICENSE) file and [Third-Party Notices](THIRD_PARTY_NOTICES.md).

---

**NEXU — Connected Business Management**
