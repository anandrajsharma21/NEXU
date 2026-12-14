# Architecture

Flutter code is grouped by feature under `lib/features/`. The application shell and shared theme, widgets, session and Firebase services live under `lib/app/` and `lib/core/`.

Firestore stores data under workspace-scoped paths. Rules check verified identity, active membership and role for direct client reads. Functions use the Admin SDK and independently authorize writes. Related stock and financial mutations use Firestore transactions. Operations with replay support persist request identities alongside their writes. Windows uses the authenticated Firebase callable HTTP protocol because the Windows client lacks a native Functions plugin.

The Flutter layer displays currency in rupees. Server-side finance records retain integer minor units and tax rates in basis points.
