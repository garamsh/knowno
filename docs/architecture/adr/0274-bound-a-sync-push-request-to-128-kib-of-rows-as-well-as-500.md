# ADR 0274: Bound a sync push request to 128 KiB of rows as well as 500

> Status: accepted
> Date: 2026-12-26

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- A push sent 500 rows a request, whatever they weighed: 500 cards of long text were 2 to 5 MB. A request has 20 seconds, so a slow connection, or a database statement stopped for its time, failed it, and the retry sent the same request again. [ADR 0271](0271-keep-a-change-the-server-refuses-on-the-device-and-sync-everything-else.md) splits a request the server refuses, not one that gets no answer.
- A review push updates one by one the reviews the server already holds, and those updates shared the 20 seconds of the insert before them. A push whose answer was lost finds all of its reviews there, so 500 updates had 20 seconds together, at every retry.

## Decision

- **A push request holds at most 500 rows and at most 128 KiB,** each row counted as its JSON on the device, which is close to its size on the wire. A row over the bound goes alone.
- **The bound is fixed.** A request that times out is sent again as it was, not smaller. Each request taken is acknowledged, so a run that fails later still leaves less to send; 128 KiB passes in 20 seconds at 52 kbit/s, and a connection slower than that fails the pulls before it.
- **A queue is measured as it is sent,** one request's rows at a time.
- **Each request of a review push has its own 20 seconds.**

## Consequences

- A queue of long cards takes more requests: 5000 cards of 1 kB go in about 40 instead of 10. Reviews and card states weigh about 0.2 kB, so 500 of them still fit in one.
- Measuring costs under 0.1 ms a row, about 3 ms a request, where measuring 5000 cards of 3.5 kB at once took 0.3 seconds on a desktop's debug build.
- One row that cannot be sent in 20 seconds still ends each run there. Nothing bounds a card's text, and no card near that size is known.
- A pull still asks for 500 rows a page, whatever they weigh.

## Alternatives rejected

- **Halving the bound after a timeout.** It needs a size kept across runs and a rule for growing it again, to serve connections too slow for a pull.
- **Fewer rows a request, with no bound in bytes.** Few enough for long cards is far too few for reviews.
- **A larger bound.** Nearer 500 kB, a request needs a connection four times as fast.

## Signs the decision was wrong

- Devices stay offline in the middle of a push while their pulls succeed.
- The first sync of a large import is slow for the number of its requests.
