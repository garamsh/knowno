# ADR 0301: Set a photo that lies on its side upright by the reading model's word and an Exif tag

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- A learner photographs a page as it lies on the desk, and the clients send the photo as the camera kept it. The model that reads well upright lost up to two fifths of a dense page that lay on its side, and made up words for what it could not see.
- Edge Functions have no image library, and a Free plan's function has little time to decode and encode a photo ([ADR 0198](0198-read-the-chat-s-photos-in-a-background-job-on-supabase-queues-each-photo-a-step-of-the-assistant-s-model-charged-against-the-day-s-tokens.md)).

## Decision

- **The reading model is asked.** A photo's read begins with one line naming the edge of the photo the page's top points to, or `unsure`. `top` and `unsure` go on with the page, so an upright photo is read in the one call it always took; for the other three the model writes nothing more.
- **An Exif tag turns it.** The worker puts the Exif orientation tag for that edge in the JPEG, its pixels untouched and any Exif of its own replaced, and asks again with the photo in the request. The providers apply the tag as every image viewer does. The app's photos keep the camera's Exif less its orientation, which the app has applied; a photo that still names one is turned from there.
- **The answers add up.** A model takes left for right more often than it misses that a page is upside down. Each answer is added to the turn before, twice at most.
- **Only `top` is trusted.** A turned photo is read as the page only once the model calls it upright. Otherwise, and where the photo is no JPEG, is mirrored by its Exif, is over 3.75 MB or is not given by Storage, it is read as it was sent, without the question.
- The question is code-owned, as the reading's instructions are; no screen changes.

## What was checked

- On 2026-12-27, `anthropic/claude-haiku-5.5` through OpenRouter on Google Vertex, four pages (three printed, one handwritten), each in its four directions, twice: 28 of 32 read as upright in the end, all in the right direction; the handwritten page upside down was `unsure`, and lying left was never called upright, so both were read as sent. No upright page was turned.

## Consequences

- A page on its side takes two or three calls, the first ones of one line; all are charged to the day's tokens as one step, and the step's 60 s hold for all.
- A provider that ignores the tag shows the model the same photo, which then does not call it upright: the photo is read as sent, after two calls more.

## Alternatives considered

- **Decoding and turning the pixels**, in the function or with an image library. More code, memory and time for what a tag of 36 bytes does.
- **The clients turning the photo.** A client does not know which way a page lies either, and installed builds would go on sending them as they do.
- **A page-orientation model or OCR engine.** A second service to run and pay for, to answer what the reading model answers in one line.

## Signs the decision was wrong

- Readings of upright photos open with the question's line, or stop after it.
- Photo steps of three calls and more are common.
