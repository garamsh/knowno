# ADR 0272: Number a version HIGH.MID.LOW, raising LOW unless the product's direction or structure changes

> Status: accepted
> Date: 2026-12-26

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- A version tag had a required form, `v<major>.<minor>.<patch>` ([ADR 0192](0192-build-and-upload-the-ios-app-to-testflight-from-a-version-tag-signed-through-codemagic-cli-tools.md)), and no document said which of the three numbers a release raises. The cluster images are tagged `0.1.<run number>` by their workflow.
- The owner set the rule, to hold from the next version on.
- Rejected: raising MID for a new feature, or for a change one part's users must adapt to. MID would then rise with ordinary work and no longer mark a change of direction.

## Decision

A version of the app or of a cluster image is `vHIGH.MID.LOW`: LOW rises unless the change is a decisive, broad change to the product's direction or structure (MID) or replaces everything that exists (HIGH), and a version passes `-dev.N`, then `-rc.N`, before its final number. Tags already pushed stay as they are.

## Consequences

- The images' run number serves as LOW with no change to their workflow.
- A version number does not tell whether users or a connected system must adapt; a change that needs it says so where it is described.
- `-dev.N` and `-rc.N` cannot be used until the release check, the release workflow's tag filter, the access condition in Google Cloud and the image workflow admit them.

## Signs the decision was wrong

- Someone updating across LOW versions is broken by a change the number gave no warning of, and nothing else warned them.
- MID stays unraised through changes of direction, or is argued over release by release.
