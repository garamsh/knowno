# ADR 0267: Push the cluster's three images to ECR from main, each built when its inputs differ from the last successful run

> Status: accepted
> Date: 2026-12-05

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- Issue #1039 moves knowno from Supabase and Vercel to the aurora cluster. Its plan's §4, option B, has CI build images that the cluster deploys by digest, so the database is not exposed to CI.
- The ECR repositories `knowno/web`, `knowno/functions` and `knowno/migrate` in `486152169996`, `ap-northeast-2`, refuse a tag pushed twice. Version tags never expire there and other tags expire after 90 days. The push role `github-actions-knowno` trusts only a push to `main` from a job with no environment.
- Building only what changed, compared with the previous push, loses changes: a failed run, or a waiting run that GitHub's concurrency cancels, leaves them in no later diff.
- Alternatives considered:
  - Build all three on every push. Every commit would have every image, at the cost of building and storing unchanged ones, and each rebuild offers the cluster a new digest for the same inputs.
  - Compare with the previous push (`dorny/paths-filter` alone). Rejected for the loss above.
  - A `paths:` filter on the trigger. One filter cannot choose among three images.
  - A mutable tag such as `latest`. The repositories refuse it, and the cluster pins by digest.

## Decision

A push to `main` builds and pushes, tagged with the commit's SHA, each image whose inputs differ between that commit and the commit of the workflow's last successful push run, found by `nrwl/nx-set-shas` and compared by `dorny/paths-filter`. Runs are serialised and none in progress is cancelled.

## Consequences

- A failed or cancelled run's changes are built by the next run.
- A commit need not have an image: the current image of a repository is the one its latest successful build pushed, named by digest in that run's summary.
- After a run in which one image failed, the next push rebuilds the others it had pushed, under the new SHA.
- Re-running a job that already pushed fails on the immutable tag, so only failed jobs are re-run.
- A change to the repository variable `KNOWNO_SUPABASE_ANON_KEY` changes no file, so the web image takes it with the next commit that changes an input.
- An unchanged image's digest can pass 90 days and be expired by the repository's rule while the cluster still runs it, unless the cluster's digests carry a version tag.

## Signs the decision was wrong

- The cluster runs an image older than the inputs on `main` after a run succeeded.
- The cluster cannot pull a running digest because it expired.
- Someone needs the images of a particular commit and several are missing.
