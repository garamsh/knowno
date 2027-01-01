# Server study reads

The study functions the database serves: each user's study settings, picked study time, each study day's goal, the study day's start, the streak, the study days, the record the web reads, the study record the assistant reads, and each card's memory with each account's scheduling model.

## Current decisions

### Study settings

- `public.study_settings` holds a user's daily study minutes: `user_id`, the key, referencing `auth.users` with `on delete cascade`; `daily_minutes`, checked to 5 to 180; and `updated_at`, when the user last set them, on whichever client ([ADR 0085](adr/0085-fill-each-day-s-new-cards-from-the-daily-study-minutes-the-user-sets-stored-per-user-on-the-server-and-synced.md)). A user without a row studies the default, 20 minutes.
- Row-level security lets a user select its own row alone; no client role may insert, update or delete it. `public.save_study_settings(daily_minutes, updated_at)`, `security definer`, executable by `authenticated` and not `anon`, stores the caller's row where the stored one is older or absent, and answers whether it did, so an older push from another device never overwrites a later edit.
- The phone pulls the row whole on every sync run and pushes it through the function ([`sync.md`](sync.md)); the web reads it with `readToday` and saves it through the same function ([`web-study.md`](web-study.md)).
- Migration `20261019230004_study_settings.sql` creates the table, its policy and the function, and changes no row.

### Picked study time

- `public.study_time_choices` holds one row a user who picked a daily study time: `user_id`, the key, deleted with its account; `minutes`, from 10 to 1440 in fives; `updated_at`; and a server-set `revision` ([ADR 0377](adr/0377-keep-the-daily-study-time-a-user-picks-in-its-own-table-apart-from-the-study-settings-older-builds-write.md)). It is apart from `study_settings`.
- Row-level security lets a user select its own row alone. `public.save_study_time_choice(minutes, updated_at)`, `security definer`, executable by `authenticated` and not `anon`, is its only write: the later pick wins, on every plan, and it refuses a suspended account and one `public.exam_mode_open()` is not true for.
- Migration `20261227210000_study_time_choices.sql` creates them and changes no row.

### Exam

- `public.exams` holds one row a user: `user_id`, the key, deleted with its account; `exam_date`, null where exam mode is off; `deck_ids`, empty then and otherwise 1 to 200 notes; `updated_at`; and a server-set `revision` ([ADR 0372](adr/0372-keep-one-exam-a-user-and-count-its-days-from-the-cards-of-the-chosen-notes-alike-on-both-clients.md)).
- Row-level security lets a user select its own row alone. `public.save_exam(exam_date, deck_ids, updated_at)`, `security definer`, executable by `authenticated` and not `anon`, is its only write: the later edit wins, and it refuses a suspended account, a closed mode, another's note, a date outside its bounds and, turning it on, a Free plan.
- `public.exam_mode_open()` answers whether the mode is open to the caller; `private.exam_mode_early` names the accounts it opens to early.
- Migration `20261227200000_exams.sql` creates them and changes no row.

### Study goals

- `public.study_goals` holds what each study day asked of a user: `user_id` and `day`, the key, the day's date where the user was, from 04:00 to 04:00; `goal`, how many cards the day asked for; `finished`, how many of them were finished, from 0 to `goal`; `met`, whether the day was met at any time in it; `updated_at`; and a server-set `revision`, indexed after `user_id`, the pull cursor ([ADR 0331](adr/0331-keep-each-study-day-s-goal-and-what-was-finished-of-it-so-a-streak-counts-the-days-a-goal-was-met.md)). A day whose `goal` is 0 and that is not `met` held no card. A row has no tombstone; it deletes with its user.
- Row-level security lets a user select its own rows alone; no client role may insert, update or delete one. Two functions store them, one for each kind of goal. Each is `security definer`, executable by `authenticated` and not `anon`, takes a json array of days, one object a day, refuses a suspended user and a request with a day that lacks one of its parts, and answers the days it took. A day the merge leaves as it was is not written, so its `revision` stays. A day that has begun in no time zone, judged at UTC+14, is left out, so a clock set wrong refuses no request.
- `public.save_day_goals(goals)` stores the goals the app sets ([ADR 0366](adr/0366-set-each-day-s-goal-from-the-user-s-own-amount-and-study-on-past-it-with-no-daily-minutes.md)), which both clients send.
  - Where a day is stored already, or given more than once in a request, its copies become one: the goal is the one stored, else the earliest edit's, one of no card giving way to one of some; `finished` the most of any copy, up to that goal; and `met` once any copy is or they reach it. `supabase/fixtures/study-goals/day-merge.json` lists the cases.
  - `private.keeps_day_goal(day, sent_at)` keeps the days from 2027-01-04, when the privacy policy that names these rows takes effect.
