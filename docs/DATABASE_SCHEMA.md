# Database schema

`users/{uid}` holds the private profile and preferred workspace. `users/{uid}/memberships/{orgId}` supports workspace discovery. The authoritative role and membership status live at `organizations/{orgId}/members/{uid}`.

Workspace-scoped collections store customer and supplier records, products, categories, warehouse stock, stock movements, sales, purchases, invoices, finance transactions and workforce records. Check the path helpers in [Functions source](../functions/src/) and the [Firestore rules](../firestore.rules) before adding a collection, client query or migration.

Money is stored as integer minor units. Posted Finance transactions keep their actor, timestamps and account references. Reversals preserve original postings and add linked compensating records. The manual accounting journal and its running balances are separate from operational Finance entries.

Product catalogue records expose a reduced set of inventory fields. Purchase cost and payroll information have narrower access. Use the published [rules](../firestore.rules), [indexes](../firestore.indexes.json) and [rules tests](../firestore-tests/) as the source of truth for access and query behavior.

Use synthetic records and the local emulators to develop migrations and verify data changes.
