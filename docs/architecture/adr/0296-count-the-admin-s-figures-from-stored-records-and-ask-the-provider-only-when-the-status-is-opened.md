# ADR 0296: Count the admin's figures from stored records, and ask the provider only when the status is opened

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- The redrawn admin area (PR 1103) left out every figure the server did not answer: daily studying users, the 7, 30 and 90 day figures, a user's photos this month, sign-in providers and log, the list of failures, the assistant's cost, the service's status, and a way to hide test accounts.
- The PM approved a design for them on 2026-12-27, built in three pull requests: the counts, failures and test accounts; the assistant's cost; and the status.
- The privacy page's purposes are to count how many people signed up and studied and to check that requests work. Reading one person's study day by day is neither.
- A photo extraction's tokens are not stored; a function log keeps them for 7 days. An assistant message's and a photo read's tokens are stored.
- OpenRouter's account balance (`/api/v1/credits`) needs a management key, which can create and delete keys. `/api/v1/key` answers the calling key's remaining limit and usage.

## Decision

- **Counts and failures come from records already stored.** No new record of a user's activity is made. The failure list answers a time, a plan and a kind, with no user, text or photo.
- **No function reads one user's study by day.**
- **A test account is a row an admin writes** in `private.test_accounts`, never guessed from an email. It leaves the counts of people and, unless asked for, the list of users. It changes no role, plan or limit, and costs stay counted.
- **The assistant's cost is estimated** from the stored tokens and a price an admin enters per model, appended with the time it starts and never rewritten. A model without a price shows its tokens and says so. Photo extraction stays estimated per photo, and its tokens are not stored.
- **The service's status is asked when the page is opened**, and remembered for about a minute. No history is kept. The key stays in the function that asks, and only the remaining limit and the usage are answered, with no key name or part. A scheduled job is reported by its time and whether it succeeded, without its error text. No management key is stored.

## Consequences

- A past month's figures shrink when an account is deleted, as its records go with it.
- The assistant's estimate reads high where a provider discounts cached input, which is not stored.
- A call refused or broken before it was counted is in no list.
- The status shows only the present.
- The functions' speed was measured on 1,000,000 answers and 10,000 users with no plan grant and 10 photos a user; thousands of granted or heavy users were not measured.

## Signs

- A figure an operator needs is wrong because an account's records are gone.
- The estimate and a provider's invoice differ by more than the operator can act on.
- A question about the service is asked about an hour already past.

## Note, 2026-12-27

The consequence that cached input is not stored no longer holds: ADR 0305's record keeps each message's and photo read's tokens read from the prompt cache. The estimate costs them at a cache-read price the admin enters. A write to the cache is still costed as input, so the estimate reads low where a provider charges more for it.