- `public.save_study_goals(goals)` is what installed apps call with goals counted from the daily minutes. It stores none, so the table holds goals of the one kind.
  - Where a day is stored already, it stays met once either copy is, and its counts are the later edit's, or of two edits at one time, those with more finished, then the larger goal; a day that held no card never takes the place of one that did. A day given more than once in a request is merged the same way. `supabase/fixtures/study-goals/merge.json` lists the cases.
  - `private.keeps_study_goal(day, sent_at)` leaves out a day before the first one kept, which never comes, so that no row is stored ([ADR 0368](adr/0368-store-no-goal-counted-from-the-daily-minutes-so-a-streak-goes-on-counting-the-days-with-an-answer.md)).
- The app writes a day with each answer and syncs it ([`sync.md`](sync.md)), and the web with each answer ([`web-study.md`](web-study.md)).
- Migration `20261227076000_study_goals.sql` creates the table, its policy and the two functions, and changes no row, and `20261227160000_keep_no_study_goal.sql` moves the first day kept from 2027-01-04 to one that never comes. `20261227190000_save_day_goals.sql` adds the function for the goals the app sets and its private one, and changes no row. Each header says how to revert it.

### Study day start

- `public.study_day_start_hour()` returns 4, the hour a study day starts at in local time, `studyDayStartHour` of `app/lib/study/src/queue.dart` and `web/src/features/study/queue.ts`. `study_streak_before`, `study_days_before` and `study_record_days` start each study day there, so the server holds the hour once (issue #220).
- `web/src/features/study/__tests__/rules.test.ts` fails when the hour the latest migration defining the function returns differs from `queue.ts`'s, and `study_day_start_test.sql` when one of the three functions does not follow a change of it.
- It is `immutable`, `security invoker`, and sets `search_path = ''`. `execute` is revoked from `public` and `anon` and granted to `authenticated`, which calls the three functions.
- Migration `20261019180001_study_day_start.sql` added it and replaced the three functions with the same results, changing no row.

### Streak

- `public.study_streak_before(time_zone, before)` returns how many study days in a row before the one holding `before` the caller met the goal of ([ADR 0331](adr/0331-keep-each-study-day-s-goal-and-what-was-finished-of-it-so-a-streak-counts-the-days-a-goal-was-met.md)), with days from 04:00 to 04:00 in the zone named, starting at `study_day_start_hour()` ([ADR 0034](adr/0034-key-synced-rows-by-client-made-uuids-purge-tombstones-past-a-revision-horizon-and-index-each-query.md) §4). The web's `readToday` calls it ([`web-study.md`](web-study.md)).
- It walks back one date at a time, each day from local 04:00 to local 04:00, so a day across a change of offset keeps both ends, and stops at the first day partly done or missed. A day is met as its `study_goals` row says; without a row, or where the row says it held no card, one answer makes it met, looked for in `reviews_user_id_reviewed_at`; and a day that held no card is passed over, adding nothing.
- `supabase/fixtures/study-goals/streak.json` lists the cases, which the phone and the web count too.
- It is `security invoker`, so row-level security decides what it reads, `stable`, and sets `search_path = ''`. `execute` is revoked from `public` and `anon` and granted to `authenticated`. A zone Postgres does not know raises `22023`.
- Migration `20261017090000_study_streak.sql` added it, and `20261227082000_streak_by_goal.sql` made it count the goals met in place of the days with an answer, under the same signature, which installed apps and the web call. Neither changes a row.

### Study days

- `public.study_days_before(time_zone, before, days, cap_ms)` returns the caller's latest `days` study days before `before`, oldest first, each from 04:00 to 04:00 in the zone named, as `web/src/features/study/queue.ts` counts them, starting at `study_day_start_hour()`: its start, and the time and number of the answers that were not their card's first answer and of those that were, and the number of its review cards, those answered before the day, with the time of every answer to them, each answer counted up to `cap_ms`; and how many of the first answers, and of the review cards' first answers of the day, were "again" ([ADR 0335](adr/0335-count-the-time-a-card-takes-in-a-day-from-the-user-s-miss-rate-and-the-day-s-repeats.md), [ADR 0283](adr/0283-fill-each-day-s-new-cards-by-the-time-a-card-takes-in-a-day-with-the-reviews-averaged-over-two-weeks.md), [ADR 0043](adr/0043-set-each-day-s-new-cards-from-the-user-s-recency-weighted-study-time-and-pace-and-count-an-answer-s-time-only-in-the-foreground.md)). The web's `readToday` calls it with 30 days and 30 s ([`web-study.md`](web-study.md)).
- A day without an answer is no study day, so it is neither returned nor counted. The function walks back one study day at a time, each step one backward probe of `reviews_user_id_reviewed_at`, then reads the window's answers through the same index; whether an answer is its card's first is one probe of `reviews_user_id_card_id`.
- It is `security invoker`, `stable`, and sets `search_path = ''`. `execute` is revoked from `public` and `anon` and granted to `authenticated`. A zone Postgres does not know raises `22023`.
- Migration `20261018090000_study_days.sql` added it, and `20261226232756_study_days_review_cards.sql` its review cards and `20261227077000_study_days_misses.sql` its misses, each by dropping it and creating it again with its arguments, its earlier columns and its privileges as they were. None changes a row.

### Record

- `public.study_record_days(time_zone, before)` returns one row per study day before `before` holding one of the caller's answers, oldest first, each from 04:00 to 04:00 in the zone named, starting at `study_day_start_hour()`: its start, the distinct cards answered, its scheduled reviews and those answered "good" ([ADR 0037](adr/0037-define-the-record-tab-s-retention-recall-bands-mastered-weeks-and-study-days-and-compute-them-on-the-device.md), [ADR 0047](adr/0047-read-the-web-record-through-two-server-functions-and-fold-it-through-the-engine-on-the-server.md)). A review is scheduled when it is its card's first answer of the day and the card has an answer on an earlier day. Every answer counts, whether or not its card is live. It reads the caller's answers through `reviews_user_id_reviewed_at`.
- `public.study_analysis_answers()` returns one row per card of the caller's with an answer, live or deleted: its ratings, times, fuzz factors and durations, each an array, oldest first. It is `security invoker`, `stable`, with `search_path = ''`, executable by `authenticated` alone, and the web's `/record` page reads it ([`web-study.md`](web-study.md), [ADR 0319](adr/0319-show-an-analysis-of-the-answers-in-place-of-the-record-computed-alike-on-both-clients.md)). Migration `20261227083000_study_analysis_answers.sql` added it, changing no row.
- `public.study_record_cards()` returns one row per live card of a live deck of the caller's with an answer: its state or nulls, and its answers' ratings, times and fuzz factors, oldest first. A card's answers are read through `reviews_user_id_card_id`; the cards are the whole library, as the web's library read scans them.
- Both are `security invoker`, `stable`, and set `search_path = ''`. `execute` is revoked from `public` and `anon` and granted to `authenticated`. A zone Postgres does not know raises `22023`. The web's 홈 reads the study days from the first ([`web-study.md`](web-study.md)); a web build from before ADR 0319 reads the record through the first and the second or `study_record_memories`.
- Migration `20261018090001_study_record.sql` added them, changing no row.

### Study record read

- `public.assistant_study_record(deck_id, period_days, time_zone, at)` ([`assistant.md`](assistant.md) §Tools, `read_study_record`, #761) answers the caller's study record as one json object, from `decks`, `cards`, `card_memories`, `card_states` and `reviews` read as the caller and filtered to the caller's own rows, since a public deck of another user is readable by row-level security: `decks`, the live decks (the one `deck_id` names, when given), oldest first, each with its live cards `new` (neither memory nor state), `learning` and `mastered`, `due`, and `answers` and `known` within the period; and `missed`, up to 50 live cards of those decks answered "again" in it, most often first, each with its `misses`, its `answers` and the stored `front`, `back`, `template` and `template_version` a card is read by. It is `security invoker`, `stable`, with `search_path = ''`; `execute` is revoked from `public` and `anon` and granted to `authenticated`. `time_zone` is `Asia/Seoul` unless given and `at` is now unless given; the assistant passes the zone its message's `context.time_zone` names, checked as an IANA name before the call, and Asia/Seoul when it names none or one the runtime or this function does not know (SQLSTATE `22023`), and never `at`. The study settings hold no zone, and the daily budget's day is Asia/Seoul's.
- **The rules, held once.** A card's state here is its row of `card_memories` or of `card_states`, whichever holds the later last review, the memory on a tie, since an account that studies on installed builds alone has only `card_states` up to date ([ADR 0284](adr/0284-keep-fsrs-7-card-memories-in-new-tables-and-each-account-s-scheduling-model-over-time-on-the-server.md)). A card is mastered when its state's due time less its last review is at least `public.mastered_interval()`, 21 days, `masteredInterval` of `app/lib/study/src/overview.dart` and `masteredIntervalDays` of `web/src/features/study/overview.ts`, learning when it has a state below that, and new without one; a reviewed card is due when its due time is before the end of the study day holding `at`, the day running from `study_day_start_hour()` to the next in the zone, as the queue's due rule. A period counts the answers from `at` less `period_days` days, that instant included.
- Nothing yet compares `mastered_interval()` with the clients' constants: `rules.test.ts` compares the queue's constants and the study day's hour alone.
- Migration `20261108160000_assistant_study_record.sql` creates the two functions and changes no row and no existing object. **Revert:** `select private.revert_assistant_study_record();` and then `drop function private.revert_assistant_study_record();`, run once by the PM against production, drop both functions. Migration `20261227004500_card_memories.sql` replaced the read, which gives the same result for an account without a memory.

### Card memories

- `public.card_memories` holds a reviewed card's memory, one row a card: the model that computed it, 6 or 7, its stabilities and difficulty, its last review and due time, and how many reviews it covers. FSRS-7 alone has a `stability_fast` ([ADR 0284](adr/0284-keep-fsrs-7-card-memories-in-new-tables-and-each-account-s-scheduling-model-over-time-on-the-server.md)).
- A memory follows from the card's reviews and its account's models over time alone, so a client may rebuild it at any time: it is computed with the model in force now over every review, and its due time is what the model in force at the last review gave. The server computes none.
- `public.schedule_models` holds which model an account runs from a time on, one row a change; the latest at or before a time is in force at it. An account without a row, and a time before its first, runs FSRS-7. A user reads its own rows and no client writes one.
- `public.schedule_model()` answers the model in force for the caller now.
- `public.stale_card_memories(max_cards, after_card_id)` returns up to `max_cards`, 500 at most and by default, of the caller's live cards whose memory is missing, was computed by another model, covers another number of reviews, or is older than a change to one of them, each with its answers, oldest first. Cards come in id order after `after_card_id`. A card whose memory the caller cannot store, one the engine refuses or any card of a suspended user, stays listed, so a caller reads on from the last id it got until a page is empty.
- `public.study_record_memories()` is `study_record_cards()` reading `card_memories`. A web build from before ADR 0319 calls it on `/record` and computes from the answers alone ([ADR 0287](adr/0287-compute-a-card-s-memory-on-the-web-s-server-from-its-answers-and-bring-behind-memories-up-to-date-before-a-page-reads-them.md)).
- The three functions are `security invoker`, `stable`, with `search_path = ''`, executable by `authenticated` and not `anon`.
- `private.set_schedule_model(account, model)` moves an account from now on, one way or back. `private.hold_accounts_on_fsrs6()` holds every account without a row on FSRS-6 for all its reviews; the migration runs it, and the PM runs it once more right before the first build that reads memories is opened, never after, since it would move an account that already runs FSRS-7. No client role may execute either.
- Migration `20261227004500_card_memories.sql` creates the two tables and five functions and changes no row of an existing table. Its header says how to revert it.

## Rationale

- [ADR 0331](adr/0331-keep-each-study-day-s-goal-and-what-was-finished-of-it-so-a-streak-counts-the-days-a-goal-was-met.md) records why a study day's goal is stored, and why a function merges it.
- [ADR 0043](adr/0043-set-each-day-s-new-cards-from-the-user-s-recency-weighted-study-time-and-pace-and-count-an-answer-s-time-only-in-the-foreground.md) records why the web reads a day's study days through `study_days_before`.
- [ADR 0283](adr/0283-fill-each-day-s-new-cards-by-the-time-a-card-takes-in-a-day-with-the-reviews-averaged-over-two-weeks.md) records why it returns the review cards.
- [ADR 0047](adr/0047-read-the-web-record-through-two-server-functions-and-fold-it-through-the-engine-on-the-server.md) records why the web's 분석 reads through two functions, and folds the cards through the engine on the server.
- [ADR 0284](adr/0284-keep-fsrs-7-card-memories-in-new-tables-and-each-account-s-scheduling-model-over-time-on-the-server.md) records why FSRS-7 memories have their own table and why an account's model is kept over time.

## Open questions

- A rating changed between a client's read of a stale card and its write of the memory is not listed again: the write takes a revision later than the change's. The next review of the card brings it up to date.
