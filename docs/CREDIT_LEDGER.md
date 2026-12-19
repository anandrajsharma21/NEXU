# Credit ledger integration contract (proposed)

## Boundaries
No standalone public callable may create debt or mark it paid without an
authorized source document and the corresponding accounting/payment operation.
Customer and supplier master records never store editable balances.

## Records
Organization-scoped collections: receivables, payables. Each obligation has
organizationId, partyId, sourceType, sourceId, currency, originalMinor,
settledMinor, dueAt, status, createdAt, updatedAt and version. Currency is
immutable. Amounts are safe integer minor units. A deterministic source key
prevents duplicate obligations. Settlement events are immutable, with payment
ID, obligation ID, amount, currency, actor and server timestamp.

## Posting
Sales/invoice posting creates receivables; purchase posting creates payables.
Only posted credit documents create obligations. Source document, obligation,
accounting entries and any immediate payment must commit atomically. Settlement
must atomically update the obligation, create its settlement event, post the
corresponding finance/accounting entry and record an idempotency receipt.
Reversal must use compensating entries, never delete history. Reject
cross-organization parties, mismatched currencies, overpayments and stale
versions. Do not allow archived parties on new credit documents; existing
obligations must remain settleable.

## Authorization
Verified active membership is required. Receivable visibility requires
viewCustomerCredit (owner/admin). Payable visibility is provisionally restricted
to owner/admin until a dedicated permission is approved. Direct client writes
are denied. Financial posting permissions must be checked inside transactions.
Do not expose financial totals through customer or supplier master documents.

## Derived balances
Sum outstanding amounts by party and currency; never sum different currencies.
Use exact integer arithmetic and reject overflow. Overdue means positive
outstanding amount and due date before the business-local current date.
Due dates use the workspace business calendar; timezone semantics need
confirmation. Partial payments preserve the original amount.

## Current implementation
Pure balance/settlement arithmetic only. No live credit posting, settlement
callables, balance queries, UI or finance integration yet. Keep credit
collections denied until their schema and integration tests are ready.
Implement alongside Sales, Purchases and Accounting, not as independent
unbacked money movements.
