# ADR 0347: Report a draft's push under check names nothing requires

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- Under ADR 0338 every run of a draft fails `ci (ubuntu)` and `ci (macos)`.
- A push to a draft marked ready for review at once starts two runs, and the second cancels the first. The verdict jobs run even when cancelled, so the first left the two required checks failed on the head until the second's verdicts existed, which waits for every job of that run.
- A required check with no result on a head blocks its merge, as a failed one does.
- `changes`, `moved`, `lint-repo` and the verdicts shared two concurrency groups across every run, so one of them that got no runner held every pull request behind it.
- Rejected:
  - Skipping the verdicts of a cancelled run. A skipped check counts as passed until the next run reports.
  - Reporting every draft run under other names. A head that had passed would keep that pass through a turn to draft and back, and could merge before the run after it reports.

## Decision

- A run of a draft reports `ci (ubuntu, draft)` and `ci (macos, draft)`, which pass and which no protection asks for.
- The run of `converted_to_draft` alone reports `ci (ubuntu)` and `ci (macos)`, failed.
- Those short jobs are in no concurrency group. The tests and builds keep theirs, at most 12 at once.

This supersedes ADR 0338's failing of the required checks on every draft.

## Consequences

- A draft that was pushed to shows its required checks as waiting, not failed.
- A run of a ready pull request cancelled by a newer one still fails its required checks until the newer one reports.
- The checks can use more than 12 runners at once, by the short jobs.

## Signs the decision was wrong

- A pull request merges with no run of its checks on its head.
