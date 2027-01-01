# ADR 0386: Open exam mode and the daily study time on 2027-01-04

> Status: accepted; its day of 2027-01-04 superseded by [ADR 0388](0388-open-what-waited-for-a-date-on-2027-01-02.md)
> Date: 2027-01-02

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- [ADR 0372](0372-keep-one-exam-a-user-and-count-its-days-from-the-cards-of-the-chosen-notes-alike-on-both-clients.md) opens exam mode, and [ADR 0381](0381-count-a-day-s-goal-from-the-picked-study-time-once-it-opens.md) with it the daily study time, to every account from 2027-01-11.
- Both are ready before that day, and the app is still in development.

## Decision

Both open to every account from 2027-01-04 00:00 in Korea. A user who picked no time has the days after 2027-01-04 counted for an ask. `public.exam_mode_open()` and each client name the day.

## Consequences

- A build made before this opens both from 2027-01-04 once it has synced the server's answer, which it keeps as an early opening. One that has not synced it opens them from 2027-01-11.
- Such a build counts only the days after 2027-01-11 for an ask of a user who picked no time.
- A day earlier than the clients name can be set by the server alone; a later one needs new builds.

## Alternatives considered

- **Keeping 2027-01-11.** What is ready would wait a week.
- **The server's answer alone.** A client that has not synced would never open.
