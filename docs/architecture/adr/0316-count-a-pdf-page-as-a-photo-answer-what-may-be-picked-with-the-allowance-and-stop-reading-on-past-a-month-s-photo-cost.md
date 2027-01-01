# ADR 0316: Count a PDF page as a photo, answer what may be picked with the allowance, and stop reading on past a month's photo cost

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- A user makes cards from several photos, and from a PDF. What reading costs grows with the pages, since most of it is the cards written.
- A plan limits the photos of a period, which `begin_extraction` counts under the user's lock.
- The clients cap what is picked at once by a number of their own, 50 photos.
- One photo is not one price. A page of many cards is read on, in the same request and from a cursor ([ADR 0138](0138-read-a-photo-to-the-end-of-its-page-by-reading-a-cut-reply-on-in-the-request-and-going-on-with-a-cursor-the-photo-counted-once.md)), and counts once.
- A photo is not in the month's cost that limits the chat and the refinements ([ADR 0314](0314-hold-each-plan-s-ai-to-a-month-s-cost-in-won-summed-in-one-function-at-the-stored-prices.md)).

## Decision

- **A PDF's page is a photo.** The device draws the pages the user picks as photos and sends each as one, which counts as one. The server receives no PDF and is not told that a photo was a page. A device that cannot draw a PDF says so.
- **`extraction_allowance` also answers what may be picked at once**: the photos, the pages of a PDF, a PDF's size and whether PDF is open. They are each plan's, in `private.photo_terms`, set by an admin. PDF starts closed. The client holds to them, and the server holds to the period's photos.
- **Past a month's won, a photo is read once and not on.** Each plan has a limit on what its user's photos cost in a month in Asia/Seoul, Free and Pro 1,000 won, Max and 스페셜 none. Past it a new photo's first read is still made, and no call reads on. An answer whose page is known to go on then says `stopped`, with no cursor.
- **The cost is the photos' own sum**, `private.photo_cost_month`, of the tokens each call record now holds, at the prices and settings ADR 0314 uses.

## Consequences

- A client shows each plan's numbers without a release when an admin changes them.
- An app that asks for no such numbers goes on picking up to 50 photos. It counts each as before.
- The tokens of a call that timed out are not known and add nothing to the sum.
- A dense page may give fewer cards late in a month to a user who read many such pages, and the client says so.

## Rejected alternatives

- **A PDF counted as one, its pages a batch the server opens.** The server cannot tell a page from a photo, so a count of files would be the client's word.
- **The PDF sent to the server.** It would keep a file to draw from, and learn no more than the pages do.
- **The number picked at once refused by the server.** Photos come one a request, and nothing in them says they were picked together.
- **The photos in the month's cost of ADR 0314.** A user who reads the photos the plan promises would have less left to refine them with.
- **A new photo refused past the won.** The plan promises a number of photos.

## Signs the decision was wrong

- `stopped` is answered to more than a few users a month, counted from `private.extraction_calls.stopped`.
- Users pick pages of a PDF one pick after another because a pick is too small.
