# CI

Which checks run before a merge and which after it, how `main` moves, who answers for a failure, and what a release needs. What each `make` target does is the root `README.md`'s; the release's own steps are [`release.md`](release.md)'s and [`cluster-images.md`](cluster-images.md)'s.

## Current decisions

- `dev` is the default branch and every pull request's base. `main` holds only what is released, and moves to a commit of `dev` by fast-forward ([ADR 0338](adr/0338-develop-on-dev-fast-forward-main-to-a-passed-commit-and-run-the-whole-set-every-four-hours.md)).
- `.github/workflows/ci.yml` runs `make ci` as parallel jobs, one for each target ([ADR 0306](adr/0306-run-what-a-change-reaches-before-its-merge-the-whole-set-on-main-after-it-and-release-only-a-commit-it-passed-on.md)).

### What runs when

A draft pull request runs no check. Turning a pull request into a draft fails `ci (ubuntu)` and `ci (macos)` rather than skipping them, since GitHub counts a skipped check as passed. Every other event of a draft reports `ci (ubuntu, draft)` and `ci (macos, draft)`, which nothing requires, so the required checks have no result and a run cancelled by the draft's end leaves no failed one ([ADR 0347](adr/0347-report-a-draft-s-push-under-check-names-nothing-requires.md)). Marking it ready for review starts the run. `migration-preview` skips a draft the same way, and so do the release workflow's dry runs.

A pull request that is ready is one of three:

- **Whole**: it changes a sensitive path or a path no filter lists, or carries the label `full-ci`. Every target runs before the merge.
- **Part**: any other change to code. The targets that read a changed file run before the merge, except `build-apk`, `build-ios` and `test-web-e2e`.
- **Documents**: only `*.md` files. `make lint-repo` alone runs.

| Target | Before the merge, on a part | On a whole pull request | On `dev`, the whole set |
|---|---|---|---|
| `lint-repo` | always | yes | yes |
| `lint-code`, `format` | always | yes | yes |
| `test-app` | the app's Dart code, assets and packages, the bridge crate, the engine, the shared fixtures, the design images, the wasm-bindgen program | yes | yes |
| `test-web-unit` | the web's code, configuration and program, the engine, the shared fixtures | yes | yes |
| `build-engine-web` | the web's code, configuration and program, the engine, the app's fonts | yes | yes |
| `test-db` | the Edge Functions, the database's migrations, tests and fixtures, the eval, the font tool, `scripts/` | yes | yes |
| `test-sync` | the app's sync, sharing and account tests, the stack's and the sync test's programs | yes | yes |
| `test-web-e2e-changed` | the changed specs, and those importing a changed file | no, `test-web-e2e` runs them | no, likewise |
| `test-web-e2e` | never | yes | yes |
| `build-apk` | never | yes | yes |
| `build-ios` | never | yes | yes |

- **The exact paths** are the filters of the job `changes`: `targets` for each target, `sensitive` and `unlisted` for the whole set. A new folder is unlisted until it is added to both `targets` and `unlisted`.
- **Sensitive** are sign-in, permissions, secrets, what deletes, moves or publishes data, the app's stored data and sync, migrations, signing, deployment and the web image, and CI with the programs a release or a deploy runs.
- **The label `full-ci`** is for a change of that kind its paths do not show. Adding it starts a new run.
- **The required checks on `dev`**, `ci (ubuntu)` and `ci (macos)`, pass where every selected target passed or none was selected, and their summary lists the targets left to the whole set.

### Runner lanes

The long jobs of the checks use at most 12 runners at once, and the short ones are apart. Each test and build is in one of 12 job-level concurrency groups, the lanes, with `queue: max`: a lane runs one job at a time across every run, and holds up to 100 waiting, past which GitHub cancels the newly queued. A long job added to the checks takes one of these lanes. The whole set on `dev` waits in the same ones. `changes`, `moved`, `lint-repo` and the verdicts (`ci (ubuntu)`, `ci (macos)`, `ci (full)`) are in none, so that one of them waiting for a runner holds no other run; neither are the jobs that deploy or release.

