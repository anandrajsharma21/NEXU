# Architecture

Flutter routes select workspaces. Riverpod providers connect feature widgets to repositories and Firebase adapters. Verified identity and active membership are independent of UI access. Rules control Firebase client reads and writes. Callables recheck membership inside a Firestore transaction before Admin SDK mutations. Balances use integer minor units. INR is the finance currency for this implementation. Store timestamps in UTC and set the business display timezone to Asia/Kolkata when reporting is implemented.

New operational modules must share organization ownership and immutable posting identifiers. Sales, purchases and refunds require a single server transaction or a durable, idempotent posting protocol before exposing them in navigation.
