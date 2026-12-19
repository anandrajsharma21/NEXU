# Day 2 — Inventory checkpoint

Status: implementation checkpoint; NOT verified or release-ready.

Implemented: product/category CRUD with archive, unique SKU reservation, integer stock and money, atomic stock movements, idempotency receipts, rate limits, role-scoped catalogue, INR input, inventory screen and automated test sources.

Verification gates: Flutter analyze/test, backend lint/build, Firestore rules and callable emulator tests, Android Studio runtime verification. No test pass is claimed.

Open issues: manager product create/edit UI temporarily restricted to prevent blind purchase-cost overwrite; restore with explicit safe field-level mutation design. Existing products require catalogue backfill before rollout. Whole-unit quantities only, 200-record limit, no warehouse transfers, estimated valuation rather than accounting cost-flow. Review existing rules tests for obsolete expectations and verify all callable response contracts. No production deployment.

Local commands (PowerShell):
- git pull --ff-only origin feature/customers-step-12
- flutter pub get
- flutter analyze
- flutter test
- npm.cmd --prefix functions ci
- npm.cmd --prefix functions run lint
- npm.cmd --prefix functions run build
- node --test functions/test/inventory.balance.test.cjs functions/test/inventory.validation.test.cjs
- npm.cmd --prefix firestore-tests ci
- firebase.cmd emulators:exec --project demo-nexu --only auth,firestore,functions "npm.cmd --prefix firestore-tests test && node --test functions/test/inventory.callable.test.cjs"
- flutter run --dart-define=NEXU_FIREBASE_EMULATOR=true (with emulators running separately)

Do not mark Day 2 verified until gates pass. No production deployment without approval.
