# Contributing to NEXU

Use the public [setup guide](docs/SETUP.md) and [Firebase instructions](docs/FIREBASE_SETUP.md) to run locally. Contributors need Git, the documented toolchain, and the `demo-nexu` emulators. Use synthetic fixtures throughout development and testing.

## Make a change

1. Fork the public repository and branch from `main`. Use a descriptive name such as `fix/stock-filter`, `feat/purchase-notes`, or `docs/android-setup`.
2. Follow the existing feature structure, Dart formatting, and TypeScript lint rules. Keep business validation and workspace authorization on the backend. Preserve transaction and retry behavior.
3. Add focused regression coverage for changed behavior. Update the corresponding public guides, feature descriptions, or changelog when behavior or setup changes.
4. Run the [relevant checks](docs/TESTING.md). Include the affected platforms, roles, fixtures, verification commands, and results in your pull request.
5. Use short imperative commit messages such as `Fix stock search at narrow widths`. Keep each pull request focused and address review feedback with follow-up commits.

Reviews check correctness, tenant isolation, replay behavior, accessibility, and test coverage where applicable. Include asset provenance and required notices with any third-party contribution. Contributions must be compatible with the [project license](LICENSE) and preserve applicable [third-party notices](THIRD_PARTY_NOTICES.md).

## Report an issue or request a feature

Use [GitHub issues](https://github.com/anandrajsharma21/NEXU/issues). For a bug, give the public revision, platform, reproduction steps, and expected and observed behavior. For a feature, describe the workflow, affected roles, and expected result. Remove credentials and business records from examples. Use the [private security reporting process](SECURITY.md) for potential vulnerabilities.
