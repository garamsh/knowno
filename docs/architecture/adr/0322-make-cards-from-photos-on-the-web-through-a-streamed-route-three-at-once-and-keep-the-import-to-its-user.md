# ADR 0322: Make cards from photos on the web through a streamed route, three at once, and keep the import to its user

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- The web read photos through a Server Action. A browser runs one Server Action at a time, so photos were read one after another, and nothing else the page saves could go until a photo was read. The phone reads three at once ([ADR 0094](0094-read-a-photo-import-of-up-to-fifty-photos-three-at-a-time-as-an-app-level-job-kept-on-the-device-and-offered-again-after-a-restart.md)).
- A long page is read in parts ([ADR 0138](0138-read-a-photo-to-the-end-of-its-page-by-reading-a-cut-reply-on-in-the-request-and-going-on-with-a-cursor-the-photo-counted-once.md)). Each part was a call of its own from the browser.
- An import is held above every page of the tab ([ADR 0183](0183-keep-a-photo-import-reading-over-every-screen-with-one-bar-at-the-top-on-both-clients.md)), and moving between pages, the sign-in page included, does not reload the tab.
- The phone's list of cards made is where they are refined. The web's review list stood in a dialog of one column, with no room for the photo beside the cards.
- stack-nextjs §3 keeps Route Handlers for the UI to answers that are streams.
- Rejected:
  - Keeping the Server Action. Photos would go on waiting for each other.
  - Calling the extraction function from the browser. The web calls every function from its server, which holds the session.
  - Keeping on the server what was read once the browser is gone. The photo and its cards would be stored, which the screen says is not done.
  - Ending the import only where the user presses sign-out. A session also ends elsewhere: in another tab, by expiry or on the server.

## Decision

- A photo is read through `POST /api/photo-cards`, a Route Handler that streams each part of the page as it is read. Cards are refined through `POST /api/photo-cards/refine`.
- Both refuse a request the browser says another site's page sent, verify the session, and only then read the body, no further than its bound, before anything reaches a function.
- At most three photos are read at once.
- When the browser goes away the read under way is stopped and the rest of the page is not asked for. The cards that reached the browser are the tab's; the server keeps none.
- An import is its user's. It ends, with its photos, its cards and its requests, once the browser is signed out or signed in as another user, and an answer that comes later is dropped. Each request names the import's user, and the routes refuse one whose session is another's. The server is asked who is signed in before the first photo is sent, which waits for the answer, on each page, each time the tab is seen again and before a save. Whatever later keeps an import past the tab follows the same rule.
- The screens of the making are the whole window at any width. From 1024 px the photo stands beside the cards made of it.

## Consequences

- A photo sent has counted against the allowance even where the browser leaves before its cards arrive.
- Three uploads and three streams are open for each import, each held up to 145 s for a part.
- Every page change while an import is open costs one request that asks who is signed in.

## Signs the decision was wrong

- Reads fail as the provider's or the function's more often than when photos were read one at a time.
- Users lose an import they meant to keep, on a page change or on coming back to the tab.
