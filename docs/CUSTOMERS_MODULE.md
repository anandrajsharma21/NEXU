# Step 12 — Customers Module

Status: IN PROGRESS — 12.1 customer model and unit tests committed to the feature branch. No Firebase deployment.

## Existing contracts

- Firestore: `organizations/{organizationId}/customers/{customerId}` (already declared in `FirestorePaths`).
- Existing role permissions: `viewCustomers`, `createCustomer`, `editCustomer`, `deleteCustomer`, `viewCustomerCredit`.
- All permissions must be independently enforced by Firestore rules or verified server handlers, not just Flutter UI.
- Workspace ID and user ID are required to scope data providers and prevent cross-tenant snapshots.
- Reuse the existing Manrope typography, three design systems, appearance modes and twelve More Tools cards.
- No client-writable money fields. Outstanding balance derives only from finalized invoice/payment ledger entries in a later step.

## Initial customer schema (version 1)

`organizationId`, `name`, `contactPerson`, `email`, `phone`, `billingAddress`, `gstin`, `notes`, `isArchived`, `createdBy`, `createdAt`, `updatedAt`, `schemaVersion`.

Optional absent strings are `null`, not empty strings. Store Firestore timestamps in UTC. The validation model currently supports the above data contract; future write handlers must normalize and reject unknown fields before persisting.

## Next steps

1. Add authenticated organization-scoped customer write handlers with version-checked updates, soft archival, idempotent request IDs, role permissions and audit receipts.
2. Add deny-by-default client writes, authorized reads and emulator rules tests for all roles, inactive membership and cross-organization access.
3. Add repository and Riverpod providers keyed by user and organization.
4. Add customer list, search, add/edit/archive dialogs and profile screens using existing shared widgets.
5. Add route and existing More Tools card action without changing navigation design.
6. Run Flutter tests, static analysis, emulator security tests, Windows and Android smoke tests. Do not merge until verified.
