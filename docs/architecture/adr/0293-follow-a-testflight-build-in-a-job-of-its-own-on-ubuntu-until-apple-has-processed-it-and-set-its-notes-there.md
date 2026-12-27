# ADR 0293: Follow a TestFlight build in a job of its own on Ubuntu until Apple has processed it, and set its notes there

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- The release ended when App Store Connect took the upload. Apple processes a build after that, and may still refuse it, which showed only in Apple's email.
- [ADR 0288](0288-take-a-release-s-notes-from-its-tag-s-message-for-both-stores-and-name-the-play-release-by-its-tag.md) gives TestFlight the tag's notes, which can be set only once App Store Connect lists the build.
- Few macOS runners run at once across the organization, and waiting needs none.
- Codemagic CLI tools 0.70.2, by its source, reads a build's `processingState` (`PROCESSING`, `VALID`, `INVALID`, `FAILED`) with `builds list` and sets its notes with `builds add-beta-test-info`, through the App Store Connect API alone. Both commands start on Linux.
- Rejected:
  - `app-store-connect publish --whats-new`, which sets the notes in the upload's job. It waits up to 10 minutes on macOS for the build to be listed, and where the notes fail the job cannot be rerun: App Store Connect refuses the same build number twice.
  - `app-store-connect publish --max-build-processing-wait` in the upload's job. It waits on macOS, and cannot be rerun alone.
  - Passing where the wait runs out. A run would read as a build that testers have.
  - Setting the notes after processing. Internal testers can get the build the moment it is processed, and would get it without them.

## Decision

- The job `testflight` runs on Ubuntu after the job `release`, in the same environment and with the same App Store Connect key. It looks once a minute, for 40 minutes, for the build of the tag's version and the run's number.
- It sets the tag's notes as soon as the build is listed.
- It passes on `VALID` with the notes set. It fails, under a title of its own for each, on `INVALID` or `FAILED`, on a build not processed in time, and on notes that were not set.
- It uploads nothing, so it is rerun alone.

## Consequences

- A green iOS release means that Apple accepted the build and that its notes are set.
- The macOS runner is freed once the upload ends.
- A slow day at Apple turns the run red though nothing is wrong. The title says so, and a rerun of the job settles it.
- A second job reads the App Store Connect key.

## Signs the decision was wrong

- The wait runs out often enough that its failure is ignored.
- The key can upload a build but not read one or set its notes.
