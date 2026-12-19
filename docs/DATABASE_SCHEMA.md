# Database schema

`users/{uid}` stores a private profile and default organization ID. `users/{uid}/memberships/{orgId}` is a discovery index. The authoritative role lives at `organizations/{orgId}/members/{uid}` and must agree with the organization's owner ID.

Finance collections under an organization are `financialAccounts`, `financialTransactions`, `transactionCategories` and `financeAuditLogs`. Accounts include opening and current balances in minor units. Posted transactions include source account, optional destination or category, amount, currency, actor and timestamps. A compensating transaction links the original. Audit records store operation, target, actor, time and an intent fingerprint. Preserve IDs across retries and migrations.

Future schemas must use versioned migrations and verify backup and recovery against staging before changing production data.

`organizations/{orgId}/financeWriteLimits/{uid}` is a server-only per-member write counter. A successful mutation updates it within the same transaction as the audit receipt and financial records.

`invitations/{sha256(code)}` stores intended email, organization, inviter, role, expiration and resolution. Clients use callables to access this collection. `organizations/{orgId}/invitationLimits/{uid}` records the daily invitation count for the actor. Retention and deletion of resolved or expired invitation records need a lifecycle policy.

`organizations/{orgId}/journals/{entryId}` stores posted INR journals with balanced debit and credit lines, the original actor, posting time and links between corrections. `organizations/{orgId}/journalBalances/{accountId}` stores cumulative integer totals for the manual chart. The callable commits the journal, its balance changes and its audit receipt in one transaction. Both collections are callable-only.
