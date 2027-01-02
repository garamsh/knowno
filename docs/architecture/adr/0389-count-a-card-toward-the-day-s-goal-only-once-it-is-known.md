# ADR 0389: Count a card toward the day's goal only once it is known

> Status: accepted
> Date: 2027-01-02

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- The day's goal counted the distinct cards answered, "Don't know" as much as "Know" ([ADR 0366](0366-set-each-day-s-goal-from-the-user-s-own-amount-and-study-on-past-it-with-no-daily-minutes.md)), so a day was met with cards still missed.
- The same count said how many cards the day takes, and how much of a goal is done.
- Installed apps count the old way, and study goals are stored from 2027-01-03 ([ADR 0388](0388-open-what-waited-for-a-date-on-2027-01-02.md)).

## Decision

A day has two counts, in one pure function a client, on a fixture both are tested on (`supabase/fixtures/study-day/count.json`). The cards drawn are the distinct cards answered in the day. The cards finished are those answered "Know" in it at least once.

- Finished is what the top bar, 홈, the met day, its partly filled circle and the stored `finished` count, on a past day counted again too.
- Drawn says whether the day takes more cards. Once it reaches the goal and fewer are finished, a session shows only the day's missed cards, on whatever visit and from whatever note. A session of notes with no missed card of their own takes cards as before, so none stops with nothing to show.
- A goal reached once stays reached. A missed card deleted before it was known comes off the goal where the day has no other to take its place.
- The usual daily amount, the estimated minutes, an exam's count and the raising of the least a goal comes down to go on counting the cards drawn, so no goal changes by this.
- The backlog card's count drops once its card is known.
- Past the goal the top bar reads "n / m장", n the cards finished and m every card of every note not deleted, its bar that share, never shorter than its own height once n is over 0. It replaces "오늘 n장".
- The answers stored, the next review times and FSRS are unchanged, and so is the database.

## Consequences

- A day with no review due is met by a card known, not by any answer.
- A note studied alone, with none of its own cards missed, can finish the goal with other cards while another note's missed cards wait.
- An installed app goes on counting the cards drawn, so its numbers can be higher than the web's for the same day, and it can store a day as met with cards still missed. The server's merge keeps the most finished of any copy and a met day met, so neither is taken back.
- m is counted as a session opens, not with each answer.

## Alternatives considered

- **Holding a session back from new cards while any note has a missed one.** A note with none of its own would show nothing.
- **Storing the cards drawn beside the cards finished.** The answers already say it, and a column would change the database every installed app writes to.