| Lane | Jobs |
|---|---|
| `lane-lint-even`, `lane-lint-odd` | `lint-code` |
| `lane-app-even`, `lane-app-odd` | `test-app` |
| `lane-db-even`, `lane-db-odd` | `test-db` |
| `lane-sync` | `test-sync` |
| `lane-web-unit` | `test-web-unit`, `test-web-e2e-changed` |
| `lane-web-e2e` | `test-web-e2e`, `migration-preview` |
| `lane-engine-web` | `build-engine-web` |
| `lane-android` | `build-apk`, the release dry run for Android |
| `lane-ios` | `build-ios`, the release dry run for iOS |

A pull request whose number is even takes the `-even` lane, any other the `-odd` one, as does a run of the whole set.

### The whole set, on `dev`

- `.github/workflows/ci-full.yml` calls `ci.yml` to run every target, and `ci (full)` reports the run; where the set passed, that job also writes a commit status of the same name on the commit. It runs every four hours on `dev`, and only where `dev` has moved past the last commit the set passed on. One scheduled run goes at a time and is never cancelled. A push to `dev` or to `main` starts none.
- `ci (full)` is a job of `ci-full.yml` alone: a job of that name skipped on a pull request would report it as passed on the pull request's head, which is what `main`'s protection asks for.
- A run of the whole set on `dev` saves the caches every pull request restores.
- GitHub runs a schedule from the default branch alone, and disables it in a public repository after 60 days without activity.
- **The Knowno Lead (Kai) watches these runs and repairs a failure**: it is fixed, or what caused it reverted, before new work on the part it broke.
- No pull request waits for `ci (full)`.
- `scripts/check-migration-order.ts` finds nothing new on `dev`, so two pull requests whose migrations are out of order are caught only where the second is brought up to date with `dev` before it merges ([`server.md`](server.md) §Location and migrations).

### Moving `main`

- `make promote-main COMMIT=<commit>` (`scripts/promote-main.ts`) moves `main` to a commit that is on `dev`, is ahead of `main` and has a passed `ci (full)`, check and commit status both. It runs on the `gh` of the person running it: a push by a workflow's `GITHUB_TOKEN` starts no workflow, so `cluster-images` would not run.
- `main`'s protection asks for `ci (full)` alone and no pull request, and refuses a force push. It reads the commit status: GitHub does not count the check of a job in a run that `schedule` or `workflow_dispatch` started toward a required status check ([ADR 0338's errata](adr/0338-develop-on-dev-fast-forward-main-to-a-passed-commit-and-run-the-whole-set-every-four-hours.md#errata)). The commit that passed is the one that lands, so nothing runs on `main` again.

### What a release needs

- `make release-check` refuses a release tag, and `promote-cluster-images.yml` a final number, where the latest `ci (full)` on the commit did not succeed (`scripts/full-run.ts`).
- A commit no run reached has none, since one run covers every merge since the last. Run the whole set on it from a branch at that commit, then delete the branch; a tag already on the commit serves as well:
  - `git push origin <commit>:refs/heads/full-run`
  - `gh workflow run ci-full.yml --ref full-run`
- A commit from before ADR 0338 has no `ci-full.yml`, so it cannot be given a `ci (full)` this way. A commit whose `ci-full.yml` writes no commit status cannot be given the status, so `main` cannot move to it.

## Rationale

[ADR 0306](adr/0306-run-what-a-change-reaches-before-its-merge-the-whole-set-on-main-after-it-and-release-only-a-commit-it-passed-on.md) records why there are three kinds of pull request and not two, why Vitest runs whole, why there is no merge queue, and why a release reads the run on its own commit. [ADR 0338](adr/0338-develop-on-dev-fast-forward-main-to-a-passed-commit-and-run-the-whole-set-every-four-hours.md) records why `main` holds only releases, why the slow targets left the pull request and why the whole set runs on a schedule.

## Open questions

None.
