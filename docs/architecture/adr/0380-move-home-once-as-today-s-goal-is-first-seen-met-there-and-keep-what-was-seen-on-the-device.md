# ADR 0380: Move 홈 once as today's goal is first seen met there, and keep what was seen on the device

> Status: accepted
> Date: 2027-01-01

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- A session can end without passing a screen that shows the day met, and the owner chose that 홈 shows the change.
- [ADR 0351](0351-move-the-finished-screen-once-as-a-session-meets-the-day-from-today-s-circle-to-the-grass.md) moves the finished screen as its session meets the day, and rejected playing that movement wherever the screen opens on a day met, since it would tell of a change the session did not make. 홈 is not one session's screen: what it tells is the day.
- Rejected:
  - Starting it from the session that met the day. A day met by a session left for a note, by another device or by a sync would not be told, and 홈 would depend on how the session was closed.
  - Keeping on the server that it was shown. It is a fact of what one device has drawn, and nothing else reads it.
  - A line of words on 홈. The owner chose that 홈 gains none.

## Decision

- 홈 moves the first time an account is seen on a device with today's goal met: today's circle fills, its check comes with the new count and the grass grows by the day, as ADR 0351 orders them, after 0.3 s for 홈 to come into view. It ends 1.8 s after it begins.
- Only the goal met and not yet shown start it, however 홈 was reached.
- The circle fills from as far as 홈 last showed today's goal done, from empty where it showed none.
- Once a study day for each account on each device. What was shown is kept on the device under the account's id, and no account's is read as another's.
- A day gone by before 홈 is seen is not told of.
- While 홈 is not seen it waits. Every button works throughout, a screen reader reads each value once, as it ends, and under reduce motion everything is drawn as it ends.
- A goal not met moves nothing.

## Consequences

- A second device moves once too.
- A device that clears its storage, or a browser that refuses it, may move again the same day.
- While the finished screen moves as ADR 0351 says, a day met in a session moves there and again on 홈.
- The times are written in both clients, in `goal_day.dart`, `goal-day.tsx` and `globals.css`.

## Signs the decision was wrong

- Users see the movement on 홈 long after the session that met the day and do not connect the two.
- The movement drops frames on an older phone.
