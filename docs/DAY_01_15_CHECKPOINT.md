# Day 1–15 development checkpoint

Updated 17 December 2026 on `feature/customers-step-12`. The tracker groups work into Days 1–4 and Days 5–15 as described in the supplied mission.

The Android emulator and Windows debug app passed native email sign-in, 15 business screens including invoice history, customer and supplier saves, and ledger reconciliation against `demo-nexu`. The startup fix and its regressions are included in the [public checkpoint](https://github.com/anandrajsharma21/NEXU/commit/92e76e27446ad347e08878c64d0d5fa9ce6ea983). [Test report](TEST_REPORT.md)

## Days 1–4

| Work | Status | Evidence or remaining work |
| --- | --- | --- |
| Authentication, verification and recovery | TESTED | Existing Flutter regression coverage and demo callable authorization checks. Email sign-in passed in the Android and Windows debug apps. Native OAuth, verification and recovery checks remain open. |
| Account management | IN PROGRESS | Display name and password change exist. A signed-in user can export their account and matching stored profile as JSON. Profile photo and account deletion remain open. |
| Workspace access, switching and invitations | TESTED | Workspace members supports role changes, suspension, restoration, removal and ownership transfer by recipient consent. Owners can archive from More and restore from workspace selection. Emulator tests cover role checks, discovery, access denial while archived, and preservation of records and memberships. |
| Customers and suppliers | TESTED | Versioned organization-scoped directory workflows and emulator checks. The shared editors adapt across the seven target widths and keep Save and Close reachable with the keyboard visible. The Windows debug app verified creating and reading both types of record. |
| Inventory, stock validation and movement history | TESTED | The responsive Stock dashboard has searchable product cards and tables, category management and movement history. Stock calculations, role-specific reads and purchase price visibility remain covered by automated checks. |
| Inventory browser pagination | TESTED | Loads 50 more records from the selected role-scoped live collection. A widget test passed at 320 px with 1.5× text in dark mode. The inventory layout regression covers seven widths and the product form has a named workspace category selector. |
| Catalogue migration | TESTED | The local backfill preserves the shared field allowlist and leaves source products intact. Live data migration remains pending. |
| Warehouses and stock transfers | TESTED | Inventory → Warehouse stock supports named locations and whole-unit transfers. Existing stock belongs to Default. Sales, receipts and adjustments use Default. Transfers record source and destination balances and reject conflicting replays. |
| Sales search and filters | TESTED | Search line items, sale identifiers and invoice numbers. Sale, payment and finance filters include partially posted credit sales and apply to the loaded history. Widget tests verify combined search and filtering. |
| Transaction recovery and duplicate prevention | IN PROGRESS | Sales checkout, sales returns, customer credit collections, Finance transaction entry, purchase orders, purchase receipts, supplier payments, supplier refunds and new manual journals save outstanding request IDs per user and workspace. On reopening the relevant screen, the operator can confirm a recorded operation or close an unrecorded attempt. Other operations still need restart recovery review. |
| Purchase orders, receipts and supplier payments | TESTED | Owners and admins can place, cancel or receive a full order. Receipt links the order, posts stock and reserves the supplier bill in one transaction. Payment, refund and return forms adapt across the seven target widths and show field validation before closing. |
| Supplier bill reference migration | TESTED | The local backfill previews legacy references with the same normalization as receipt creation and reports duplicate records. Live data migration remains pending. |
| Paid returns and supplier refunds | TESTED | HTTP emulator scenario passed for duplicate receipts, stock, finance and repeat requests. |
| Responsive UI and security QA | IN PROGRESS | Sales and Stock passed at the seven target widths in light and dark modes at 1.0×, 1.5× and 2.0×. Stock coverage includes the three sections and product, adjustment, warehouse and category dialogs. Broader module and dialog coverage, signed-in walkthroughs of every module and Storage review remain open. |

## Days 5–15

| Work | Status | Evidence or remaining work |
| --- | --- | --- |
| Draft invoices | TESTED | Owners and admins can create numbered drafts from Sales and review or void the latest 100 from More. HTTP emulator tests passed for lifecycle and workspace access. Firestore invoice collections deny direct client access. |
| Invoice editing, final numbering and PDF | IN PROGRESS | Issuance locks the draft and assigns a financial-year number. History loads earlier invoices and searches loaded records by buyer, number or reference. Eligible domestic goods sales use a separate tax invoice series, immutable GST snapshots and paginated PDFs. Void drafts can be replaced from the linked sale. Issued invoices support audited reference and payment-term corrections with separate addendum PDFs. Statutory changes to issued invoices remain open. |
| Credit notes and invoice-linked returns | TESTED | Paid- and credit-sale returns update stock and create linked credit notes when an invoice exists. Credit returns reduce receivables first, then record any cash refund due. GST credit notes retain the allocated tax breakdown. |
| Billing, payments, receivables and payables | IN PROGRESS | Credit collections, supplier payments and refund posting exist. Financial activity compares operational receivables and payables with the general ledger from the same snapshot. Issued credit-sale invoices show amounts collected and due and can record or recover payments through the existing receivables transaction. Transaction-level reconciliation and automatic ledger links remain open. |
| Financial accounts and transactions | TESTED | Owners and admins can rename active accounts and choose one default for manual transaction entry. Finance supports custom income and expense categories and loads older transaction history in batches of 50, up to 500 transactions. Search and filters apply to the loaded transactions. Reconciliation remains open. |
| Double-entry, journals and general ledger | IN PROGRESS | Accounting supports manual balanced INR journals, reversing entries and a trial balance over a fixed chart. Chart customization, period closing and links to sales, receipts and other operational events remain open. |
| GST and taxation | IN PROGRESS | GSTR-1 exports cover B2B, B2CL, B2CS, CDNR, domestic CDNUR and separate B2B and B2C HSN summaries for recorded domestic goods. Table 13 export covers recorded domestic GST invoices and credit notes. Interstate consumer credit notes use the original invoice’s issue period to apply the historical threshold. GSTR-2B review compares purchase totals and flags portal-unavailable credit, reverse charge and returns for review. IRP and road e-way bill request JSON is available. Provider submission, acknowledgments, filing, statutory amendments, full ITC eligibility and special supply regimes remain open. |
| Expenses and budgets | IN PROGRESS | Owners and admins can set overall and category-level monthly INR expense budgets and compare them with posted spending. Expense approval workflows remain open. |
| P&L, balance sheet, cash flow, reports and analytics | IN PROGRESS | More → Reports shows monthly completed INR activity by posting date in India. Accounting shows profit and loss, a manual balance sheet, and date-range cash flow classified by operating, investing, financing, and unclassified movements. Cross-module reconciliation and broader analytics remain open. |
| Employees, attendance and payroll | TESTED | More → Employees supports paged profiles, archival, daily attendance and a monthly INR payroll register. Manager responses omit payroll. Payroll disbursement and accounting reconciliation remain open. |
| Dashboard, settings and customization | IN PROGRESS | Dashboard content now follows the shared responsive page width and uses active module labels. The visual review and broader reporting and accessibility coverage remain open. |
| Export and backup | IN PROGRESS | Reports can download monthly activity and outstanding balances as CSV. Workspace owners can download scoped JSON exports of directory, inventory, commerce, finance and workforce data, including nested records. Paginated downloads use a consistent snapshot and support up to 25 MiB per section in the app. Backup restore remains open. |
| Subscription and entitlements | TESTED | Owners and admins can inspect the trusted subscription from More. Missing records resolve to Basic. Cancelled and expired subscriptions return no feature grants. Billing remains inactive. |
| Performance, security and release preparation | IN PROGRESS | Repository review found no Storage client or rules and no App Check integration or callable enforcement. Live Firebase settings, staged attestation, signed-in device tests and release readiness remain open. |

## Verification

The GST reports menu and reporting period dialog have responsive regression coverage across the seven target widths, both themes and all three text scales. Invoice and accounting reports share the date-range picker.

Sales, login, registration, recovery, purchase entry, directory rows and onboarding have responsive regression coverage. Email verification, workspace welcome, selection, creation and settings, invoice issue confirmation, journal entry, payroll entry, the budget editor and Appearance passed at all seven target widths in both themes at 1.0×, 1.5× and 2.0× text. The complete matrix for other screens and dialogs remains open, including live verification of signed-in device flows. Browser viewport smoke coverage is for signed-out onboarding. Android signed-in smoke coverage includes dashboard and Sales in the seeded demo workspace.

- See [TEST_REPORT](TEST_REPORT.md) for commands and results.
- See [SECURITY_REVIEW](SECURITY_REVIEW.md) for the scope and findings of the Firestore review.
- See [Public source release checkpoint](PUBLIC_RELEASE_CHECKPOINT.md) for candidate and publication gates.
- Ten responsive regression files now exercise 600 px and 1440 px alongside the earlier widths. The sanitized candidate passed 107 tests from those files. Full signed-in coverage across every module remains open.
- No status in this checkpoint implies a production deployment or live billing activation.

## Migration rehearsal

After building Functions, set the local emulator environment variables `GCLOUD_PROJECT=demo-nexu` and `FIRESTORE_EMULATOR_HOST=127.0.0.1:<port>` and run either command from the repository root.

```powershell
node functions/scripts/backfill-operations.cjs catalogue <organization-id>
node functions/scripts/backfill-operations.cjs supplier-bills <organization-id>
```

Both commands preview by default. Append `--apply` to apply against the local demo Firestore emulator after a clean preview. The output includes affected record IDs for invalid or duplicate data. Rerunning against a completed workspace reports matching records as unchanged.
