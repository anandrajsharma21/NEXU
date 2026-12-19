# Test report

## 18 December 2026 localization and local GST checks

The public candidate passed 21 focused tests. Coverage includes language preference persistence, all 37 languages in 320 dp and 1280 dp navigation at 2.0× text scale, layout direction, GST request data and invoice UI. The Android and Windows debug apps opened 15 business screens, opened the IRP and e-way bill dialogs for a seeded registered buyer, checked required fields, and switched to Urdu and back. The Windows app passed Google's mock credential handoff against the Firebase Auth emulator. The Android mock credential request returned a network error. Live provider acceptance and real Google account selection still require designated test environments.

## 17 December 2026 native verification

The Windows debug app and the Android debug app on a 360 dp emulator passed the native smoke test against local `demo-nexu`. Both signed in, opened 15 business screens including invoice history, created a customer and supplier, and loaded ledger reconciliation. The Android Firebase SDK rejected the demo API key before sending callable requests. The successful rerun used the authenticated HTTP callable client for Android emulator mode, and the Functions log confirmed the invoice request and both directory saves.

The public checkout passed 401 Flutter tests. The focused run passed both new splash tests and all three finance tests, including monthly and balances CSV downloads. The six callable transport regression cases passed with emulator mode enabled and again with it disabled. Flutter analysis and focused service analysis reported no issues. Functions lint and all 74 backend tests passed against the local demo services. The native run covers the listed screens and actions. OAuth, live GST provider workflows, and a complete device walkthrough remain open.

## Combined GST, export and accounting verification

All 403 Flutter tests passed. Android, Windows and web debug builds passed. The sanitized public checkout passed 38 invoice tests, five reports and export widget tests, and seven export and reconciliation tests against the local `demo-nexu` emulator. GST Portal acceptance and full signed-in device verification remain open.

## Receivables and payables reconciliation

Functions lint and compilation and four `demo-nexu` balance and credit-sale tests passed. The reconciliation test checks normal ledger sides, negative variances, isolation from another workspace and the older response shape. Five Flutter report and export tests passed, including the negative variance and CSV download action.

## Paginated workspace export

