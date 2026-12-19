# Security review

The existing organization rules require verified email, active organization, active correctly scoped membership and consistent owner identity. Cross-organization reads and direct money writes are denied. Finance reads are intended for owner and admin only. Admin SDK handlers must independently verify these claims in the balance transaction.

Open release items include an emulator authorization matrix, authenticated staging workflows, App Check enforcement, rate limiting, Storage rules, account deletion and retention, environment separation and a backup restore drill.

## Local rules and backend changes

The three Finance read collections allow verified active owner and admin access for the current organization. The client cannot write ledger records or read internal receipts. The emulator suite covers authenticated role access, denial across organizations, denial of direct balance mutation, atomic concurrent debits and immutable originals after reversal. Finance receipts and write limits are committed with the mutation.

Invitation tokens are random. Firestore stores the token hash, intended email, authorized inviter, chosen role and expiration. Responding requires a verified matching email. Accepting creates membership and discovery records atomically. Admins can invite managers and employees. Only owners can invite admins. Clients cannot read or write invitation records directly.

## Dependency audit

The initial production dependency scan reported a moderate UUID advisory through Firebase Admin's transitive dependencies. Firebase Admin was upgraded to 14.5.1 and the obsolete test-only peer dependency was removed. The production-only rescan reported zero findings. Review the five moderate findings from the full dependency installation and validate the configured Node 24 runtime in staging.

## December 2026 access review

### App Check and Cloud Storage

The Flutter project has no App Check SDK initialization, and the callable declarations do not enforce App Check. Stage client attestation and verify traffic on the supported targets before enabling enforcement. This repository review did not inspect the live Firebase console. [Flutter App Check setup](https://firebase.google.com/docs/app-check/flutter/default-providers) · [Cloud Functions enforcement](https://firebase.google.com/docs/app-check/cloud-functions)

The application has no Firebase Storage client integration or versioned Storage rules. Workspace exports use authenticated callables and save directly to the selected local destination. A live bucket policy and a staged profile photo upload with owner-scoped rules remain unverified.

Workspace and profile creates and updates apply field allowlists and validate the resulting documents. Workspace authority comes from stored memberships and owner identity. Direct invoice access remains denied, and each invoice callable checks the actor and workspace inside its transaction. The local emulator suite passed 58 Firestore rules tests. [Firestore rules and server SDK access](https://firebase.google.com/docs/firestore/security/get-started)

```json
{
  "score": 4,
  "summary": "Scoped review of the current Firestore workspace, finance and invoice access controls.",
  "findings": [
    {
      "check": "Resource limits",
      "severity": "minor",
      "issue": "Workspace creation validates the full bootstrap transaction but has no visible per-actor provisioning quota.",
      "recommendation": "Add server-enforced provisioning limits before wider rollout."
    },
    {
      "check": "Storage review coverage",
      "severity": "minor",
      "issue": "The repository has no Storage rules configuration to verify.",
      "recommendation": "Add and test scoped Storage rules before enabling profile photos or other file uploads."
    }
  ]
}
```
