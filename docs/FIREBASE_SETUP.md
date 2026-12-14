# Firebase setup

The bundled development configuration uses `demo-nexu`. Install the [Firebase CLI](https://firebase.google.com/docs/cli), compile Functions with `npm --prefix functions ci` and `npm --prefix functions run build`, then run:

```sh
firebase emulators:start --project demo-nexu --only auth,firestore,functions
```

The default host is `127.0.0.1` for Windows and web and `10.0.2.2` for the Android emulator. Authentication runs on 9099, Firestore on 8080 and Functions on 5001. Add `--dart-define=NEXU_EMULATOR_HOST=<host>` when routing to a different development host. For Android on USB, use `adb reverse` on those ports and set the host to `127.0.0.1`. Keep the emulator UI and services on a trusted local interface. To verify demo email links, use the Authentication emulator output.

## Use your own Firebase project

For your own Firebase project, use a separate checkout and follow the [FlutterFire setup instructions](https://firebase.google.com/docs/flutter/setup). Install `flutterfire_cli` and run `flutterfire configure --project=<your-project-id>` there. Generate platform Firebase configuration for your target and review the matching Firebase project, app IDs, enabled services, Firestore rules and indexes. After configuring the environment, opt into the hosted project with `--dart-define=NEXU_FIREBASE_EMULATOR=false`. The bundled demo configuration rejects hosted mode. Development builds are required to run against the emulators.

Use synthetic records for demo workflows. The demo setup needs no cloud credentials. Review [emulator documentation](https://firebase.google.com/docs/emulator-suite/connect_and_prototype) for setup and troubleshooting.
