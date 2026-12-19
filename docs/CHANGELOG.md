# Changelog

## 14 December 2026 — Public release preparation

- Updated Firestore rules test dependencies to Firebase 13.5.0 and gRPC 1.14.7. The fresh test dependency audit reported zero findings.
- Cleaned the root Git ignore file and added exclusions for local emulator exports and database dumps.
- Prepared a separate emulator-first source candidate and documented the private-to-public release gates.
- Added 600 px and 1440 px to the responsive regression matrix for Stock, Sales, Purchases, invoices, finance, directories and shared workspace layouts.

## Unreleased

- Added a saved language preference and translated shared navigation and language controls for 37 languages.
- Fixed Android demo-mode callable requests so invoice history and other Functions-backed screens work with the local Firebase emulators.
- Prevent the splash timer from replacing a screen that has already opened.
- Added a native workspace smoke test for Android and Windows, covering sign-in, business screens, directory saves and ledger reconciliation.
- Added a GSTR-3B outward reconciliation CSV for recorded domestic taxable goods, with tax-head totals and the interstate unregistered subset by place of supply.
- Large workspace exports now read successive pages from one snapshot and verify owner access on every page.
- Financial activity now compares operational receivables and payables with the corresponding general-ledger balances and exports signed differences.

- Added GSTR-1 CSVs for other consumer supplies and large interstate consumer credit notes. The exports use the original issued invoice to classify interstate credit notes.
- GSTR-2B purchase reviews now include the portal’s reason and follow-up for unavailable credit, reverse charge, return adjustments and unmatched bills.
- Added separate GSTR-1 HSN CSVs for registered and consumer supplies from May 2025 and a Table 13 export for recorded domestic tax invoices and credit notes.
- Sales history now searches by invoice number and filters partially posted sales.

- Added the GSTR-1 B2C large invoice CSV for taxable interstate consumer sales. The export applies the GST Portal threshold for the selected reporting period.
- Fixed date-range overflow in invoice GST reports and accounting by using a scrollable form on narrow screens and at larger text sizes.

- Verified workspace owners can archive and restore a workspace while preserving its records and member roles. Archived workspaces stay out of the active workspace picker.
- Added GSTR-1 Returns Offline Tool CSV exports for regular registered invoices and credit notes, filtered by the workspace GSTIN and chosen period.
- Workspace exports now include employees and their attendance and payroll records, plus nested invoice notes, commercial corrections and category budgets.
- Sales now preserves unconfirmed return request IDs across restarts. Checking an attempt confirms a saved return or closes it atomically so a late request cannot post.

- Credit-sale returns now reduce unpaid balances first and record a refund for any remaining collected amount. Issued invoices retain linked credit notes and reflect the new balance.
- A void draft can be replaced from the linked sale. Earlier drafts keep their identifiers and reasons, and their old actions cannot affect a replacement.
- Added an outward GST return review CSV with invoiced, credited and net amounts by supplier GSTIN, buyer classification, place of supply, HSN, unit and tax rate.
- Added GSTR-2B B2B matching against recorded purchases. The review compares invoice and tax totals and flags supplier returns and unmatched bills for follow-up.
- Added JSON request preparation for domestic B2B e-invoices with optional road e-way bill details.
- Added separate road e-way bill request JSON for eligible taxable goods invoices, including sales to unregistered buyers.
- Issued invoices can carry an audit trail of corrections to references and payment terms, with a separate commercial addendum PDF.

- Added GST tax invoices for domestic taxable goods, with validated GSTINs, place of supply, HSN, units and separate CGST, SGST, UTGST or IGST amounts. Tax invoices and their credits have separate financial-year numbering series.
- Added invoice-linked credit note PDFs and a date-range outward GST register CSV. GST snapshots and register entries are written in the same transaction as invoice issuance or a paid-sale return.
- Added customer payment recording and payment recovery to issued credit-sale invoices.
- Added pagination to invoice history and buyer names to invoice search.
- GST issuance prefills the supplier registration details from the workspace and billing details from the linked customer.

- Added downloadable CSV files for monthly financial activity and outstanding balances, alongside the existing clipboard export.

- Added owner-only JSON downloads for directory, inventory, commerce, and finance records from More.
- Issued invoices show recorded collections and the remaining amount due when linked to a credit sale.

- Added current customer receivables, supplier payables, and supplier refunds due to Reports.
- Added cash-flow classification for manual journals. The date-range report shows operating, investing, financing, and unclassified cash movements.

- Added restart recovery for purchase orders. Purchases can confirm a previously saved order or close an unrecorded attempt before another order is placed.
- Added restart recovery for supplier payments and refunds. Each operation can confirm a recorded settlement or close the unrecorded request.
- Added monthly budgets for individual expense categories, with category spending and budget remaining in Reports.
- Added restart recovery for customer payments on credit sales. Sales can check a pending payment before recording another one.

