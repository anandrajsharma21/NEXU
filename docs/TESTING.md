# Testing

Run `flutter pub get`, `flutter analyze` and `flutter test` from the repository root. Widget tests include narrow and wide layouts, light and dark themes, and increased text scaling.

```sh
npm --prefix functions ci
npm --prefix functions run lint
npm --prefix functions run build
npm --prefix firestore-tests ci
```

With JDK 21 and the Firebase CLI installed, run the suites from the repository root:

```sh
firebase emulators:exec --project demo-nexu --only auth,firestore,functions "npm --prefix firestore-tests test && node --test --test-concurrency=1 functions/test/*.test.cjs"
```

Keep the demo project flag present and use synthetic fixtures. Emulator-backed tests expect Auth, Firestore and Functions on the configured loopback ports. Smoke test with an emulator account and a demo workspace. Check navigation, role-specific controls, transaction recovery and document export.

The [native workspace smoke test](../integration_test/README.md) runs in the Android and Windows apps. It uses the local Firebase emulators to verify email sign-in, business screens, directory creation and ledger reconciliation.

On 17 December 2026, the Android debug app on a 360 dp emulator and the Windows debug app passed the smoke test against the `demo-nexu` services. Each opened 15 screens, loaded invoice history, saved a customer and supplier, and loaded ledger reconciliation. The callable transport regression passed on all six platform selections with emulator mode enabled and again with it disabled.

The 18 December checks exercised the GST request dialogs and switched to Urdu and back in the native apps. Windows passed the Google credential handoff with a synthetic Firebase Auth emulator identity. The Android Google credential probe returned a network error. Live Google sign-in and external GST sandbox submission are separate checks. See the [Auth emulator guide](https://firebase.google.com/docs/emulator-suite/connect_auth) and [GST sandbox provider directory](https://tutorial.gst.gov.in/downloads/news/e-invoice_api_integration_guide_irps.pdf).

If the CLI times out discovering Functions during startup, set `FUNCTIONS_DISCOVERY_TIMEOUT=90` for the emulator command and rerun it. The CI workflow uses this discovery timeout.

## Purchase GST reconciliation checkpoint

Flutter analysis reported no issues and all 415 Flutter tests passed. The purchase entry regression checks decimal GST input at nine viewport widths with 2.0× text. The two GSTR-2B tests passed on the `demo-nexu` Firestore emulator, covering tenant and role restrictions, date and amount mismatches, legacy receipts, purchase returns, and retrying a taxable purchase without receiving stock twice. The Functions type check and lint and the Android debug APK build also passed.

## Ledger account names checkpoint

Flutter analysis reported no issues and all 416 Flutter tests passed. The rename regression uses a 320 px viewport at 2.0× text. The `demo-nexu` suites passed 60 Firestore rules tests and 73 backend tests. They cover access checks, stale edits, retries, and preservation of account classification, journal balances, and cash flow. Android, Windows and web debug builds completed.

The Android emulator and Windows app signed in to the registered-buyer demo workspace, opened 15 business screens, saved a customer and supplier, loaded ledger reconciliation and validated required fields in both GST request dialogs. Both switched to Urdu and back. Windows also passed the synthetic Google credential handoff. Chrome opened the same 15 signed-in routes at 390 px and 1280 px, and a separate Chrome session confirmed a renamed ledger account persisted and restored its original name. Live OAuth, physical Android and GST provider acceptance remain open.

## GSTR-2B review checkpoint

The GSTR-2B review checkpoint passed Flutter analysis, all 418 Flutter tests, and Android and web debug builds. The review dialog keeps both actions reachable in light and dark themes at 320, 360, 390, 768, 1024, 1280 and 1920 px with 2.0× text. Chrome at 390 px imported two synthetic B2B bills through the file picker, matched them against `demo-nexu`, showed their follow-up counts and downloaded the CSV with all four tax heads. The signed debug APK installed and launched on the Android emulator.

## IRP and e-way bill request checks

Both JSON exports check that original line amounts, discounts, tax heads and document totals reconcile before preparing a request. The regression covers valid exports and rejects incorrect invoice totals, discounts, header tax amounts and local invoices with interstate tax. All 419 Flutter tests passed, including 41 invoice and GST tests. The Android debug APK built successfully and its v2 signature verified. External submission and acknowledgment verification require the GST sandbox.

## Local GSTR-2B file review

Flutter analysis reported no issues and all 420 Flutter tests passed. The subsequent run of all 42 invoice and GST tests covers selecting a statement and exporting its CSV while invoice history is unavailable. The export preserves the portal tax heads, leaves purchase figures blank, and marks comparison as pending.

## Android test APK over USB

Build the debug app with local demo services and a loopback host. Start the Firebase emulators on the development machine and use an emulator account with a workspace and a low-stock product.

```powershell
flutter build apk --debug --dart-define=NEXU_FIREBASE_EMULATOR=true --dart-define=NEXU_EMULATOR_HOST=127.0.0.1
adb reverse tcp:9099 tcp:9099
adb reverse tcp:8080 tcp:8080
adb reverse tcp:5001 tcp:5001
adb install build/app/outputs/flutter-apk/app-debug.apk
```

Keep the device attached for this build. When more than one device is attached, add `-s DEVICE_SERIAL` to the ADB commands. Open **More** and select the bell to review stock alerts.
