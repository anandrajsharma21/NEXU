# API contracts

Functions are exported by the [TypeScript entry point](../functions/src/index.ts). Use the [Firebase callable protocol](https://firebase.google.com/docs/functions/callable-reference). The Windows adapter sends the same callable envelope with the signed-in user’s ID token. Requests for workspace operations provide `organizationId`. Each handler checks access for its own operation.

| Area | Example callables |
| --- | --- |
| Workspace | `workspaceCreateInvitation`, `workspaceRespondToInvitation`, `workspaceListMembers`, `workspaceUpdateMember`, `workspaceSubscription` |
| Directory and stock | `customerMutate`, `supplierMutate`, `inventoryCreateProduct`, `inventoryAdjustStock`, `warehouseTransfer` |
| Sales | `salesCheckout`, `salesResolveCheckout`, `salesReturn`, `salesCollectReceivable` |
| Purchasing | `purchaseOrderCreate`, `purchaseReceive`, `purchaseReturn`, `purchasePay` |
| Invoices | `invoiceCreate`, `invoiceList`, `invoiceEdit`, `invoiceIssue`, `invoiceVoid` |
| Finance and reporting | `financeCreateTransaction`, `financeMonthlyActivity`, `financeOutstandingBalances`, `financeSetExpenseBudget` |
| Accounting | `accountingPostJournal`, `accountingResolveJournal`, `accountingPeriod`, `accountingReverseJournal` |
| Workforce | `employeeRoster`, `employeeUpdate` |

Use integer minor units and INR for current finance and journal workflows. For mutations that accept an operation ID, reuse that ID and the same normalized request when retrying an uncertain outcome. For edits that take a revision, send the latest observed revision. Consult the [handler tests](../functions/test/) for exact request and response fields, permissions and replay behavior.

`invoiceList` supports GST register export and read-only GSTR-2B purchase matching. `invoiceEdit` records an issued invoice's commercial correction when the request includes `correctionReason`. The correction has its own revision and preserves the issued invoice and its tax snapshot.
