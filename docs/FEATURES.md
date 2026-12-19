# Features

| Area | Available in this development release |
| --- | --- |
| Authentication and profile | Email sign-in, verification, recovery and personal profile export |
| Workspace | Switching, invitations, role management, membership, owner transfer, and paginated owner-only JSON exports |
| Directory and inventory | Customers, suppliers, products, categories, warehouse stock, transfers and movement history |
| Sales and purchasing | Sales, returns, collections, orders, receipts, payments and supplier refunds |
| Invoices and credit notes | Draft creation and replacement, issuance, PDF export, credit-sale returns and separate commercial correction addenda |
| GST preparation | Outward register, GSTR-1 Offline Tool CSVs for B2B, B2CL, B2CS, domestic credit notes, HSN and recorded issued documents, GSTR-3B outward reconciliation, GSTR-2B purchase matching by supplier and reference with amount and invoice date checks, and JSON request preparation for IRP and road e-way bills |
| Finance and accounting | Accounts, transactions, expenses, budgets, manual journals, reversals, a trial balance and editable ledger account names |
| Reports | Monthly activity, current outstanding balances, receivables and payables reconciliation, CSV downloads for activity and balances, and manual cash-flow statement |
| Workforce | Employee profiles, attendance and a role-restricted monthly payroll register |
| Dashboard and settings | Workspace dashboard, profile settings, and light, dark and system appearance |
| Subscriptions | Read-only plans and feature grants. Live billing remains disabled. |

[Known issues](KNOWN_ISSUES.md) describe workflow limits. The [roadmap](ROADMAP.md) covers planned work.

## Purchase tax review

Enter the unit cost before GST and the GST percentage when adding a purchase line. Enter the supplier invoice date when receiving the purchase or receiving an existing order. GSTR-2B review compares the date with the imported supplier invoice date when both are available. Older receipts without a date are flagged for manual date verification.

Under **Invoices → GST reports → Match GSTR-2B purchases**, import the portal JSON and review the B2B bill counts by follow-up. The dialog lists sections that need a separate review. Save the detailed CSV to see the portal tax amount for each tax head, the purchase amounts, and the date and eligibility follow-up for every bill.

Use **Review GSTR-2B file** to inspect the statement on your device. This action stays available when invoice history is unavailable. The CSV includes the portal tax heads and marks purchase comparison as pending. The file stays on the device and the review makes no writes.

## Ledger account names

Owners and admins can rename accounts under **Accounting → Chart of accounts and trial balance**. Journal entries continue to use the same account IDs and classifications. The new name appears in the trial balance and is included in the owner’s Finance export.

## Interface languages

Use **Language** on the sign-in screen or under **More** to choose a language or follow the device setting. NEXU stores the choice on the device. Shared navigation and the language controls have translations for India’s 22 scheduled languages, English, and 14 other international languages. Flutter controls use available framework translations. Business forms, reports and documents still have English text.
## Stock alerts

Open **More** and select the bell to review low-stock and out-of-stock products from the workspace catalogue. Alerts use the default warehouse quantity and each product’s configured alert level. The inbox reads only catalogue data available to members with inventory access. Read status is saved on the device for each user and workspace. A changed product revision can raise the alert again.
