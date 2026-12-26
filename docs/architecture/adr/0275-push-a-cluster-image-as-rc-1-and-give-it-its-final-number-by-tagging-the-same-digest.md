# ADR 0275: Push a cluster image as -rc.1 and give it its final number by tagging the same digest

> Status: accepted
> Date: 2026-12-26

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- A version passes `-rc.N` before its final number ([ADR 0272](0272-number-a-version-high-mid-low-raising-low-unless-the-product-s-direction-or-structure-changes.md)), and `cluster-images.yml` gave each image its final number as it pushed it ([ADR 0270](0270-push-the-cluster-s-three-images-to-registry-garam-sh-from-a-stage-on-the-runner.md)).
- The registry's account can put a new tag on a digest it holds. It refuses another image under a tag it holds (403), and accepts the same digest again.
- A deployment takes only the tag and digest a pull request writes; nothing picks a tag by its form.
- Alternatives considered:
  - Building again for the final number. The bytes checked and the bytes deployed could differ.
  - Naming the images or digests as inputs of the promotion. One command would no longer be enough, and a mistyped or missing one would go unnoticed.
  - Reading which images to promote from the registry's candidate tags. An image whose push failed could not be told from one the run did not build, and the rest would be promoted.
  - A manual run of `cluster-images.yml` itself. Each would take a run number, which is the version's LOW.

## Decision

A push to `main` tags each image `0.1.<run number>-rc.1` and with the commit's SHA. `promote-cluster-images.yml`, run by hand on `main` with `version`, reads from that `cluster-images` run's jobs which images it pushed, and tags the digest each candidate names with the final number, building nothing. It looks every image up before tagging any, and fails where a push did not succeed, a candidate is missing, the final number names another image, or a lookup is answered with anything but the image or a 404.

This supersedes the version tag of ADR 0267, which ADR 0270 kept.

## Consequences

- No image has a final number until someone promotes it.
- A run whose pushes did not all succeed cannot be promoted; a later run rebuilds what changed since the last successful one.
- A run's promotion covers that run's images alone, so an image an earlier run changed needs that run's number promoted.
- The number of a candidate is always 1: a fix is a new commit, a new run and a new LOW.
- Once the registry deletes candidate tags after 90 days, an older run can no longer be promoted.
- The promotion depends on the push jobs' names, `push knowno/<image>`, and on the workflow's file name.

## Signs the decision was wrong

- A deployment pins a candidate tag because the promotion was forgotten.
- A candidate needs `-rc.2`.
- An image is left unpromoted because a later run did not push it.
