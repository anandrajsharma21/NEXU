# Public source release checkpoint

Updated 14 December 2026. The private development checkout is `D:\NEXU`, and the private GitHub branch is `NEXU1/feature/customers-step-12`. The public `NEXU` repository is separate. The candidate in `D:\NEXU-Public` was exported from private commit `6de29bbadf0460585beb6b5a4b3a2990e874b037` and updated against private development commit `166b7256f4fd79882f90d320cca3549d43b3070d`. It was published as [public development release `7e477db`](https://github.com/anandrajsharma21/NEXU/commit/7e477db1900643503a2598846e6ab0718e8897a2).

| Gate | Status | Evidence or remaining work |
| --- | --- | --- |
| Private repository identity and synchronization | VERIFIED | GitHub confirmed distinct repositories and private checkout origin. The journal commit was fetched, pushed and checked on the private development ref. |
| Day 1–15 delivery | IN PROGRESS | See the [development checkpoint](DAY_01_15_CHECKPOINT.md) for open functionality and coverage. |
| Private source and history scan | VERIFIED | Gitleaks 8.30.1 scanned 207 commits and a clean export of 553 tracked files. It reported six Firebase client API-key matches and one App Check debug documentation example. The current local Firebase configuration edit remains outside the export. |
| Candidate isolation and safe Firebase configuration | VERIFIED | Gitleaks returned zero matches on the exact 439-file Git index. Emulator mode defaults to `demo-nexu`. Hosted mode requires regenerated non-demo options. The release-build guard remains in place. |
| Documentation and CI | VERIFIED | GitHub rendered the README. The source includes architecture, database schema, API contracts, setup, testing and a release procedure. The [inaugural hosted CI run](https://github.com/anandrajsharma21/NEXU/actions/runs/49229431029) passed. |
| Dependency audit | VERIFIED | The production Functions audit reported zero. The full Functions audit reported five moderate development-tool findings. The Firestore test audit initially reported four high findings from the same transitive gRPC advisory. The update resolved Firebase 13.5.0 and gRPC 1.14.7. A fresh audit passed with zero findings. OSV returned zero matches for 115 hosted Dart packages. |
| Candidate verification | VERIFIED | Locked Flutter dependency resolution, analysis and all 365 tests passed on the publication candidate. Functions lint and TypeScript compilation were rerun. The prior 60 Firestore rules tests, 58 backend tests and Web, Windows debug, Android debug APK, unsigned release APK and unsigned App Bundle builds cover unchanged application and build inputs. Signed-in Android and browser device checks remain unverified. |
| Licensing and final security review | VERIFIED | GPLv3, the invoice font OFL and Flutter notices were retained. All 36 platform image and icon files matched a fresh Flutter 3.47.9 template. Reviewed dependency notices and lockfile license metadata for the source distribution. The release contains no application binaries or dependency caches. |
| Fresh public Git and publication | COMPLETED | The public repository contains a single root commit on `main`. GitHub's public API confirmed the 439-file tree and required files. There is no private history, tag or branch. Description and all 12 requested topics were verified. |

## Audit disposition

Private Git history contains Firebase client configuration and legacy backup copies of Firestore rules and configuration. The working tree contains ignored local backups and diagnostic files. These are excluded by the public source allowlist. The two historical Windows screenshots and all private audit, checkpoint and handoff documents are excluded from the candidate. No scanner output containing matched values is part of either checkpoint or candidate.

Firebase client API keys identify an app and project. Their restrictions still need separate verification in the owner’s Google Cloud console. If an affected key has access beyond its intended Firebase APIs, restrict or rotate it in coordination with the owner. The matched skill text is an example and was excluded with the entire skill directory. [Firebase API-key guidance](https://firebase.google.com/docs/projects/api-keys)

The rules review covers stored workspace membership, verified identity, owner continuity, field validation and backend authorization. App Check enforcement, authenticated staging workflows, provisioning controls and any future Storage access remain release follow-ups. No Storage rules are configured in this repository. [Firebase rules and Authentication](https://firebase.google.com/docs/rules/rules-and-auth)

## Repeatable source export

Public documentation was restored at [public commit `409fb85`](https://github.com/anandrajsharma21/NEXU/commit/409fb85477fa3d5efccc1070590d2e563be8f310). The reviewed Git tree changed seven Markdown files, preserved the released application and license texts, and passed the [hosted verification workflow](https://github.com/anandrajsharma21/NEXU/actions/runs/49273830150).

Record and verify the private source commit. Create a fresh staging candidate from a Git archive of reviewed application, platform, rules, backend and test paths. Apply and review the demo Firebase overlay and public documentation. Verify the candidate from its own directory, rescan the exact source tree, and confirm public repository identity and its current `main` before initializing or updating public Git. Keep source commit mappings and audit output in the private checkpoint.
