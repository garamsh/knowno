# ADR 0338: Develop on dev, fast-forward main to a passed commit, and run the whole set every four hours

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- The owner decided on 2026-12-27 to keep on `main` only what is released, and to spare the places checks run in. `dev` is the default branch and every pull request's base.
- Under ADR 0306 every push to the default branch ran the whole set, and a pull request whose change touched the app or the web ran the Android build, the iOS build or the browser tests.
- A push by a workflow's `GITHUB_TOKEN` starts no workflow, so `cluster-images` would not run on a move of `main` made by one.
- A job skipped on a pull request reports a passed check of its name on the pull request's head, and `main`'s protection lets through a push of a commit whose required checks passed.
- Rejected:
  - Running the whole set again on `main`. The commit that moves there is the one it passed on.
  - A pull request into `main` for each promotion, merged by fast-forward. GitHub's merge methods each write a commit or rewrite one.
  - A workflow that moves `main`, for the token above.
  - The whole set on every push to `dev`. A run holds several runners, a macOS one among them, and merges come faster than it ends.
  - Skipping the required checks on a draft. The skipped check counts as passed until the run after the draft's end reports.

## Decision

- `main` moves only by fast-forward to a commit of `dev` on which `ci (full)` passed, by `make promote-main`, run on a person's `gh`. Its protection asks for `ci (full)` alone, no pull request, and refuses a force push.
- `ci-full.yml` runs every target every four hours on `dev`, where `dev` moved past the last commit it passed on, and by hand. No push runs it. `ci (full)` is a job of that workflow alone.
- A pull request leaves `build-apk`, `build-ios` and `test-web-e2e` to that run. A sensitive or unlisted path, or `full-ci`, still runs every target; sensitive is what signs in, permits, holds a secret, deletes, moves or publishes data, or is hard to take back.
- A draft pull request runs no check, and its required checks fail.
- A `-dev.N` tag is taken from a commit of `dev`, checked, and uploaded to no store. An `-rc.N` or final tag and the production images come from `main` alone.

This supersedes ADR 0306's run of the whole set on the default branch after each push and the slow checks a part ran, ADR 0276's upload of a `-dev.N` tag to TestFlight, and ADR 0048's `main` as what a new migration is named after, which is now `dev`.

## Consequences

- A part that only the slow targets check can break on `dev` without a pull request showing it, and shows within about four hours.
- Several merges can lie between two whole runs, so a failure may have more than one suspect.
- A release waits for a scheduled or manual run on the commit, then for a move of `main`.
- A change of several pull requests is tried on a device with a `-dev.N` tag no longer; TestFlight starts at `-rc.N`.
- GitHub disables a public repository's schedule after 60 days without activity.

## Signs the decision was wrong

- `dev` is red for longer than it is green.
- A failure of a target left out of pull requests keeps reaching `dev`.
- Releases wait for runs by hand.
- `main` is moved by hand, around `make promote-main`.

## Errata

- 2026-12-27: the decision assumed that the passed check `ci (full)` of a run started by `schedule` or `workflow_dispatch` satisfies `main`'s protection. It does not: GitHub counts a job's check toward a required status check only where `push`, `pull_request`, `pull_request_review`, `pull_request_target`, `deployment` or `deployment_status` started the run ([Troubleshooting required status checks](https://docs.github.com/en/pull-requests/collaborating-with-pull-requests/collaborating-on-repositories-with-code-quality-features/troubleshooting-required-status-checks)), and a fast-forward of a protected branch to such a commit was refused with `Required status check "ci (full)" is expected`. The decision stands: the job now also writes a commit status of the same name, which protection counts.
