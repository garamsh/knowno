# ADR 0273: Store a stale sync push of a public deck with the deck private, and refuse only a write that publishes

> Status: accepted
> Date: 2026-12-26

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- [ADR 0238](0238-screen-a-note-by-rules-in-the-publish-note-function-keyed-by-a-hash-of-its-text-and-let-no-client-write-make-a-deck-public.md) refuses a client's write that makes a deck public. Builds up to v1.0.3 push a deck's `visibility` with every edit.
- Such a build can hold as public a deck the server has made private, by an admin or by a refusal. Editing the deck before it pulls that makes its push say public. The server refused the whole request, and those builds stop their sync at a refused push ([ADR 0271](0271-keep-a-change-the-server-refuses-on-the-device-and-sync-everything-else.md)), so no later change of any kind left the device.
- An installed build changes only when its user updates it. The server can free it at once.
- The publish sheet of those builds relies on the refusal: it writes `visibility = public` itself, and says "공개" succeeded when the write does. It writes one time to both `published_at` and `updated_at`. A push of a later edit never holds that pair, since an edit moves `updated_at` alone.

## Decision

- **A stale push is stored, with the deck private.** Where a client's write would make a deck public, `private.guard_deck_publication` keeps the `visibility`, `published_at`, `publication` and `hidden` the row has, or inserts the deck private. The name, the description, the look, the times and the deletion are stored, and so are the other decks of the request.
- **A write that publishes is still refused** with `42501` `publication_requires_screening`: one whose `published_at` is its `updated_at`.
- **The guard still lets no client make a deck public.** Both branches leave it private, so telling the two apart decides what the client is told and never what becomes public.
- **The guard reads the row under the lock `set_revision` takes,** so a publication decided at the same moment is seen and not undone.

## Consequences

- A device stopped by this syncs again on its next try, with no update. Its next pull brings the server's row, whose edit time is the device's own, and a tie with no unsynced edit takes the server's; the device then shows the deck private and pushes it no more.
- The deck's owner is not told on the device why the deck became private, as before.
- A push of a deck last edited at the very time it was published would still be refused. No build writes that pair but in the publish itself.

## Alternatives rejected

- **Storing every such write.** The publish sheet of v1.0.3 would say the deck is public while it is not.
- **Changing the app alone.** Builds after v1.0.3 already send no `visibility` for a public deck; the ones installed do not change.
- **Telling a push from a publish by the request's columns or headers.** A trigger sees neither without reading the text of the query.

## Signs the decision was wrong

- A client's write is found to have made a deck public.
- A publish from an old build is reported as shown public while the deck is private.
