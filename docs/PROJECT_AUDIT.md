# NEXU repository audit

The December 8 audit found an existing Flutter app with feature-first folders, Firebase Auth, Firestore workspace records, GoRouter, Riverpod, and three appearance presets. Email sign-in, registration, verification, reset-email requests, workspace creation and business profile editing have implementation paths. Windows Google sign-in, device behavior and staging were unverified. The accepted changes added startup retry, profile update work and finance authorization and operation receipts.

Finance had Dart models, integer balance arithmetic, queries and callable clients. The screen showed a static empty state, the checked-in rules denied reads and the Functions entry point exported no handlers. Sales and Inventory were placeholder screens. Customers, Suppliers, Purchases, Invoices, Accounting, Taxation, Employees, Budgets, Reports, Automation, Notifications, Intelligence and Subscription had no complete workflow. The Dashboard used fixed content. More listed unavailable tools.

Existing rules enforce verified identity, organization membership, owner consistency and default-deny for future module writes. Storage rules, App Check rollout, privileged member management, rate control, deletion and retention need separate implementation and review. Workspace discovery rereads membership references and loads organizations sequentially. Startup and routing have limited widget coverage. The baseline integration_test directory was empty.

Android uses a template application ID and debug signing for releases. The repository has one Firebase project alias, no verified staging environment, and no approved release identity or signing credentials. Windows build, Android variants, store metadata, legal review, backups and beta evidence are launch gates. Keep existing uncommitted and staged work intact.

## Baseline by product area

| Area | Existing capability | Gaps observed at audit |
| --- | --- | --- |
| Auth | Email/password flows, verification email, reset request, Google on supported targets, session stream | End-to-end reset and OAuth device tests, account management, data export, deletion, and deployment configuration |
| Workspace | Transactional creation, owner membership, default selection, role predicates and profile editing | Reachable switcher, revocation recovery, invitations, administrative roster, transfer and archival |
| Finance | Typed models and domain balance tests | Screen wiring, rules, callable exports, reconciliation, history, categories, aggregation and audit verification |
| Sales and inventory | Route and presentation scaffolds | Real catalog, stock ledger, sales, returns and cross-module posting |
| Customers, suppliers, purchases and invoices | Feature directory scaffolds | Persistence, query, data entry and reporting workflows |
| Accounting, GST, budgets, payroll and reports | Permission and Firestore path groundwork | Operational ledgers, calculators, validation, documents and aggregations |
| Automation, AI, notifications and subscriptions | Directory or permission groundwork | Scheduler, consent, secure server providers, delivery, and entitlements |
| Dashboard and More | Responsive shell and navigation | Live business metrics and lifecycle-aware module availability |
| Appearance | Three palettes, light/dark/system modes and preference storage | Theme persistence and accessibility coverage across devices |
| Release | Android application project and Windows runner | Environment isolation, approved signing, release metadata, legal review, staging and support |

The existing test suite focused on model serialization, permissions, workspace resolution, balance arithmetic and splash widgets. It could pass while the Finance screen, app routing and exported Functions were disconnected.
