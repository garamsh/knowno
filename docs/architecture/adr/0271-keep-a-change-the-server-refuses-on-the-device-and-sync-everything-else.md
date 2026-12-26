# ADR 0271: Keep a change the server refuses on the device and sync everything else

> Status: accepted
> Date: 2026-12-26

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- Issue #1077: a push the server refused, but for a missing parent, ended the run. The same request was sent again on every retry, and every row, setting and file behind it waited for good. A batch too large for the gateway (413), a broken constraint, a refused policy and a gateway's own 400 or 403 all did this.
- Issue #1078: a file the server refused left the status at "동기화됨", since only the rows decided it, and was sent again every 5 seconds to 5 minutes.
- A push refused for a missing parent deletes the row from the device, since a delete made elsewhere wins ([ADR 0034](0034-key-synced-rows-by-client-made-uuids-purge-tombstones-past-a-revision-horizon-and-index-each-query.md) §3). Once a refused deck no longer ends the run, its cards meet the same refusal, and that rule would delete them.
- A retry is right for a failure of the connection, the session or the server, and useless for a refusal of what a request holds.

## Decision

- **Two kinds of failure.** A refusal of what a request holds is `SyncRefused`, or `MediaRefused` for a file. Every other failure, a lost connection, a 5xx, a 429 and a 401 among them, ends the run and retries whole with the backoff, as before.
- **A refused request is split** in halves, down to the rows it is refused for. The rest of the table, the tables after it and the media go on.
- **A refused row stays unsynced on the device.** It is sent again once edited, 6 hours after the first refusal, on the retry button, at the next sign-in, and at the next start of the app, since what was refused is kept in memory. No other run sends it.
- **A row whose parent waits on the device waits with it**, unsent, and goes once the parent has. Only a row whose parent is synced here and missing there is deleted.
- **Splitting stops after 20 rows refused** for a reason other than size while the server has taken nothing in that push: it then refuses the account or the table, such as a suspended user's, not a row. Parts refused after that are left whole, and split once the server takes one.
- **The status says so.** A run that leaves a refused row or file is `SyncIncomplete`, shown as "일부 변경을 동기화하지 못했어요" with "다시 시도". A file waiting for any other reason shows as offline, and never as "동기화됨".
- **The `media` row still goes before its file.** Storage's insert policy takes a file only at the path of a row its owner holds, so the file cannot go first. No client reads the row to find a file, so a row without one shows nothing on another device that the card's own block does not.

## Consequences

- A device stuck before this change drains its queue on the first run of a build that holds it, with no migration: every row was still marked unsynced.
- One refused row in a batch of 500 costs about 18 requests, once per start of the app and then every 6 hours.
- Where the first 20 rows sent and one in every later part are refused, the rows beside them wait for the next run, which sends the untried ones first.
- A refused row can wait for good, until the user edits it or the server takes it. The sign-out warning counts it, and the device's tombstones are not stripped while it waits.
- The rest of a card's study history waits with a card the server never took.

## Alternatives rejected

- **A column marking a refused row.** It needs a schema step, and outlives the refusal: a server that takes the row after a fix would be asked only once the mark is cleared.
- **Smaller batches alone.** A batch bounded in bytes still holds a row over the bound, and says nothing of a refused constraint.
- **Deleting the media row of a refused file.** The next try would insert it again, and nothing reads it meanwhile.

## Signs the decision was wrong

- Users see "일부 변경을 동기화하지 못했어요" and cannot tell which card to change, which would ask for naming it.
- A refusal the server gives for a passing reason is met, which would leave rows waiting 6 hours for nothing.
