# ADR 0377: Keep the daily study time a user picks in its own table, apart from the study settings older builds write

> Status: accepted
> Date: 2027-01-01

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- A user is to pick how long to study in a day. Nothing reads the pick yet.
- `study_settings.daily_minutes` ([ADR 0085](0085-fill-each-day-s-new-cards-from-the-daily-study-minutes-the-user-sets-stored-per-user-on-the-server-and-synced.md)) holds a value that older builds still read and send.

## Decision

- **One value a user, in `public.study_time_choices`: the minutes, from 10 to 1440 in fives.** No row means none was picked. A pick is not emptied again. `study_settings.daily_minutes` is never read as a pick.
- **`public.save_study_time_choice` alone writes it, the later pick winning.** Every plan may pick.
- **It opens to an account when exam mode does**, by `public.exam_mode_open()` ([ADR 0372](0372-keep-one-exam-a-user-and-count-its-days-from-the-cards-of-the-chosen-notes-alike-on-both-clients.md)).
- **The phone keeps the row in its database and syncs it.** A pick the server refuses gives way to the server's row.

## Consequences

- Nothing reads the pick into the day's goal, the card order or a screen yet.
- A build with no code for it ignores the table.

## Alternatives considered

- **A column on `study_settings`.** Its `updated_at` is the time older builds set `daily_minutes`, so a pick would lose to a later write that holds no pick, and `daily_minutes` is `not null`, so a user with no row could not pick without a value older builds would then study by. A second time column in that row would keep the two apart only by every reader and writer choosing the right one.