Functions lint and compilation passed. All eight workspace export and lifecycle tests passed on the `demo-nexu` Firestore emulator. Regressions verified a 1,012-record export with concurrent changes, owner access on each continuation, and parent IDs across payroll pages. The existing single-call export remains covered. [Firestore read-only transactions](https://docs.cloud.google.com/firestore/docs/reference/rest/v1/TransactionOptions)

## GSTR-3B outward reconciliation

All 38 invoice tests passed. The GSTR-3B CSV tests cover GSTIN filtering, credit note netting, signed tax totals, interstate consumer subtotals, duplicate detection and invalid tax heads. The export covers recorded domestic taxable goods for Table 3.1(a) and the interstate unregistered subset for Table 3.2. Portal filing and acceptance remain open. [GST Portal GSTR-3B guide](https://tutorial.gst.gov.in/userguide/returns/GSTR3B.htm)

## 15 December combined checkpoint

All 401 Flutter tests passed after the GST and Sales changes. Flutter analysis and focused Sales analysis reported no issues. Android, Windows and web debug builds passed for the GST report checkpoint. Functions lint and compilation passed, and all 19 finance tests passed in the local `demo-nexu` Firestore emulator. The public review branch passed the legacy credit-note emulator regression, 36 invoice tests covering the final GST reports, and the new Sales filter regression. Signed-in device smoke testing and GST Portal acceptance remain open.

## Sales history search and filters

All seven Sales layout tests passed. The new regression searches by invoice number and line-item text, filters partially posted credit sales, and checks the empty state when combined filters exclude every result. The regression also passed in the sanitized public checkout.

## GSTR-1 HSN and issued documents

Flutter analysis, all 400 Flutter tests and the separate 12-test invoice screen run passed. The HSN tests verify the B2B and B2C split, the official headers and UQC values, and net amounts after returns. The issued-document tests verify series gaps and duplicate rejection. Table 13 covers records issued in NEXU. Reconcile external documents and cancellations before filing. The vendor Offline Tool executable is unsigned, so import remains unverified. [GST Portal Table 12 and 13 advisory](https://tutorial.gst.gov.in/downloads/news/updated_advisory_hsn_table12_25042025.pdf)

## GSTR-2B credit follow-up

All 397 Flutter tests passed. The GSTR-2B regression covers portal-unavailable credit, reverse charge, supplier returns, missing status and matched bills that still require an eligibility check. [GST Portal GSTR-2B FAQ](https://tutorial.gst.gov.in/userguide/returns/FAQ_gstr2b.htm)

## Consumer GST return exports

Flutter analysis, 32 invoice tests, Functions lint and compilation, and 19 `demo-nexu` Firestore finance tests passed. Regressions cover B2CS net totals, the CDNUR template, the July-to-August threshold boundary in India, historical invoice links outside the export period, and rejection of a return link with the wrong workspace. Import into the GST Returns Offline Tool remains unverified. [GST Portal GSTR-1 guide](https://tutorial.gst.gov.in/userguide/returns/Creation_of_Outward_Supplies_Return_in_GSTR-1.htm)

## Responsive GST and accounting date ranges

Flutter analysis, all 393 Flutter tests, and Android, Windows and web debug builds passed. The GST menu regression checks 320, 360, 390, 768, 1024, 1280 and 1920 px in light and dark themes at 1.0×, 1.5× and 2.0×. The test also resizes while the date dialog is open and checks that Apply dates remains reachable at 320 px with the keyboard visible. The public checkout passed all 92 invoice and finance tests. The read-only Android emulator installed the debug APK. Android reported an activity launch timeout and the emulator disconnected before signed-in verification.

## GSTR-1 B2C large invoice export

Flutter analysis, all 387 Flutter tests, and Android, Windows and web debug builds passed for the export checkpoint. The new cases verify the B2CL CSV header, registration and place-of-supply filtering, and strict gross invoice value thresholds of ₹250,000 through July 2024 and ₹100,000 from August 2024. Import into the GST Returns Offline Tool remains unverified. [GST Portal GSTR-1 guide](https://tutorial.gst.gov.in/userguide/returns/Creation_of_Outward_Supplies_Return_in_GSTR-1.htm)

## Return recovery and nested workspace exports

Flutter analysis and all 385 Flutter tests passed. Functions lint and compilation passed. Seven backend emulator tests covered export permissions and parent IDs, invoice replacement, and return recovery under concurrent posting. All 61 Firestore rules tests passed, including denial of direct access to closed return attempts. The Sales widget test confirms a saved return attempt can be checked after reopening Sales even when its history view is empty.

Android, Windows and JavaScript web debug builds passed. The signed-in in-app browser walkthrough used synthetic demo data and reached the dashboard, issued and draft invoices, the GSTR-1 date picker and its empty-section feedback, and the workforce export selector. The walkthrough found an outdated Taxation placeholder in More. The follow-up puts the GST tools under the Invoices and GST entry and passed Flutter analysis and 56 targeted tests.

## GSTR-1 Offline Tool exports

Flutter analysis and all 21 invoice tests passed. The B2B and CDNR tests compare the headers against the official templates and check rate grouping, registration filtering, India dates, positive credit-note values and invalid records. The finance emulator verified buyer names on invoice and credit-note register rows. Import into the GST Returns Offline Tool and filing remain unverified. [GST Returns Offline Tool guide](https://tutorial.gst.gov.in/downloads/invoiceuploadofflineutility.pdf)

## Workspace archive and restore

Flutter analysis and all three archive widget tests passed, including restoring from workspace selection and hiding archive controls for admins. Functions lint and compilation passed. The `demo-nexu` run passed 61 Firestore rules tests and both workspace lifecycle tests. The tests cover permissions, archived-workspace pagination, access denial while archived, and preservation of records and memberships on restore.

## Commercial corrections and standalone e-way bill preparation

Flutter analysis, all 381 Flutter tests, and Android, Windows and JavaScript web debug builds passed. Functions lint and compilation passed. The 23-test Firestore selection covered finance, invoice history, credit returns, GSTR-2B purchase matching and append-only commercial corrections. The original issued invoice and its GST amounts remained intact in the correction regression. The standalone e-way bill test checked the unregistered buyer code, invoice totals and road details. Sandbox acceptance of the request files remains open.

## GST portal preparation and reconciliation

Flutter analysis and all 17 invoice tests passed. The four-test Firestore selection checked purchase matching, return flags, permissions and cross-workspace data handling. Local tests verified the outbound return review, GSTR-2B parsing and the IRP request with road transport details. Provider submission and GST Portal acceptance still require sandbox verification.

## Credit-sale returns and draft corrections

The local finance and invoice emulator selection passed 21 tests. It verified credit allocation, refund posting, replay and over-return protection, replacement draft concurrency, and the historical void record.

## GST and invoice checkpoint

- Functions lint and TypeScript compilation passed. The full `demo-nexu` run passed 66 backend tests and 61 Firestore rules tests. The GST tests verified concurrent issuance and replay, GSTIN rejection, local and interstate tax components, cumulative partial-return rounding, credit note numbering, tenant access checks and invoice history across tied timestamps.
- The final full Flutter suite passed 377 tests. All 14 targeted invoice tests also passed after moving search ahead of secondary actions to keep it reachable at 2× text scaling. The GST form was checked at 320, 360, 390, 768, 1024, 1280 and 1920 px, in light and dark themes at 1×, 1.5× and 2×, including a simulated keyboard at 320 px. Tests also generated both GST document PDFs and checked register CSV contents.
- The registration defaults follow-up passed Flutter analysis, all 14 invoice tests, Functions lint and compilation, and two targeted Firestore emulator tests. The form uses the workspace supplier details and the linked customer's billing record as editable starting values.
- Final Android, Windows and JavaScript web debug builds compiled in demo mode. An Android checkpoint APK installed on the read-only Pixel emulator. Pixel Launcher repeatedly timed out before sign-in. Signed-in GST issuance and native downloads still need platform smoke coverage.

## Financial report CSV downloads

Flutter analysis found no issues, all 367 Flutter tests passed, and the Android debug APK compiled in demo emulator mode. Widget tests verified that monthly downloads match the existing clipboard output and outstanding balances include the three exact amounts in minor units. Native file picker interaction was not smoke-tested.

## Workspace export and invoice balances

- Flutter analysis passed and all 367 Flutter tests passed. The export dialog's actions remained accessible at 320 px and 2× text scaling. An admin session did not expose the export.
- Android and Windows debug builds passed with demo Firebase mode enabled. The web build also compiled.
- Functions lint and TypeScript compilation passed. The full `demo-nexu` run on Node 24 passed 62 backend tests and 60 Firestore rules tests. The four new tests cover owner authorization, organization isolation, export pagination, and legacy, partial, settled and invalid invoice balances.

## 14 December 2026 — Sanitized public source candidate

The private journal checkpoint `6de29bb` compiled for Android debug, Windows debug and web. The finance emulator selection passed 19 tests. The sanitized candidate used `demo-nexu`, a fresh Flutter dependency install and a separate Functions lockfile install.

| Verification | Result |
| --- | --- |
| Flutter Doctor | No blocking issues. The Android toolchain reported two ADB binaries. |
| Flutter analysis | No issues found. |
| Flutter test | 365 passed. Includes Stock, Sales, auth, workspace, invoice, finance, payroll form and responsive regression tests. |
| Functions lint and TypeScript | Passed from the candidate directory. |
| Firestore rules | 60 passed with the patched test dependencies on Node 24. |
| Demo backend | 58 passed on Node 24.24.0. Earlier runs hit Functions discovery and cold-start timeouts. The successful run used serial test files and `FUNCTIONS_DISCOVERY_TIMEOUT=90`. |
| Android debug build | Built the sanitized APK. ADB installed it and identified the activity and process. Pixel Launcher and then System UI stalled on the virtual device. Signed-in visual verification remains open. |
| Android unsigned release and App Bundle | Gradle `:app:assembleRelease :app:bundleRelease` passed with `nexuReleaseSigning=false`. `apksigner` and `jarsigner` confirmed both outputs were unsigned. |
| Windows debug build | Built the sanitized `nexu.exe`. Firebase's prebuilt C++ library emitted linker warnings for missing optional debug symbols. |
| Web build | Compiled successfully. Debug mode is required for a runnable emulator-connected app. |
| Firestore test dependency audit | Zero advisories after updating to Firebase 13.5.0 and gRPC 1.14.7. |
| Dart package advisory check | OSV returned zero matches for 115 locked hosted packages. |
| Secret scan | Zero findings in 436 candidate source files checked with Gitleaks. |

The browser automation connection timed out before the local debug web app could be visually inspected. The Windows IDE synchronization was not verified. All backend and device activity used test fixtures and `demo-nexu`.

Ten existing responsive test files now include 600 px and 1440 px. After the change, private Flutter analysis reported no issues and all 365 tests passed. The sanitized run of those files passed 107 widget tests across Stock, Sales, Purchases, invoices, finance, directories and shared workspace layouts. The complete per-screen and per-dialog device matrix remains open.

Initial audit ran `flutter doctor -v`, `flutter pub get`, `flutter analyze` and `flutter test` successfully. The previously verified Flutter run reported 205 passing tests. Functions lint and TypeScript no-emit passed previously against the original entry point. See later verification entries for implementation results.

## Local implementation verification

- Flutter test result after Finance and business-profile regression tests was 209 passing. Finance widget tests cover scope gating and stable request IDs across a failed confirmation. Profile tests cover merging edits to different fields and rejecting collisions on the same field.
- Firebase CLI ran the Auth, Firestore and Functions emulators using `demo-nexu`. The Finance verification run passed 51 rules tests and six backend tests. The HTTP test rejected an unverified Firebase Auth token, accepted the verified owner token, and confirmed the balance and idempotent replay.
- `npm ci` installed under Node 26 while the Functions project targets Node 24. npm reported 32 moderate dependency findings. Match Node 24 and review the dependency report before release.
- Device, signed Android artifacts, offline tenancy, Windows native warnings, staging, external Google OAuth and production are separate verification items.

Run local Firebase services from the repository root with `firebase emulators:start --project demo-nexu --only auth,firestore,functions` after building Functions. Run the Flutter development app with `--dart-define=NEXU_FIREBASE_EMULATOR=true`. Android Emulator uses `10.0.2.2` by default, and other targets use loopback. Override `NEXU_EMULATOR_HOST` for an approved local test host.

## Verification commands

```powershell
flutter doctor -v
flutter pub get
flutter analyze
flutter test
npm.cmd --prefix functions ci
npm.cmd --prefix functions run lint
npm.cmd --prefix functions run build
firebase.cmd emulators:exec --project demo-nexu --only auth,firestore,functions "npm.cmd --prefix firestore-tests test && node --test functions/test/finance.emulator.test.cjs functions/test/finance.callable.test.cjs functions/test/workspace.emulator.test.cjs"
flutter build apk --release
flutter build appbundle --release
flutter build windows --release
```

The combined Firebase suite passed 51 authorization tests and eight backend tests, including two invitation tests. Its HTTP Finance test exercises the exported callable using a real emulator-issued Firebase Auth token. The other backend tests call handlers against the Firestore emulator.

## Release build results

| Build | Result | Local artifact |
| --- | --- | --- |
| Android APK | Passed, unsigned | `build/app/outputs/flutter-apk/app-release.apk` |
| Android App Bundle | Passed, unsigned | `build/app/outputs/bundle/release/app-release.aab` |
| Windows x64 | Passed | `build/windows/x64/runner/Release/nexu.exe` |

The Android build reported warnings about Java native access and an SDK XML version during the clean build. An earlier Windows link emitted LNK4078 and the subsequent Windows verification build succeeded. These runs verify build output. Runtime Firebase behavior, OAuth, staging and signed distribution remain open.

## Final Flutter and dependency checks

- Flutter analysis reported zero issues. The final Flutter run passed 211 tests, up from the 205-test baseline.
- Added tests cover request identity across unconfirmed Finance changes, denied Finance access, exact minor-unit display, and conflict-aware business profile editing.
- Updated Firebase Admin to 14.5.1, removed the unused test helper with an incompatible peer constraint, and regenerated the Functions lockfile. A clean install, lint and TypeScript build passed. The production-only npm audit reported zero vulnerabilities. The install still reported five moderate findings in the full dependency tree.
- `git diff --check` passed. The work is in the existing dirty worktree.

The Android debug build with `--dart-define=NEXU_FIREBASE_EMULATOR=true` passed. The Auth, Firestore and Functions suite was rerun after the Firebase Admin upgrade and passed all 51 rules tests and eight backend tests again.

## 9 December 2026 development checkpoint

- Flutter dependency resolution and static analysis passed. The automated suite passed 252 tests, including the 320 px Inventory pagination regression with scaled text.
- Android and Windows debug builds passed with `--dart-define=NEXU_FIREBASE_EMULATOR=true`. The Android build produced `build/app/outputs/flutter-apk/app-debug.apk`. The Windows build produced `build/windows/x64/runner/Debug/nexu.exe`.
- Functions lint and TypeScript compilation passed. The `demo-nexu` emulator run passed 58 Firestore rules tests and 38 backend tests. The purchase integration test exercised duplicate bill rejection, paid returns, refund replay and stock and ledger balances. The migration test exercised preview, apply, repeat runs and conflict detection.
- After draft editing was added, backend lint, compilation and both targeted emulator suites passed again. The invoice scenario verified edit replay, rejection of stale revisions and rejection of edits after voiding. Flutter analysis, 252 tests and both debug builds also passed on the updated source.
- The Android startup smoke test passed on an isolated copy of the Pixel 9 Pro AVD. ADB installed the debug APK, reported a successful cold launch of `MainActivity` and confirmed onboarding or sign-in in the UI hierarchy. Signed-in, end-to-end device flows remain pending.
- The default emulator ports were in use, so the isolated test run used 19099 for Auth, 18080 for Firestore and 15001 for Functions. The callable tests read `FUNCTIONS_EMULATOR_HOST` and the rules tests use emulator discovery.
- The Functions project targets Node 24. The emulator ran under the installed Node 26.

## 10 December 2026 checkpoint

Purchase orders, warehouse transfers, monthly financial activity and subscription reads passed Functions lint and TypeScript compilation. The demo-nexu run passed 58 Firestore rules tests and 39 backend tests. The warehouse scenario moved stock between two locations in both directions, replayed a transfer and checked that stock in a named warehouse could not be sold from Default. Flutter analysis reported no issues, all 252 Flutter tests passed, and both Android and Windows emulator-configured debug builds succeeded. Signed-in device verification of the new screens remains pending.

### Checkout recovery, budgets and report export

- Flutter analysis reported zero issues. The serial rerun passed all 255 Flutter tests, including recovery ID scoping, narrow-screen budget validation and CSV export, and multi-warehouse stock valuation.
- Functions lint and compilation passed. A final demo-nexu emulator run passed all 58 rules tests and 40 backend tests. The new checks verified budget revision conflicts and role authorization, and confirmed that recovery and a concurrent checkout cannot both close an attempt and post its stock movement.
- The current Android device check was blocked by ADB authentication on the copied emulator. Signed-in device flows remain unverified.

### Manual journal checkpoint

- Flutter analysis reported zero issues on the Accounting changes. All 255 Flutter tests passed. Android and Windows debug builds succeeded with `NEXU_FIREBASE_EMULATOR=true`.
- The first backend integration attempt passed all 58 rules tests and the journal handler test. A native Windows memory allocation error interrupted the broader suite. The verification was rerun serially after the Flutter builds.
- The serial demo-nexu rerun passed all 58 rules tests and 41 backend tests. Functions lint and TypeScript compilation passed. The HTTP integration confirmed journal posting and the trial-balance endpoint without mutating the linked test cash account. Handler tests covered authorization, unbalanced entry rejection, identical and conflicting replays, and preservation of the original entry after reversal.

### Invoice issuance and linked paid returns

Functions lint and TypeScript compilation passed. The first HTTP run encountered an emulator transaction lock timeout. A serial demo-nexu run of the finance and sales suites passed all 10 tests. These covered concurrent invoice issuance, stale revision and role rejection, exact partial and full credit amounts, over-return rejection, and identical retry behavior. The public callable scenario also checked the assigned invoice number and the link between a return and its credit note.
Flutter analysis reported zero issues, all 255 Flutter tests passed and the Android and Windows debug builds succeeded with the invoice and credit-note screens.

### Issued PDF export

The full Flutter suite passed 256 tests. Nine finance emulator tests passed with a regression that changes the seller and buyer names after issue and checks the exported invoice metadata. Functions lint and TypeScript compilation passed. The 50-line PDF sample was rendered and visually checked on both pages after tightening the row spacing. It shows all 50 items, INR 5.50 tax, INR 125.50 total, and the payment terms. The targeted PDF test passed again after that adjustment. Native save dialogs still need signed-in device testing.

### 11 December manual-ledger statements

Flutter analysis reported zero issues and all 257 Flutter tests passed. The new regression checks that net losses flow through accumulated earnings and that assets equal liabilities plus equity. The Android and Windows emulator-configured debug builds succeeded. Signed-in native save-dialog and new statement-screen smoke tests remain open.

### 11 December employee and attendance checkpoint

Functions lint and TypeScript compilation passed. All 10 finance and team handler tests passed on demo-nexu. The team test checked replay, conflicting pay, stale edits, tenant and role enforcement, manager payroll privacy, invalid dates and archival. The existing 257 Flutter regressions passed and a new 320-pixel dark-theme attendance test passed separately.

### 11 December personal profile export

All 260 Flutter tests passed. The export regressions cover serialized Unicode profile data and a mismatched account. Application and test analysis passed. Android and Windows emulator-configured debug builds succeeded during this checkpoint. The native profile file picker still needs interactive verification.

### 11 December date-range manual ledger

All 11 finance and team tests passed against demo-nexu. The new test covers 202 entries across two pages, identical timestamps, IST day boundaries, invalid dates and access control. Functions lint and compilation, Flutter analysis, all 260 Flutter tests and the Android debug build passed. Android accepted a verified demo owner sign-in and opened the seeded workspace. The journal screen itself still needs device smoke verification.

### 11 December responsive UI checkpoint

Application and test analysis passed. All 272 Flutter tests passed. Sales was exercised at 320, 360, 390, 768, 1024, 1280 and 1920 pixels in light and dark modes at 1.0×, 1.5× and 2.0× text scale. The tests cover resizing a mounted screen, long product names and scrolling to checkout with simulated keyboard insets. Login, registration and recovery passed at the seven widths in both modes at 2.0× after fixes for the wordmark and Google sign-in divider.

Android installed and cold-launched the redesigned Sales checkpoint build. A verified demo owner opened the dashboard and Sales. The captured Sales viewport showed the checkout and empty history after a single scroll. The walkthrough surfaced outdated dashboard shortcut labels and an oversized Sales empty state. Both were corrected and checked with the Flutter suite. Browser resizing and signed-in coverage of the other screens remain open.

The Sales and authentication checkpoint compiled for Android, Windows and web. The Purchase widget test preserved an entered ₹12.05 across viewport resizing at 2.0× text scale and showed that cost in the cart. The money regression checks exact conversion at the largest supported amount and rejection of sub-paise input. The inventory regression checks that the combined warehouse valuation renders as ₹7.00.

All 274 Flutter tests passed after updating the inventory formatting assertion and again after the dashboard and empty-state fixes. Flutter analysis reported zero issues. Android, Windows and web debug builds passed for the currency checkpoint.

All 275 Flutter tests and application and test analysis passed with the shared customer and supplier row. A 320-pixel dark-theme test at 2.0× verifies long contact details, a working Edit action and the absence of unavailable actions.

The local web build rendered signed-out onboarding in Chrome at all seven target viewport widths. Visual review at 320 and 1280 pixels surfaced sample financial figures and a large illustration. The revised onboarding removes the sample figures and uses compact module icons. All 276 Flutter tests passed and analysis reported zero issues. A new test steps through all three pages at 320 × 550 pixels and 2.0× text with Skip, Continue, Back and Get started reachable.

Android, Windows and web debug builds passed with the onboarding revision. The next Chrome check found the Firebase emulator warning covering part of the Continue button at 320 pixels. Emulator-configured web builds now reserve space for the warning. The full Flutter suite, analysis and the web debug build passed again. Chrome resized the rebuilt onboarding to all seven target widths and the 320-pixel screenshot confirmed Continue above the warning.

### Workspace and email verification layout

All 286 Flutter tests passed and analysis reported zero issues. Ten widget regressions cover email verification and workspace welcome, selection, creation and settings in light and dark themes at 2.0× across widths from 320 to 1920 pixels. The tests use a long business name and email, verify action visibility, and check the create action with simulated keyboard insets. Device sign-in and invitation submission were outside this layout run.

### Finance and remaining screen layouts

All 297 Flutter tests passed and analysis reported zero issues. New tests cover invoice search and the issue confirmation, the journal entry dialog, payroll entry, the monthly budget dialog and Appearance at all seven widths in both themes at 2.0×. The finance widget test also checks renaming a non-zero balance account and retaining the request ID and name revision on retry.

Functions lint and TypeScript compilation passed. All 12 finance and team handler tests passed on demo-nexu. The rename test checks tenant and role isolation, archived-account rejection, replay and conflicts, stale revisions, and unchanged opening and current balances.

The public HTTP callable test passed with a verified demo owner and rejected an unauthenticated rename. All 58 Firestore security rules tests passed. Android, Windows and web debug compilation also passed during this checkpoint.

### Workspace member access

All 298 Flutter tests passed and analysis reported zero issues. The member editor test also passed separately with a long display name, 2.0× text, and all seven widths in dark mode. It checks the protected owner row, the saved suspension and the refreshed roster. Functions lint, TypeScript and all four workspace emulator tests passed. Emulator coverage includes role restrictions, stale changes, audit replay, suspension and restoration, cross-workspace denial, pagination and skipping invalid membership identities.

Android, Windows and web debug builds passed with the workspace member route. The public demo-nexu HTTP callables rejected an unauthenticated roster request and accepted a verified owner's roster, suspension and restoration requests. The APK installed on the Pixel emulator after boot. Pixel Launcher stopped responding, and repeated NEXU launches timed out before the signed-in screens could be verified.
### Finance posting and purchase receipt recovery

Flutter analysis reported zero issues and all 300 Flutter tests passed. The new tests cover an interrupted Finance posting after remount and the gate on starting a new receipt while an earlier receipt is unresolved. Sales checkout retains its original local storage keys. Functions lint and TypeScript compilation passed. The 13 finance and team handler tests and the public finance callable test passed against demo-nexu. They cover a previously recorded posting, closing a pending ID, replay, refusal of a late posting and actor isolation.

The sales and purchase HTTP scenario passed. It closed an interrupted receipt ID, refused a late submission and verified a recorded purchase-order receipt with inventory, payment and refund assertions.

### Default finance account

All 300 Flutter tests passed. The targeted posting test verifies that the selected default is used when a transaction is entered without changing the account field. Functions lint and TypeScript compilation passed. Fourteen finance and team emulator tests passed, including replacing a previous default, retrying an old request without reapplying it, archiving the current default, and rejecting archived accounts and unauthorized actors. Android, Windows and web debug builds passed during the recovery and default work.

### Member removal and re-invitation

Flutter analysis reported zero issues and all 300 Flutter tests passed with the member removal confirmation and roster refresh. Functions lint, compilation, five workspace emulator tests and all 58 Firestore rules tests passed. The workspace tests cover clearing discovery, denying an older invitation, rejoining on a fresh verified invitation, and rejecting stale access updates after rejoining.

### Expanded layout matrix

Android, Windows and web debug builds passed for the member removal checkpoint. The expanded matrix exercises email verification, workspace setup and settings, invoice confirmation, payroll, budget editing, journal entry and Appearance at all seven widths, in both themes, at 1.0×, 1.5× and 2.0× text. All 60 matrix tests passed and the full suite passed 340 tests. Flutter analysis reported zero issues.

### Custom finance categories

Flutter analysis reported zero issues and all 341 Flutter tests passed. The new widget test creates an income category through both dialogs on a 320-pixel viewport at 2.0× text. Functions lint and compilation passed, along with all 15 finance and team emulator tests on demo-nexu. The category test verifies role checks, repeat requests, duplicate names, protection of system categories, preservation of historical postings, refusal of new postings while archived, and restoration.

Android, Windows and web debug compilation passed for the category checkpoint.

### Finance transaction history

Flutter analysis reported zero issues and all 342 Flutter tests passed. The new widget test loads a 51st transaction, keeps the current 50 visible while loading, checks that the newest row appears once and verifies that the load button disappears at the end of the history.

Android, Windows and web debug builds passed during the Finance history checkpoint.

### Workspace ownership transfer

Flutter analysis reported zero issues and all 343 Flutter tests passed. The new widget test exercises the owner and recipient confirmations at 320 px in dark mode with 2.0× text scaling. Both actions remained reachable by scrolling.

Functions lint and TypeScript compilation passed. All six workspace emulator tests and all 58 existing Firestore rules tests passed on demo-nexu. The new ownership handler test checks offer visibility, actor and revision checks, cancellation, atomic role updates, reversal of ownership permissions for the former owner and replay. The new Firestore rules test passed separately and confirms that the owner and recipient cannot access the internal offer document directly.

Android, Windows and web debug builds passed during the ownership checkpoint. A separate demo-only Android APK also compiled. ADB could see the read-only Pixel 10 Pro emulator, but the emulator did not report boot completion and APK installation failed.

### Finance transaction search and filters

Finance analysis reported zero issues and all 25 targeted widget tests passed. The Finance regression covers search by bill reference, combined filters, a compact no-match state, and the filter layout at all seven widths in both themes at 1.0×, 1.5× and 2.0× text scaling.

### Manual journal recovery

Flutter analysis reported zero issues and all 344 Flutter tests passed. The journal regression interrupts a posting, reopens Accounting and verifies that resolving the saved request re-enables the entry form. Functions lint and compilation passed, along with all 53 backend tests and 59 Firestore rules tests on demo-nexu. A public callable test verified authentication and rejection of a late journal submission after closure. The Android debug APK compiled.

### Stock and Inventory redesign

Flutter analysis reported zero issues and all 356 Flutter tests passed. The Stock matrix covers Products, Categories and Movements, product add/edit/archive, category add/edit/archive, stock in/out and the warehouse balances, creation and transfer views across 320, 360, 390, 768, 1024, 1280 and 1920 px in light and dark at 1.0×, 1.5× and 2.0×. The 320 px product editor retained its actions with simulated keyboard insets. Separate checks cover purchase price visibility, loading 50 older records, valuation across warehouses, and a long category name wrapping in the picker while saving the authorized ID and exact minor-unit price.

The seeded demo showed the desktop table in the Windows app and the narrow Stock dashboard and product editor in the in-app browser. At 320 px, scrolling the editor revealed the low stock threshold while Save and Close stayed available. The visual check found a truncated category menu label. The follow-up widget test verified its wrapping. A read-only Android emulator signed into the same demo workspace and displayed the products and the Add Product editor with both actions visible. The dedicated Chrome automation connection was unavailable in this session.

The Android, Windows and web debug builds compiled with demo-only Firebase configuration.

### Purchase and directory dialog follow-up

Customer and supplier forms were tested at all seven widths at 2.0× text with simulated keyboard insets. The purchase payment, return and refund regressions verify that long dropdown names wrap, invalid details stay visible for correction, and the confirmation remains reachable across the same widths. Flutter analysis reported zero issues, and all 359 Flutter tests passed. Android, Windows and web debug builds compiled during the follow-up.

### Purchase order recovery

Flutter analysis reported zero issues, all 360 Flutter tests passed, and the Android debug APK compiled. The purchase regression checks that a saved order request blocks placement after reopening Purchases until the attempt is resolved. Functions lint, TypeScript compilation and the end-to-end sales and purchase callable test passed on demo-nexu. The callable scenario covered order replay, closure of an unrecorded attempt, rejection of a late order and a race between order creation and recovery. Receipt recovery, stock and payment assertions also passed.

### Supplier settlement recovery

Flutter analysis reported zero issues and all 361 Flutter tests passed. The purchase widget test verifies that an unresolved payment disables further payments until its status is checked. Functions lint, TypeScript compilation and the demo-nexu settlement emulator test passed. The emulator scenario covers a concurrent payment and recovery, separation of payment and refund request IDs, owner authorization, stable replay and the final account and supplier balances.

### Category budgets

Flutter analysis reported zero issues and all 362 Flutter tests passed. The report widget test edits a category budget and verifies its remaining amount. Functions lint, TypeScript compilation and the demo-nexu category-budget test passed, including category and month boundaries, completed postings, permissions, archived categories and conflicting edits. Android, Windows and web debug builds compiled. The category aggregate includes a new Firestore index definition for a later approved deployment.

The standalone headless Chrome Stock regression was stopped after the runner stayed at test loading. It produced no verification result.

### Customer collection recovery

Functions lint and TypeScript compilation passed. The demo-nexu customer collection test verifies that closure and payment cannot both succeed for the same request, that unsupported actors cannot resolve it, and that replay preserves the account balance and remaining credit. The public callable accepted the recovery of a synthetic request and rejected its late submission. All 60 Firestore rules tests passed on an isolated demo emulator, including owner and admin denial of direct access to recovery and category budget records.

Flutter analysis reported zero issues and all 363 tests passed. The Sales widget regression verifies that the pending customer payment blocks another collection after reopening until its status is resolved. Android and Windows debug builds compiled.

### Outstanding balances

Functions lint and TypeScript compilation passed. Both outstanding balance and category-budget emulator tests passed. The balance test covers older records with missing payment fields, partial collections, paid returns and refunds, cancelled sales, unreceived orders, member authorization and tenant isolation. Flutter analysis and 27 targeted report and responsive layout tests passed after updating the category budget test to scroll to its section. Separate aggregation queries retain older records with missing optional fields. [Firestore aggregation behavior](https://firebase.google.com/docs/firestore/query-data/aggregation-queries)

### Classified manual cash flows

Flutter analysis reported zero issues and 364 full-suite tests passed. Two focused Accounting widget tests passed, including the added report-display check and opening and recovering a classified journal entry. Functions lint and compilation passed, along with 19 Finance emulator tests on demo-nexu. The new scenario checks old unclassified entries, classification validation, idempotency, reversals, date ranges and workspace permissions. The final demo-only Android APK compiled.
