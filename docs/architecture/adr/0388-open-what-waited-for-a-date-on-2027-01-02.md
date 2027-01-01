# ADR 0388: Open what waited for a date on 2027-01-02

> Status: accepted
> Date: 2027-01-02

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- Exam mode, the daily study time and the days' goals waited for 2027-01-04 ([ADR 0386](0386-open-exam-mode-and-the-daily-study-time-on-2027-01-04.md), [ADR 0331](0331-keep-each-study-day-s-goal-and-what-was-finished-of-it-so-a-streak-counts-the-days-a-goal-was-met.md)), and so did card reports and a public note's subject.
- The latest privacy policy, which covers them, applies from 2027-01-02 ([ADR 0387](0387-apply-the-latest-terms-and-privacy-policy-from-2027-01-02.md)).
- All of it is ready, and the decision is to open it early.

## Decision

Exam mode, the daily study time, card reports and a public note's subject are open from 2027-01-02. The server answers every signed-in account that exam mode is open. A day's goal is kept from the study day 2027-01-03, on the server and in both clients.

## Consequences

- A build made before this opens exam mode and the daily study time once it has synced the server's answer, which it keeps as an early opening. Until it is updated it keeps goals from 2027-01-04, and the web and a new build keep them from 2027-01-03.
- The web's dates are gone. The app keeps its dates, set to past days, beside the early opening.

## Alternatives considered

- **Keeping goals from 2027-01-02.** A day already met with one answer would be unmet partway through.
- **Keeping 2027-01-04.** What is ready would wait.
