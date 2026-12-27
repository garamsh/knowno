# CI

Which checks run before a merge and which after it, who answers for a failure on `main`, and what a release needs from them. What each `make` target does is the root `README.md`'s; the release's own steps are [`release.md`](release.md)'s and [`cluster-images.md`](cluster-images.md)'s.

## Current decisions

- `.github/workflows/ci.yml` runs `make ci` as parallel jobs, one for each target ([ADR 0306](adr/0306-run-what-a-change-reaches-before-its-merge-the-whole-set-on-main-after-it-and-release-only-a-commit-it-passed-on.md)).

### What runs when

A pull request is one of three:

- **Whole**: it changes a sensitive path or a path no filter lists, or carries the label `full-ci`. Every target runs before the merge.
- **Part**: any other change to code. The targets that read a changed file run before the merge.
- **Documents**: only `*.md` files. `make lint-repo` alone runs.

| Target | Before the merge, on a part | On a whole pull request | On `main` after merges |
|---|---|---|---|
| `lint-repo` | always | yes | yes |
| `lint-code`, `format` | always | yes | yes |
| `test-app` | the app's Dart code, assets and packages, the bridge crate, the engine, the shared fixtures, the design images | yes | yes |
| `test-web-unit` | the web's code and configuration, the engine, the shared fixtures | yes | yes |
| `build-engine-web` | the web's code and configuration, the engine, the app's fonts | yes | yes |
| `test-db` | the assistant and extraction functions, the database's tests and fixtures, the eval, the font tool | yes | yes |
| `test-sync` | the app's sync, sharing and account tests | yes | yes |
| `test-web-e2e` | the web's packages and configuration, the specs' fixtures | yes | yes |
| `test-web-e2e-changed` | the changed specs, and those importing a changed file | no, `test-web-e2e` runs them | no, likewise |
| `build-apk` | `app/android/`, the app's packages, the bridge crate's manifests | yes | yes |
| `build-ios` | `app/ios/`, the app's packages, the bridge crate's manifests | yes | yes |

- **The slow checks**, which a part leaves to `main` unless it changes what they are about, are `build-ios`, `build-apk`, `test-web-e2e`, `test-db` and `test-sync`.
- **The exact paths** are the filters of the job `changes`: `targets` for each target, `sensitive` and `unlisted` for the whole set. A new folder is unlisted until it is added to both `targets` and `unlisted`.
- **Sensitive** are sign-in, permissions, the admin area, secrets, payment, what is public, the app's stored data and sync, migrations, deployment and signing, and CI with the programs it runs.
- **The label `full-ci`** is for a change of that kind its paths do not show. Adding it starts a new run.
- **The required checks** `ci (ubuntu)` and `ci (macos)` pass where every selected target passed, and their summary lists the targets left to `main`.

### On main

- A push to `main` runs every target, and `ci (full)` reports the run. One run goes at a time and is never cancelled; of the commits waiting, GitHub keeps the newest, so one run covers every merge since the last.
- **The Knowno Lead (Kai) watches these runs and repairs a failure**: it is fixed, or what caused it reverted, before new work on the part it broke.
- `ci (full)` is not a required check, and no pull request waits for it.
- `scripts/check-migration-order.ts` finds nothing new on `main`, so two pull requests whose migrations are out of order are caught only where the second is brought up to date with `main` before it merges ([`server.md`](server.md) §Location and migrations).

### What a release needs

- `make release-check` refuses a release tag, and `promote-cluster-images.yml` a final number, where the latest `ci (full)` on the commit did not succeed (`scripts/full-run.ts`).
- A commit whose run a newer one replaced has none. Run the whole set on it from a branch at that commit, then delete the branch; a tag already on the commit serves as well:
  - `git push origin <commit>:refs/heads/full-run`
  - `gh workflow run ci.yml --ref full-run`
- A commit from before ADR 0306 has no `ci (full)`, and its `ci.yml` cannot be run by hand.

## Rationale

[ADR 0306](adr/0306-run-what-a-change-reaches-before-its-merge-the-whole-set-on-main-after-it-and-release-only-a-commit-it-passed-on.md) records how long the checks took, why there are three kinds of pull request and not two, why Vitest runs whole, why there is no merge queue, and why a release reads the run on its own commit.

## Open questions

None.
