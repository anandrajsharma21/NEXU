# Master tasks

Statuses are NOT STARTED, IN PROGRESS, IMPLEMENTED, TESTED, BLOCKED and COMPLETE. COMPLETE requires implementation and appropriate verification. See TEST_REPORT for commands, CHANGELOG for changes and [the Day 1–15 checkpoint](DAY_01_15_CHECKPOINT.md) for the feature-level tracker.

| ID | Priority | Work | Depends on | Status | Files or blockers |
| --- | --- | --- | --- | --- | --- |
| AUD-01 | P0 | Repository inventory and baseline | — | IMPLEMENTED | PROJECT_AUDIT, TEST_REPORT. Full release verification pending |
| STAB-01 | P0 | Startup, auth and workspace stability | AUD-01 | IN PROGRESS | main.dart, workspace providers and tests. Reproduce Windows warning |
| ORG-01 | P0 | Workspace selection, discovery and conflict-safe profile updates | STAB-01 | IMPLEMENTED | Workspace and dashboard. Conflict tests pass. Device switch and offline verification pending |
| AUTH-01 | P0 | Display name and password change with reauthentication | STAB-01 | IMPLEMENTED | Auth repository, workspace profile, More. Device verification pending |
| AUTH-02 | P0 | Profile photo, deletion, data export, abuse protection | AUTH-01 | IN PROGRESS | Personal profile JSON export tested. Photo, deletion safeguards and abuse protection remain open |
| ORG-02 | P0 | Verified-email invitation codes, acceptance and decline | ORG-01 | TESTED | Workspace UI and Functions. Two Firestore emulator handler tests. Client smoke test remains |
| ORG-03 | P0 | Member management, ownership transfer, archival and business settings | ORG-02 | TESTED | Roster paging, role changes, suspension, restoration, removal, fresh re-invitation and recipient-approved ownership transfer have emulator coverage. Owner-only archival and restoration passed emulator and widget regressions |
| FIN-01 | P0 | Authorized account creation, archiving, posting, seeding and reversal | ORG-01 | TESTED | Finance callables, rules and UI. Verified via widget, handler and HTTP emulator tests. Device smoke test pending |
| FIN-02 | P1 | Account edits, defaults, reconciliation, paging, custom categories, pending status, analytics and attachments | FIN-01 | IN PROGRESS | Account renaming, a workspace default, custom categories, searchable and filterable transaction history, monthly INR activity and budget comparison are available. Other account edits, reconciliation and attachments remain open |
| OPS-01 | P0 | Inventory ledger, customers and suppliers | ORG-02 | IN PROGRESS | Responsive Stock dashboard, scoped category selector and dialogs have widget coverage. Warehouse transfers and local catalogue migration have emulator coverage |
| OPS-02 | P0 | Sales, purchases and invoice workflows | OPS-01, FIN-01 | IN PROGRESS | Purchase order receipt and cancellation and sales checkout recovery have emulator coverage. Invoice issuance and linked paid-sale credit notes are implemented. Issued PDF export is available. Other transaction recovery and credit-sale adjustments remain open |
| LED-01 | P0 | Double-entry accounting, GST and reporting | OPS-02 | IN PROGRESS | Manual journals, recovery of interrupted new postings, reversals and trial balance are available. Operational postings, formal statements and tax reporting remain open |
| TEAM-01 | P1 | Employees, attendance, payroll and budgets | ORG-02, LED-01 | IN PROGRESS | Monthly budgets, employee profiles, daily attendance and a role-restricted monthly payroll register tested. Payroll reconciliation remains open |
| UX-01 | P1 | Dashboard, settings, themes, localization and accessibility | FIN-01, OPS-02, LED-01 | IN PROGRESS | Workspace dashboard and feature availability |
| BILL-01 | P2 | Entitlements and subscriptions | AUTH-01 | IN PROGRESS | Trusted subscription reads and expiry tested. Live billing excluded |
| QA-01 | P0 | End-to-end, emulator, responsive and reliability verification | Feature workflows | IN PROGRESS | TEST_REPORT |
| REL-01 | P0 | Staging, signed builds, beta, public release | QA-01 | BLOCKED | Approved project IDs, signing identity, store owner and final approval |
