# API contracts

## Workspace export

`workspaceExport` accepts `organizationId` and `section` (`directory`, `inventory`, `commerce`, `finance`, or `workforce`) from the verified active workspace owner. With `paged: true` it returns a JSON record map, the snapshot timestamp, a collection manifest on the first page and a continuation until the section is complete. Pass each `next` value unchanged as `continuation`. Pages use the same Firestore read timestamp and require current and snapshot owner access. Each page is bounded by 100 records and two mebibytes of record payload. The Flutter download assembles the selected section up to 25 MiB. Nested attendance, payroll, invoice notes, commercial corrections and category budgets include `parentId`. The original single-call response and its limits remain available to existing clients.

`salesResolveReturn` accepts `organizationId` and the original `requestId`. It returns `recorded` for a saved return or `closed` after atomically preventing an unrecorded attempt from posting. It requires verified owner or administrator access and is scoped to the actor who began the return.

The Firebase finance callables require verified owner or administrator membership for the organization passed in `organizationId`. Successful operations return `{success: true, id}`. Send integer minor units and INR. Use the same account or transaction ID and normalized payload when retrying uncertain failures.

| Callable | Intent |
| --- | --- |
| financeCreateAccount | Create account from name, type, currency and opening balance |
| financeCreateTransaction | Post income, expense or transfer to an authorized account |
| financeInitializeCategories | Create missing system categories |
| financeArchiveAccount | Archive an account with zero balance |
| financeReverseTransaction | Post a compensating transaction with a reason |

Status, audit actor and balance changes are server controlled.

The Windows client uses the same verified-user bearer token and callable request format through HTTPS. Other supported clients use FlutterFire. See [Firebase callable protocol](https://firebase.google.com/docs/functions/callable-reference).

The server stores one write-limit counter per finance actor and organization. It accepts up to 60 new successful operations per minute. Matching retries return the stored result before consuming quota.

## Workspace invitations

`workspaceCreateInvitation({organizationId, email, role})` returns a code and millisecond expiration. An active owner can invite admins, managers and employees. An active admin can invite managers and employees.

`workspaceRespondToInvitation({code, accept})` returns the organization ID and accepted or rejected status. The recipient must have a verified matching email. Accepting creates the membership and discovery reference in one transaction.

## Invoice drafts

Each callable requires a verified email and active owner or admin membership in the requested workspace.

| Callable | Request and result |
| --- | --- |
| `invoiceCreate` | Accepts `organizationId` and `saleId`. Creates a numbered draft from the completed sale snapshot and returns `{success: true, id}`. |
| `invoiceList` | Accepts `organizationId`. Returns up to 100 recent drafts and voided invoices with their lines, minor-unit totals, editable details and revisions. |
| `invoiceEdit` | Accepts `organizationId`, `invoiceId`, `revision`, `reference` and `paymentTerms`. Use the revision returned by the list. Matching retries succeed. Conflicting edits return `aborted`. |
| `invoiceVoid` | Accepts `organizationId`, `invoiceId` and `reason`. Records the void and clears the sale's active invoice link in one transaction. |

The server controls sale lines, amounts and draft numbering. Edits apply to customer reference and payment terms while the invoice is a draft.

## Purchase orders

`purchaseOrderCreate` accepts the same supplier, line items, reference and request ID as an unpaid receipt. It records an order without posting stock or finance. Owners and admins can pass its ID to `purchaseReceive` with the original lines, supplier and an actual bill reference. One full receipt fulfills the order. `purchaseOrderCancel` accepts the workspace and order IDs and closes an outstanding order. Cancellation and receipt compete on the same transaction document.

## Warehouse stock

`warehouseCreate` registers a named workspace location. `warehouseBalances` lists locations and whole-unit balances for one product. `warehouseTransfer` accepts the workspace, product, source and destination IDs, a positive quantity and a retry request ID. The special location ID `default` uses the existing product stock field. Sales and operational receipts use this location. Other locations keep separate balances until stock is transferred.

## Reports and entitlements

`financeMonthlyActivity` accepts the workspace, year and month. It totals completed INR income, expense and transfer entries using Indian calendar month boundaries. All three totals and the membership check use one read-only transaction.

`workspaceSubscription` returns the plan, effective status and current grants. A trusted `subscriptions/{organizationId}` record uses schema version 1 with `organizationId`, `plan`, `status`, `validUntil` (Firestore timestamp) and `features` (string array). Missing records use Basic. Only active or trial records within their validity period supply grants.

Monthly expense budgets use the same organization and reporting period as financial activity. The report includes `budgetMinor` and `budgetRevision` when a budget exists. `financeSetExpenseBudget` accepts `year`, `month`, `organizationId`, the last observed `revision` (zero for a new budget) and a non-negative integer `amountMinor` in INR paise. An identical retry by the original actor returns its receipt. Concurrent edits require a fresh report.

## Checkout recovery

Before sending a cart, Sales stores its generated request ID under the signed-in user and workspace on the device. The cashier can use `salesResolveCheckout` with `organizationId` and `requestId` to resolve an uncertain outcome. The callable checks current membership, then returns the sale ID and either `recorded` or `closed`. Closing an unposted attempt writes a permanent marker in the same transactional read set used by checkout. A delayed checkout for that ID cannot deduct stock or post income after closure. The device drops the ID after confirmation. An unposted cart must be re-entered after restart.

## Manual accounting

Owners and admins can use `accountingOverview` for a fixed INR chart of accounts, its debit and credit totals and the latest 50 journals. `accountingPostJournal` accepts `organizationId`, a unique `id`, a `memo` and two to twenty lines with `accountId`, `debitMinor` and `creditMinor`. Exactly one side of each line must be positive and the entry must balance across at least two accounts. `accountingReverseJournal` accepts `organizationId`, the original `id` and a `reason`. Its linked opposite entry preserves the original posting. Journal lines, running totals and idempotency receipts commit atomically. The manual ledger records entries made in Accounting. Operational receipts and Finance transactions have separate ledgers.

## Invoice issuance

Owners and admins call `invoiceIssue` with the workspace, invoice ID and current draft revision. The transaction checks the completed sale link and records the final number, actor and issuance timestamp. The series uses the April financial year boundary in India and starts at one per workspace each year. An identical retry returns the assigned number. Issued documents are locked against draft edits and voids.
An eligible paid-sale return against an issued invoice creates a numbered credit note, updates the invoice credited amount and records the refund receipt in one transaction. The return request ID prevents a retry from crediting the invoice twice. Sales shows the note number and Invoices shows total credits.