- Rebuilt Stock around the shared responsive page. Products use a table on wider screens and cards on smaller screens. Categories and stock movements use separate sections, and searches apply to the records already loaded.
- Redesigned product, category, warehouse and stock adjustment dialogs. Product forms show workspace category names, prices in rupees and a single scrolling area with reachable actions.
- Updated customer and supplier editors and purchase payment, refund and return dialogs to use the shared responsive form. Invalid purchase details stay in the dialog with field-level feedback.
- Product editors allow SKU correction after the server rejects a duplicate. Unconfirmed requests retain their original details for retry.

- Added restart recovery for Finance postings and purchase receipts, including purchase-order receipts. Confirmed writes remain recorded. Closing an unposted attempt prevents a late submission with the same request ID.
- Owners and admins can choose a default finance account. The transaction form preselects it and archiving the account clears the preference.
- Workspace members can be removed with an audit entry. A former member needs a new invitation issued after removal to rejoin.
- Added custom income and expense categories with archive and restore controls. Posted transactions retain their category references.
- Added progressive loading to Finance transaction history, keeping existing rows visible while older transactions load.
- Added workspace ownership transfer from the member roster. The selected admin must accept the offer before ownership changes.
- Added Finance transaction search by title, reference, description or account, plus type and status filters.
- Added restart recovery for manual journal postings. Accounting can confirm a recorded entry or close an unposted attempt.

- Fixed scaled-text layout on workspace welcome, selection, business creation, business settings and email verification. The welcome screen links directly to the available invitation-code flow.
- Added conflict-aware financial account renaming with permission checks and safe retries.
- Added invoice search and status filters and made the issue confirmation scroll on short screens. Constrained the ledger layout and fixed the theme preview overflow.
- Added a paginated Workspace Members screen for role changes, suspension and restoration with workspace-scoped authorization and an audit record.

- Reworked Sales into one responsive scrolling page with separate sale entry, cart, payment summary and history sections. Discount and tax entry use rupees and percentages.
- Updated inventory prices, purchase costs and customer collections to use rupees in the UI. Purchase entry adapts to the available width and cart lines show product names and unit costs.
- Made shared confirmation dialogs and the desktop sidebar scroll at reduced viewport heights. Adjusted auth layouts and profile status text for larger fonts and removed the sample balance from Appearance.
- Constrained the dashboard content width, updated the Sales and Inventory shortcut labels, and made the Sales empty state compact.
- Consolidated customer and supplier row actions into a keyboard-accessible menu to leave more width for contact details.
- Replaced onboarding sample balances, counts and charts with compact module icons and kept navigation accessible on short screens.
- Reserved space for the Firebase Auth warning on emulator-configured web builds so it cannot cover the onboarding buttons at the tested widths.
- Added employee profiles, attendance, restricted payroll, personal profile export and date-range reporting for manual journals.
- Added Sales history filters for payment method and posting status, including search across sale lines.
- Added progressive loading to the Inventory browser without changing workspace or role scopes.
- Connected draft invoices to Sales and gave owners and admins an invoice history and void workflow in More.
- Added draft customer references and payment terms with conflict detection and immutable sale totals.
- Added demo emulator coverage for invoice authorization and the paid purchase return and refund lifecycle.
- Added local migration rehearsals for legacy catalogue records and supplier bill reservations.

- Audited the project and recorded the phased release work.
- Resumed the accepted startup, business profile and Finance authorization changes.

- Added five Finance callables with verified membership checks, integer balances, transaction receipts, per-user limits, audit records and immutable ledger reversals.
- Added Finance screens for accounts, postings, reversals, archiving and system categories, and connected the dashboard to active balances.
- Connected workspace switching, removed workspace-list rereads, parallelized organization discovery in batches and handled revoked workspace access.
- Added invitation codes, display-name editing and password changes with reauthentication.
- Removed unfinished module navigation from the current launch surface.
- Added an isolated Firebase emulator mode and opt-in Android release signing.
- Upgraded Firebase Admin and removed an unused test dependency. The production-only npm audit reported zero vulnerabilities.

## 10 December 2026

- Added purchase order creation, cancellation and full receipt, named warehouse stock transfers, monthly INR financial activity, and read-only subscription details.
- Added workspace monthly expense budgets, revision checks, remaining-budget display and access through More.
- Updated the Finance layout for long amounts and included named warehouse balances in inventory valuation.
- Added user-initiated sales checkout recovery after app restart and unlocked purchase forms after a definitive server rejection.
- Added clipboard CSV export for the monthly activity and budget report. The export uses integer paise and includes the month and timezone.
- Added manual double-entry journals, linked reversals, a standard chart of accounts and cumulative debit and credit balances.
- Added final invoice numbering, issuance confirmation and read-only issued invoices.
- Added linked credit notes for partial or full eligible paid-sale returns. Sales shows the credit note number and Invoices shows the amount credited.
- Added offline PDF generation and a native save dialog for issued invoices. Issuance captures party names for future copies.
- Added cumulative manual-ledger profit and loss and balance sheet views, including accumulated earnings in total equity.
