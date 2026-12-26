# ADR 0267: Push the cluster's three images to ECR from main, each built when its inputs differ from the last successful run

> Status: accepted; its push to ECR, the role it pushes with and its handling of a re-run superseded by ADR-0270; its version tag superseded by ADR-0275
> Date: 2026-12-05

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- Issue #1039 moves knowno from Supabase and Vercel to the aurora cluster. Its plan's §4, option B, has CI build images that the cluster deploys by digest, so the database is not exposed to CI.
- The ECR repositories `knowno/web`, `knowno/functions` and `knowno/migrate` in `486152169996`, `ap-northeast-2`, refuse a tag pushed twice. By garamsh/aurora ADR 0034, a `*.*.*` tag never expires there and other tags expire 90 days after push, so an image tagged only with a SHA would expire even while the cluster ran it. The push role `github-actions-knowno` trusts only a push to `main` from a job with no environment.
- Building only what changed, compared with the previous push, loses changes: a failed run, or a waiting run that GitHub's concurrency cancels, leaves them in no later diff.
- Alternatives considered:
  - Build all three on every push. Every commit would have every image, at the cost of building and storing unchanged ones, and each rebuild offers the cluster a new digest for the same inputs.
  - Compare with the previous push (`dorny/paths-filter` alone). Rejected for the loss above.
  - A `paths:` filter on the trigger. One filter cannot choose among three images.
  - A lifecycle rule keeping the latest N images. It could still drop a digest the cluster pins, once N newer images were pushed.
  - The SHA tag alone. The running image would expire after 90 days unchanged.
  - A mutable tag such as `latest`. The repositories refuse it, and the cluster pins by digest.

## Decision

A push to `main` builds and pushes, tagged `0.1.<run number>` and with the commit's SHA, each image whose inputs differ between that commit and the commit of the workflow's last successful push run, found by `nrwl/nx-set-shas` and compared by `dorny/paths-filter`. Runs are serialised and none in progress is cancelled. The version form follows garamsh/aurora ADR 0034 and garamsh/garam-landing's publishing. A job whose two tags already name one digest builds nothing.

## Consequences

- A failed or cancelled run's changes are built by the next run.
- A commit need not have an image: the current image of a repository is the one its latest successful build pushed, named by digest in that run's summary.
- After a run in which one image failed, the next push rebuilds the others it had pushed, under the new SHA.
- The version tag keeps every pushed image for good, and the SHA tag expires without harm to it.
- A re-run passes over an image it pushed. A job that pushed one tag only fails when re-run, and a new commit replaces it.
- Renaming the workflow file restarts the run number, so the version prefix changes with it.
- A change to the repository variable `KNOWNO_SUPABASE_ANON_KEY` changes no file, so the web image takes it with the next commit that changes an input.

## Signs the decision was wrong

- The cluster runs an image older than the inputs on `main` after a run succeeded.
- The cluster cannot pull a running digest because it expired.
- Someone needs the images of a particular commit and several are missing.
