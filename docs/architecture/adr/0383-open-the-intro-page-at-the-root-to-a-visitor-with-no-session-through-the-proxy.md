# ADR 0383: Open the intro page at the root to a visitor with no session, through the proxy

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- `knowno.app` sent a visitor with no session to `/login`, which says little of what the service does and which no search engine lists. The owner approved a page that introduces it, from a drawing.
- `/` is 홈 to whoever is signed in: the installed web app starts there, every sign-in lands there, and each page's way home is `/`.
- Next.js sends a prerendered page with `Cache-Control: s-maxage=31536000`, storable by a shared cache for a year, and its client router keeps the pages it has shown in the tab's memory by their address.
- **Alternatives considered:**
  - **A redirect from `/` to the page's own address, such as `/about`.** No address holds two pages, but the address a search engine lists is no longer the service's own. Rejected.
  - **The page at `/` for everyone and 홈 at `/home`.** It moves the installed app's start, every link home and every landing after sign-in. Rejected.
  - **One page at `/` that reads the session and draws either.** The intro page would wait on the session and could not be prerendered, and its words would arrive after the shell. Rejected.
  - **The proxy rewriting `/`, as it already serves the admin host ([ADR 0178](0178-serve-the-admin-area-at-admin-knowno-app-from-the-same-web-app-routed-by-host-in-its-own-shell-and-session.md)).** The proxy reads the session before any page is chosen. Taken.

## Decision

- On the service's host the proxy serves the intro page, prerendered at `web/src/app/intro/`, for a page load of `/` that carries no session cookie. The page has one address: `/intro` moves permanently to `/`.
- A visitor whose session has ended still carries the cookie and goes to `/login`, as from every other page: they know the service.
- The response is `private, no-store`, set by the proxy over what Next.js sends for a prerendered page.
- Only a page load gets the page. The client router's moves and prefetches of `/`, which the browser marks `Sec-Fetch-Dest: empty`, go to `/login`, and the links between this page, `/login` and the legal pages load the page anew. The router therefore never holds the intro page as `/` when a sign-in opens 홈 there.
- The page is listed by search engines at `https://knowno.app/`.
- The page's design departs from the screens' rules where the owner's drawing does, and nowhere else does: its sentences are in 합쇼체, its four type sizes are its own, its button is amber in both themes, flat and in Pretendard rather than the shared one, it draws the mascot more than once and in two drawings of its own, and its pictures use the green and red tints as paper.

## Consequences

- One address answers with two pages, so whatever caches or prefetches `/` later has to keep the session apart; the e2e specs ask in both orders.
- A browser that sends no `Sec-Fetch-Dest` gets the intro page for a client move too. The links that load anew keep it from outliving a sign-in there.
- The way back from a legal page is a page load, for a signed-in reader too.
- A visitor who signed out sees `/login` first and the intro page from their next visit to `/`.

## Signs the decision was wrong

- A signed-in user reporting the intro page at `/`, or a visitor reporting 홈's shell.
- A second page that must differ by session at one address: the rewrite then wants a rule of its own rather than a case for `/`.
