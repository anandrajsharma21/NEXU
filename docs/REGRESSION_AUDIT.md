# NEXU regression audit

## Baseline and evidence

Git contains one commit, `26d6ff5`. The pre-implementation worktree already contained staged, unstaged and untracked edits. The comparison uses that commit, the current Git index, pre-change IDE reads from the earlier audit, and current source. The on-disk backup at `backups/firestore-20261207-172200` contains Firebase configuration only. It does not provide earlier UI snapshots.

| Area | Original evidence | Regression or current finding |
| --- | --- | --- |
| Dashboard | `lib/features/dashboard/presentation/dashboard_screen.dart` used the themed wordmark, welcome section and Business modules grid | Previous pass replaced the original hierarchy and removed Sales, Inventory and Workspace cards while adding genuine balances and workspace switching |
| Navigation | `lib/app/navigation/navigation_destination.dart` and `lib/app/router/app_router.dart` had five indexed destinations | Sales and Stock were removed from the shared list and their routes redirected to Home. Both mobile and desktop lost the destinations |
| More Tools | `lib/features/settings/presentation/more_screen.dart` had a themed twelve-card grid | Grid and its card widget were removed. Account, invitation and business settings additions are functional |
| Typography | `lib/core/theme/app_typography.dart` used `GoogleFonts.manrope` for each text token | Default platform font replaced the original family. Token sizes and weights were retained |
| Palette and shape | `app_theme_engine.dart`, `app_palette.dart`, `app_design_style.dart`, shared cards and premium navigation widgets | Git comparison shows no change to the original palette, three theme styles, shape tokens or navigation animations |
| Login and registration | `login_screen.dart`, `register_screen.dart` and `widgets/google_sign_in_button.dart` | Same shared Google button and email/password controls. The original platform check hid Google on native Windows. No Google provider was removed |
| Google service | `lib/features/auth/data/google_auth_service.dart` used Android native authentication and web popup | Previous pass changed the default Firebase app accessor to support the isolated environment. Provider, cancellation and error mapping survived |
| Finance | `lib/features/finance/presentation/finance_screen.dart` showed an AppEmptyState | The earlier work connected the backend, but used generic action controls and flattened the layout |
| Workspace and appearance | Earlier IDE reads show workspace creation, selection, welcome and shared controls. Appearance already had three presets | Workspace invitation controls were added. Business profile saves now merge distinct concurrent changes. Existing appearance UI changes predate this restoration |
| Splash and onboarding | Tracked splash and onboarding screen sources | Git shows no changes to either screen. `lib/main.dart` gained a separate loading/error shell during initialization |
| Android config | `android/app/build.gradle.kts` originally signed release with debug signing | Release signing is now opt-in and the package ID remains `com.example.nexu`. Signing identities must be registered separately for OAuth |
| Dependencies | `pubspec.yaml`, `pubspec.lock`, `functions/package.json` | The prior work added the callable HTTP client dependency and upgraded backend dependencies. The `google_sign_in` and `firebase_auth` dependencies remain present |
| Deleted screens | Git name-status and the current source tree | Sales and Inventory sources are still present. Their entry points were suppressed |

## Google configuration gap

The checked-in `android/app/google-services.json` contains a web OAuth client and no Android OAuth client certificate entry. Its package matches the Gradle application ID. That file cannot establish the live Google provider state or prove the current debug or release certificate is registered. Firebase Console access and an authorized test account are required to verify live OAuth, account collisions and real Google-based workspace initialization.

## Screenshots and device access

Android Studio reported no running devices when asked for a before screenshot. No before image was reconstructed from the current UI.

## Restoration

