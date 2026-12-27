# ADR 0278: Refold a card's state with its review, move a rebuild's cursor last, and wait out Retry-After

> Status: accepted; its comparison of card states and its one refold of an account superseded by ADR-0285
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- A pull stores each page with its cursor, so a run cut short goes on where it stopped. Two things a run did after its pages had no such record, and a run cut short lost them:
  - the cards whose reviews had changed were kept in memory and refolded once the card states were pulled. Cut short before that, the next run did not see those reviews again, so the state stayed without them, and an unsynced one was pushed over the server's;
  - a rebuild ([ADR 0034](0034-key-synced-rows-by-client-made-uuids-purge-tombstones-past-a-revision-horizon-and-index-each-query.md) §3) stored the cursor of each page. Cut short past the horizon, the next run found the cursor above it, did not rebuild, and kept the rows purged elsewhere.
- A failed run was retried after 5 seconds, doubling, at the same moment on every device that failed at the same moment. A server that answered 429 or 503 with `Retry-After` was asked again before it.

## Decision

- **The state of a card is refolded in the transaction that stores its review and moves the cursor.** The states are pulled after it, and an unsynced state equal to the server's becomes synced, so a state another device already pushed is not pushed again.
- **Two states whose stability and difficulty differ by a billionth or less are the same state.** The server answers with 15 digits of a number, and the engine's powers and exponentials come from each platform's library and may differ in their last digits, so devices would otherwise push the same state over each other's.
- **Each account's states are refolded once on each device,** for those an earlier build left without a review. The account is recorded in the app's preferences once every card was looked at.
  - It runs at the end of a run, when no review of the device waits to be pushed, and pulls the reviews again first: a review reaches the server before the state it leads to, so the device then holds every review the states it pulled were computed from.
  - It writes the state alone, where it differs. It leaves a card without a review, a deleted card, a state later than its card's last review, and a card with a review not yet pushed; the last is looked at again by a later run.
  - Each card is a transaction of its own, so the app reads and writes between them, and a refold cut short is done over.
- **A review history the engine refuses leaves the state as it is.** The refusal would come back on every run and hold the pull at that page.
- **A rebuild stores its cursor only after it has deleted what the pull did not return.** Cut short, it starts over.
- **A retry waits half to one and a half times the backoff,** drawn at random. The backoff stays 5 seconds doubling to 5 minutes.
- **Nothing the app starts by itself is sent before `Retry-After`:** a retry, a sign-in, a resume, an edit, a media transfer. The retry waits its backoff after that time, not at it, so devices given the same time return apart.
- **An edit waits too.** A study session makes one every few seconds, so a run 3 seconds after each would ask a server that has said when it will answer, again and again, for changes that are safe on the device. Without `Retry-After` an edit still starts a run after 3 seconds, as before: most failures are a lost connection, and an edit is as good a moment as any to find it back.
- **What the user asks for is sent:** the retry button, opening a note the assistant made, and sign-out, which deletes what was not pushed. A run stops at the first request refused.
- **A wait is at most 15 minutes,** three times the longest backoff. A longer one is cut to it; a value that is neither seconds nor a date, or a time already past, is no wait.
- **The wait is read by the HTTP client,** since the exceptions of the Supabase client carry no header, from the answers of the tables and the files alone. An answer below 400 to a later request ends it.
- **Sync's reads turn off the Supabase client's own retry,** which asks again 1, 2 and 4 seconds after a 503, whatever `Retry-After` says. Other screens keep it.

## Consequences

- The device's schema and the server are unchanged.
- A card whose reviews span pages is folded once per page. A first sync of 5000 cards and 10000 reviews took 3.4 seconds against 3.5 before, on a desktop's debug build with an in-memory server.
- A pull cut short leaves refolded states unsynced until the next run compares them with the server's, so signing out in between may ask about unsynced changes that are only those.
- A rebuild cut short pulls its table from the start again.
- A read that loses its connection ends the run, where the client asked again within seconds; the run's first request, a function call, was never asked again.
- The first run after the update folds every reviewed card and sends one request more. A device where a refused review waits never does it: a card of its own then stays wrong until a review of it is pulled.
- A study session open during that refold keeps the state it opened a card with, so an answer it gives to such a card builds on the old one.
- Rows purged on the server and left on a device by a rebuild an earlier build cut short are not looked for. The first purge comes 90 days after its first mark, and the job was added on 2026-10-18, so none has happened when this is decided.

## Alternatives rejected

- **A table of the cards still to refold, or a flag for a rebuild under way.** Both survive a cut, and both need a schema step for what the order of the writes already gives.
- **Holding the reviews' cursor back until the states are pulled.** A long first pull cut short would start over each time.
- **Pulling the states before the reviews.** A state pushed between the two would be missed, and each page's partial fold would be pushed over the states just pulled.
- **Pulling everything again once,** through a schema step that sets the cursors back. It finds the same states for dozens of requests a device.
- **Refolding everything on each run.** It costs seconds for a large account at every open.
- **A wait as long as the server says.** One wrong header would hold a device's changes for days.

## Signs the decision was wrong

- A card's state differs from the fold of its reviews on a device that has only run builds with this decision.
- Many devices still arrive together after a refusal.
- Users report changes that wait although the service answers.
