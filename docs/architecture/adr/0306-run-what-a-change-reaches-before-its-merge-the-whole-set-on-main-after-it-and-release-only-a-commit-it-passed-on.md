# ADR 0306: Run what a change reaches before its merge, the whole set on main after it, and release only a commit it passed on

> Status: accepted; its run of the whole set on the default branch after each push, and the build and browser tests a part ran, superseded by ADR-0338
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- The owner decided on 2026-12-27 that a change is merged once the checks of what it changed pass, that the whole set runs on the default branch after merges, and that only a commit it passed on is deployed or tagged (garamsh/discussions#10, section 5).
- Every pull request that changed code ran the whole set. Over the last 24 of them merged, #1084 to #1115, the first attempt of the final run took 16.0 minutes at the median and 42.4 at most, the iOS build ending last in 13.
- A release tag was accepted on its pull request's checks, which holds only while the pull request's head and the commit on `main` hold the same tree, so only while branches must be up to date before a merge.
- Rejected:
  - Two levels, the whole set or a short one. By the paths first drawn, 20 of the last 25 merged pull requests took the whole set.
  - Vitest's `--changed`. It follows imports, and tests such as `web/src/__tests__/structure.test.ts` and `cluster-images.test.ts` read files by path, so it leaves them out.
  - GitHub's merge queue. It runs the checks once more for each merge, which the run on `main` does for several at once.
  - Taking `ci (ubuntu)` and `ci (macos)` as the record of a release. On a pull request they pass with targets left out.
  - Running the whole set on a commit given as an input. GitHub records a run on the commit of the branch it was started from, not on the input.

## Decision

- A pull request runs the make targets that read a file it changed. It runs all of them where it changes a file in a listed sensitive path or a path no filter lists, or carries the label `full-ci`.
- A push to `main` runs every target, one run at a time, the newest waiting commit replacing the older ones. A run by hand does the same on the commit of a branch or tag.
- `ci (full)` reports those two alone. A release tag and a cluster image's final number are refused where it did not pass on their commit.

This supersedes ADR 0192's check of the pull request that landed the tag's commit.

## Consequences

- A change can break a part its pull request did not run, which shows on `main` after the merge.
- Between two whole runs several merges can land, so a failure may have more than one suspect.
- A commit whose run was replaced is released only after a run by hand on it.
- A commit from before this decision has no `ci (full)`, so its image can no longer be given a final number.
- The filters name what each target reads, and a target that starts reading another folder needs its filter changed.

## Signs the decision was wrong

- `main` is red for longer than it is green.
- The same kind of failure keeps reaching `main` from pull requests that left its target out.
- Most pull requests still take the whole set.
- Releases wait for runs by hand.