- `lib/app/navigation/navigation_destination.dart` and `lib/app/router/app_router.dart` restore the Home, Finance, Sales, Stock and More branch order. The original bottom navigation and desktop sidebar consume the same destination list. `lib/core/constants/feature_availability.dart` defines `NEXU_SHOW_DEVELOPMENT_MODULES`. Debug and profile builds default to showing unfinished tools. Release builds default to hiding them and redirecting direct Sales and Stock links to Home. The flag is configurable at build time.
- `lib/features/settings/presentation/more_screen.dart` restores the original responsive grid and its twelve coming-soon cards. Account settings, the business profile, invitations, appearance, licenses and logout remain accessible.
- `lib/features/dashboard/presentation/dashboard_screen.dart` restores the themed wordmark, welcome section, and original card grid. Finance still reads live balances. The original fixed empty callout is unnecessary for a connected workspace. Workspace selection stays available from the dashboard.
- `lib/features/sales/presentation/sales_screen.dart` and `lib/features/inventory/presentation/inventory_screen.dart` keep the existing destinations and identify their unfinished state.
- `lib/core/theme/app_typography.dart` restores the original Manrope families and weight tokens. `lib/main.dart` applies the same theme engine to the startup shell. The original Google Fonts cache and download behavior applies when Manrope is missing locally.
- `lib/features/finance/presentation/finance_screen.dart` and `lib/features/finance/presentation/widgets/finance_action_dialog.dart` use the existing themed actions, section headers, metric cards and empty states. The same repository, request IDs, callable handlers and ledger rules remain in use.
- `lib/features/auth/data/google_auth_service.dart` and `lib/features/auth/presentation/widgets/google_sign_in_button.dart` share one platform capability check. Both login and registration retain the original Android and web controls. Native Windows displays the availability message and continues to offer email/password.
- `test/regression/premium_ui_test.dart` and `test/regression/session_workspace_test.dart` add regression coverage. `pubspec.yaml` and `pubspec.lock` declare the already resolved preferences test interface as a development dependency so persistence can be exercised through the real appearance notifier.

## OAuth verification boundaries

The original Android path uses the native Google account selector, takes its Google ID token and exchanges it with Firebase Auth. Web uses Firebase's popup flow. `lib/features/auth/data/auth_repository_impl.dart` streams Firebase user changes for routing and signs out of Firebase before platform-specific Google cleanup. `lib/features/auth/presentation/providers/auth_provider.dart` serializes sign-in requests and surfaces loading and errors. `lib/features/auth/data/firebase_auth_error_mapper.dart` preserves the duplicate-account guidance to sign in using the original method. The baseline had no standalone account-linking UI.

Firebase's Android Google provider setup requires enabling Google, registering the SHA-1 of the applicable signing identity and refreshing the downloaded config. Check both SHA-1 and SHA-256 for debug, distribution and Play App Signing identities as applicable. The web client entry provides the server OAuth ID. It does not prove the Android certificate binding. Live provider settings, authorized web domains, native Google account selection, account linking, session restart and real Google logout are separate from the simulated widget session test. [Firebase Android setup](https://firebase.google.com/docs/auth/android/google-signin) · [Firebase OAuth configuration FAQ](https://firebase.google.com/docs/auth/faq-and-troubleshooting)

## Git scope

The restoration touches the navigation, UI, platform eligibility and regression test files listed above. The existing ledger implementation, Firestore rules, transaction handlers, workspace repositories, conflict protection and original auth providers remain in the working tree. The original worktree contained user changes, so Git HEAD alone is not a clean snapshot of the pre-implementation app. No reset or production deployment was used.

## Automated regression results

| Check | Result |
| --- | --- |
| Flutter static analysis | Passed with zero issues |
| Full Flutter suite | 227 passed |
| Regression suite with `NEXU_SHOW_DEVELOPMENT_MODULES=false` | 16 passed |
| Appearance persistence | All three preset names and all three theme modes restored from the preference interface in a new provider container. System mode followed a simulated OS brightness change. Palette, Manrope family and card radius were asserted |
| Auth UI and routing | Android login and registration displayed the Google action. Windows displayed the platform explanation and email/password form. A simulated verified Google session showed loading, redirected to workspace onboarding and returned to Login when the session ended |
| Workspace switching | The existing sheet submitted the chosen organization ID and delivered its selection callback |
| Navigation | Sales and Stock routes and the original five-item shell were tested in development, and restricted links returned to Home with the release flag off |
| Finance | Existing widget tests still exercised request ID reuse and server confirmation. Existing backend tests exercise ledger operations and balance integrity |

