# Security policy

## Supported versions

Security reports are welcome for the current public `main` development source. Older snapshots have no separate maintenance commitment. Review [known limitations](docs/KNOWN_ISSUES.md) before evaluating NEXU for hosted or business use.

## Report privately

Use [Report a vulnerability](https://github.com/anandrajsharma21/NEXU/security/advisories/new) if GitHub offers that option. If you cannot use it, check the [maintainer’s public GitHub profile](https://github.com/anandrajsharma21) for a private contact method. Use public issues for ordinary bugs. Keep vulnerability reproduction steps, authentication material, private business data, and identifying information in a private channel.

Include the affected commit, component, expected permission boundary, observed impact, and the minimum steps needed to reproduce the issue with synthetic data in `demo-nexu`. Redact records and credentials from logs. The maintainer will triage the report, coordinate a fix where appropriate, and discuss disclosure timing with the reporter.

## Development practices

Use the `demo-nexu` emulators and synthetic data. Validate identity and workspace access on the server, keep Firestore rules aligned with the supported roles, and add regression coverage for security fixes. Review the [testing guide](docs/TESTING.md) and [Firebase setup](docs/FIREBASE_SETUP.md). A hosted installation requires its own configuration, access policy, and security review.
