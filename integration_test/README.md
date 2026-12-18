# Native workspace smoke test

Install the Functions dependencies, then build the handlers and start the emulators from the repository root.

```powershell
npm --prefix functions run build
firebase emulators:start --project demo-nexu --only auth,firestore,functions
```

Wait for the Functions emulator to initialize `invoiceList`. Create a verified test user with an active owner workspace and seed an issued GST invoice for a registered buyer. Use synthetic data.

Save these settings in a local, ignored file such as `build/native-test-env.json`. Use the email and password for the emulator test user.

```json
{
  "NEXU_FIREBASE_EMULATOR": "true",
  "NEXU_TEST_EMAIL": "owner@example.test",
  "NEXU_TEST_PASSWORD": "local-test-password"
}
```

```powershell
flutter test integration_test/native_workspace_test.dart -d windows --dart-define-from-file=build/native-test-env.json
flutter test integration_test/native_workspace_test.dart -d <android-emulator-id> --dart-define-from-file=build/native-test-env.json
```

The test signs in, opens the principal business screens, saves a customer and supplier, and loads receivable and payable reconciliation. It also checks required fields in the GST request dialogs and switches the interface language to Urdu and back. On Windows it verifies Google's mock credential handoff in a separate Firebase Auth emulator session. Run it against an isolated demo workspace because it creates directory records and a mock user. Live Google account selection and GST provider submission require separate test environments.