### Screen evidence map

| Original surface | Files inspected |
| --- | --- |
| Auth entry | `lib/features/auth/presentation/login_screen.dart`, `lib/features/auth/presentation/register_screen.dart`, `lib/features/auth/presentation/widgets/google_sign_in_button.dart` |
| Startup and onboarding | `lib/main.dart`, `lib/features/splash/presentation/splash_screen.dart`, `lib/features/onboarding/presentation/onboarding_screen.dart` |
| Workspace and business profile | `lib/features/workspace/presentation/screens/workspace_welcome_screen.dart`, `lib/features/workspace/presentation/screens/workspace_selection_screen.dart`, `lib/features/workspace/presentation/screens/create_workspace_screen.dart`, `lib/features/workspace/presentation/screens/business_profile_screen.dart` |
| Account and settings | `lib/features/settings/presentation/appearance_screen.dart`, `lib/features/settings/presentation/widgets/account_profile_card.dart`, `lib/features/settings/presentation/more_screen.dart` |
| Shared visual system | `lib/core/theme/app_design_style.dart`, `lib/core/theme/app_palette.dart`, `lib/core/theme/app_theme_engine.dart`, `lib/core/theme/app_typography.dart`, `lib/core/widgets/app_button.dart`, `lib/core/widgets/app_card.dart`, `lib/core/widgets/app_bento_grid.dart` |
| Navigation | `lib/app/navigation/app_sidebar.dart`, `lib/app/navigation/premium_bottom_navigation.dart`, `lib/app/navigation/navigation_destination.dart`, `lib/app/router/app_router.dart` |

The Lucide package migration and parts of workspace onboarding were already present in the dirty baseline. The lockfile's new direct development dependency changes its classification only and retains the resolved Shared Preferences platform interface version.

## Build and backend verification

| Check | Result |
| --- | --- |
| Firestore rules, isolated `demo-nexu` project | 51 passed |
| Finance and workspace Functions, isolated Auth/Firestore/Functions emulators | 8 passed |
| Functions lint and TypeScript build | Passed |
| Android release APK | Built successfully with the existing unsigned release configuration |
| Windows x64 release | Built successfully |
| Android `signingReport` | Debug SHA-1 and SHA-256 were both present. Live OAuth registration remains unverified |
| Working tree whitespace | `git diff --check` passed |

## Windows runtime regression

The first Windows launch produced a responsive window, but an actual capture showed the startup error screen. The debug trace reported `[core/no-app] No Firebase App '[DEFAULT]' has been created`. Its stack went through `FirebaseFirestorePlatform.instance` while constructing an explicitly named Firestore delegate in `lib/core/services/firebase_environment.dart`. The development bootstrap had initialized only a named Firebase app. The plugin resolves a default app internally before using the named delegate.

The bootstrap now discovers any default app supplied by the native runner. If none exists, it initializes and uses a default app with the isolated `demo-nexu` options. Where the native runner already supplies a default app, NEXU continues to route emulator operations to the named demo app. `lib/main.dart` logs detailed initialization failures only in debug mode.

![Windows app before the Firebase startup fix. The themed retry panel made the failure visible.](NEXU_WINDOWS_AFTER.png)

![Windows app reaches the original NEXU splash on a fresh debug launch after the Firebase startup fix.](NEXU_WINDOWS_STARTUP_FIXED.png)

Android runtime verification remains open. The original emulator was offline, reconnect did not recover it, and a cold boot of Pixel 9 Pro exited with code 1. The Android build and signing report are verified separately. There is no Android screenshot or live Google credential result for this run.

After the Windows startup repair, Flutter analysis passed again, all 227 Flutter tests passed again, and both the unsigned Android release APK and Windows x64 release rebuilt successfully. The Windows screenshot verifies a fresh launch through Firebase initialization into the splash. It does not exercise credential sign-in or session persistence.
