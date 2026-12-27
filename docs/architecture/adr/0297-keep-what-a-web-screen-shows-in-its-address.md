# ADR 0297: Keep what a web screen shows in its address

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

A search, an open card and a sheet opened by `?adding=1` disagreed with the address: a reload lost the first two and reopened the third, no card could be opened in a new tab, and 말랑이's way back was a button that could leave the site.

## Decision

What a screen of the web's service shows is in its address, by the rules [`web.md`](../web.md) §Addresses states. The admin area is not held to them. The screens write their state through one helper, with `history`, rather than through the router, which would read the page on the server again.

## Consequences

A new screen or view names its state in the address. The server renders a page without that state, so it appears once the page is hydrated. A search can reach the server's records through a reload or a shared link.
