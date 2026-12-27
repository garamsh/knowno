# ADR 0295: Keep the admin's searches out of the address and read them through a server action

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- 사용자 searches by email, and 신고's and 공개 노트's search takes the owner's email. [ADR 0181](0181-list-every-user-in-admin-as-a-paged-table-filtered-by-plan-and-status-with-the-one-chosen-beside-it-and-give-plans-and-admins-a-page-each.md) put 사용자's search in the address as `q`, and the notes' search did the same, so a searched email reached the browser's history and the server's request log.
- `stack-nextjs.md` §3 reads a page's data in a Server Component, whose only inputs from the browser here are the address and cookies.
- **Alternatives considered:**
  - **A cookie holding the search, read by the Server Component.** Every tab would share one search, a new tab opened from a row would carry it, and it would outlive the page. Rejected.
  - **Reading every user into the browser and searching there.** ADR 0181 rejected it for the list's growth. Rejected still.
  - **The address holding the found user's id.** A search finds many users, and a note's name is searched too. Rejected.
  - **A server action that reads and returns the list drawn.** The search travels in a POST body. Taken.

## Decision

- 사용자's and the notes' searches are held by the page and never put in an address. A server action reads what they find and returns the list drawn on the server; it parses the filters it is given as the page parses the address, and the database functions refuse a caller who is no admin.
- The plan, status, page size, page and chosen user stay in 사용자's address, and the view in the notes'. This supersedes ADR 0181's `q`; the rest of ADR 0181 stands.
- A reload empties the search. A link opened in a new tab shows the list unsearched, with its user by id.

## Consequences

- A read reaches the server through a server action, which `stack-nextjs.md` §3 gives to forms and writes: a search is a form of the page's own, and the read stays on the server.
- An address cannot be shared or bookmarked with its search, and the back button does not return to an earlier search.
- A write made while a search shows reads the search again, as the page is drawn again.

## Signs the decision was wrong

- Operators retyping a search after moving between pages often enough to ask for it back.
- A second read that needs the same path: the pattern then belongs in the stack's conventions, not in this ADR.
