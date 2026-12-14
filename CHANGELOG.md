# Changelog

## Unreleased

- Restored the contribution guide, security policy, changelog, and third-party notices.
- Expanded the README and clarified platform support, emulator setup, known limitations, and links to developer documentation.

## Initial public development release

Published as [`7e477db`](https://github.com/anandrajsharma21/NEXU/commit/7e477db1900643503a2598846e6ab0718e8897a2).

- Added the public source for workspace access, customer and supplier directories, inventory and warehouses, sales and purchasing, invoice PDFs and eligible credit notes, financial and manual journal workflows, budgets, reports, and workforce records.
- Included adaptive Stock, Sales, Purchasing, directory, profile, and workspace layouts with responsive regression coverage.
- Included transaction recovery for selected checkout, posting, and settlement workflows. Inventory and finance history use paged reads.
- Made `demo-nexu` the default development environment. Included role and isolation tests, a lockfile with the patched Firestore test SDK dependencies, and a CI workflow for source verification.
- Documented limitations in [known issues](docs/KNOWN_ISSUES.md). This was the first public source release.
