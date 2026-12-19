# Release checklist

- [ ] Complete the approved launch workflows and connect only available tools.
- [ ] Verify Android APK and App Bundle and the Windows release build.
- [ ] Confirm application ID and configure the approved release signing identity.
- [ ] Separate development, staging and production Firebase projects.
- [ ] Verify authorization, financial concurrency and tenant isolation locally and in staging.
- [ ] Verify restore, retention, monitoring, billing alerts and rollback.
- [ ] Review privacy policy, terms, account deletion, Data Safety and support details.
- [ ] Prepare icons, screenshots, store descriptions and release notes.
- [ ] Complete internal testing, beta and final product owner approval.

## Android signing

Local release checks produce unsigned artifacts. Signing is opt-in through the Gradle project property `nexuReleaseSigning`. In an approved signing environment, set `ORG_GRADLE_PROJECT_nexuReleaseSigning=true` and inject `NEXU_RELEASE_STORE_FILE`, `NEXU_RELEASE_STORE_PASSWORD`, `NEXU_RELEASE_KEY_ALIAS` and `NEXU_RELEASE_KEY_PASSWORD` from the designated secrets store. The build fails if signing is enabled with incomplete configuration. Verify the final application ID against the intended Play listing and Firebase OAuth registrations.

## Backup and rollback procedure

Use an approved staging project and a separate, access-restricted backup destination. Record the schema version, rules and indexes revision, Functions version, release build number and the associated backup timestamp. Verify an import into an isolated staging database and compare sampled documents, memberships and ledger totals with the export. Record restore duration and agree recovery objectives before allowing production data.

When a release fails verification, pause rollout. Use the previous compatible signed artifact and approved rules and Functions revisions. If a migration has changed write semantics, stop affected writes and validate forward repair or restore in staging before changing live data. Preserve the incident logs and ledger audit history. Production restore and destructive migration require owner approval.

## Reviewable store copy

**Short description:** Manage business workspaces, account balances and transactions.

**Description draft:** Use NEXU to set up a business workspace, invite your team and manage access by role. Record income, expenses and transfers, review account balances and keep corrections visible through transaction reversals. Pick one of three appearance styles and use your preferred light or dark mode.

Before submitting, update the description and capture screenshots from the exact approved release. Confirm that button labels, features, data collection and deletion steps shown in the listing match the submitted build. [Play Console app preparation](https://support.google.com/googleplay/android-developer/answer/9859455?hl=en)

## Local artifacts

The Android APK, unsigned App Bundle and Windows x64 executable were produced locally. Distribution requires the approved release identity, security review, staging smoke tests, privacy and deletion verification, beta and product-owner approval. See [test results](TEST_REPORT.md), [privacy draft](PRIVACY_POLICY_DRAFT.md), [terms draft](TERMS_OF_SERVICE_DRAFT.md) and [Data Safety worksheet](PLAY_DATA_SAFETY_DRAFT.md).
