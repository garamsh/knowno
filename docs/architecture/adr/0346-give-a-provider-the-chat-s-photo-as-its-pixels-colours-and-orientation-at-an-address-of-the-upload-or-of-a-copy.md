# ADR 0346: Give a provider the chat's photo as its pixels, colours and orientation, at an address of the upload or of a copy

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- A picture leaves as its pixels, their colours and its orientation alone ([ADR 0298](0298-let-a-picture-leave-as-its-pixels-their-colours-and-its-orientation-alone.md)). The photo jobs give a provider the address of the file its owner uploaded ([ADR 0198](0198-read-the-chat-s-photos-in-a-background-job-on-supabase-queues-each-photo-a-step-of-the-assistant-s-model-charged-against-the-day-s-tokens.md)).
- An upload is its owner's file, which the server does not write.
- One worker of 512 MB serves every job and conversation that runs at once. Measured on 2026-12-27 in `public.ecr.aws/supabase/edge-runtime:v1.77.4` with that limit, photos made for it and a stand-in provider answering after 5 s, each photo's bytes in its request:
  - three photos of 6 MiB, one job's, took 123 MB; fifteen took 472 MB; with eighteen the runtime ended the worker.
- The same worker, a photo prepared at a time and given by address, took 74 MB for sixty photos of 6 MiB, each of them copied.
- A JPEG made as today's app makes it, and one encoded from a canvas, as the web makes it, by Playwright's Chromium build 1248 and by Firefox 162, come out of `pixelsOnly` byte for byte as they went in.

## Decision

- Before a photo's first call the worker reads the upload and takes its pixels, colours and orientation with `pixelsOnly`. An upload that comes out unchanged is given by its own address. Of any other, what came out is stored as a copy, and the provider is given the copy's address.
- A copy is stored in `assistant-photos` at `pixels/{user id}/{photo id}`, a folder no policy of the bucket opens to a user.
- A copy is deleted when its read ends, however it ends. One left is deleted with its job's photos, and by the daily sweep of uploads no job names once it is 24 hours old. Deleting an account deletes its copies.
- A file whose parts cannot be told apart is `unreadable`. Storage failing to give the upload or to keep the copy is `not_sent`, given back as a read not sent is. Neither makes a call.
- The worker prepares one photo at a time, across the jobs it runs.
- Storage has a time limit on every call of preparing a photo and of deleting its copy, so one user's photo holds up no other's for longer. Once prepared, a photo with less than half of its step's 60 s left is `not_sent` and no call is made: the photos before it took its time, and a call broken off is charged.
- A photo turned upright ([ADR 0303](0303-set-a-photo-that-lies-on-its-side-upright-by-the-reading-model-s-word-and-an-exif-tag.md)) is turned from what `pixelsOnly` gives of it, and still sent in the request.

## Consequences

- Every read fetches its photo from Storage once more than before, and one that is copied stores, signs and deletes an object more.
- No migration: the bucket, its policies and the sweep already hold what a copy needs.
- Photos turned upright at once still take the memory of their requests.

## Alternatives considered

- **The bytes in every request.** Several jobs of large photos at once end the worker, and with it the conversations it serves.
- **Writing over the upload.** It changes a file its owner stored.
- **A bucket of its own for the copies.** A migration, policies and a sweep for what a folder of this one has.

## Signs the decision was wrong

- Steps end as `time_limit` or `not_sent` more often than before.
- Objects under `pixels/` are found older than a day.
- Most uploads of current clients are copied.
