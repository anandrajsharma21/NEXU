# Agent handoff

Existing staged and unstaged changes predate this work. Preserve them when reviewing diffs or selecting commits. The Finance client is in `lib/features/finance`, callable handlers belong in `functions/src/finance` and rules tests live in `firestore-tests`. Workspace selection and business profile are the current dependencies for Finance. Start with MASTER_TASKS and TEST_REPORT. Use an emulator project for integration tests and require product-owner approval for live deployments, billing and production signing.

The worktree began with extensive staged and unstaged changes. Use path-scoped commits after reviewing the user's changes and implementation together. No work has been deployed to a live project.

The shared callable client routes FlutterFire on supported platforms and the Firebase HTTPS callable protocol on Windows. Run emulator verification with the explicit project `demo-nexu`. Avoid using the repository's existing project alias for integration tests.

## 10 December checkpoint

Resume from the branch head and the feature-level tracker in DAY_01_15_CHECKPOINT.md. Purchase orders and warehouse transfers have working client and backend paths. Monthly budgets share the Reports screen. Checkout recovery uses actor-scoped local IDs and a server transaction to resolve late submissions. Other financial operations still require their own restart recovery. TEST_REPORT records the verification boundaries.

Accounting now has a fixed manual chart and an audited journal posting path. Accounting shows cumulative statements for the manual ledger. Business-wide statements still depend on operational ledger integration and reconciliation. Migration of opening amounts and pre-existing operational transactions remains open. Use the tracked list of open work for GST, payroll and release verification.
