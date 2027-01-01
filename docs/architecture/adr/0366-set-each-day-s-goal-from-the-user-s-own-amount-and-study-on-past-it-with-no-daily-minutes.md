# ADR 0366: Set each day's goal from the user's own amount, and study on past it with no daily minutes

> Status: accepted; superseded in part by [ADR 0371](0371-add-a-share-of-new-cards-to-the-day-s-goal-of-reviews-and-study-it-before-the-rest-of-a-backlog.md) where it says what the user's own goal holds, the order of the due and the new cards, and that the days ahead hold no new card
> Date: 2026-12-31

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- The owner decided on 2026-12-31, before the first release, that the user sets neither daily study minutes nor a number of cards: the app sets the day's goal, and studying goes on past it with nothing held back.
- Until now the minutes decided a day's new cards ([ADR 0085](0085-fill-each-day-s-new-cards-from-the-daily-study-minutes-the-user-sets-stored-per-user-on-the-server-and-synced.md), [ADR 0283](0283-fill-each-day-s-new-cards-by-the-time-a-card-takes-in-a-day-with-the-reviews-averaged-over-two-weeks.md)), how many reviews it takes ([ADR 0289](0289-take-as-many-reviews-as-the-day-s-minutes-hold-and-let-the-latest-due-wait.md)), its goal ([ADR 0331](0331-keep-each-study-day-s-goal-and-what-was-finished-of-it-so-a-streak-counts-the-days-a-goal-was-met.md)) and until when a known card is shown again ([ADR 0329](0329-show-a-card-again-the-same-day-at-the-time-fsrs-7-sets-while-the-day-s-minutes-last.md)). Cards past them were counted apart ([ADR 0087](0087-count-the-cards-studied-past-the-day-s-plan-apart-so-they-never-reopen-the-day-or-grow-its-goal.md)).
- A goal is a signal of enough, not a limit. What is due stays due whether it is reached or not.
- Rules for the goal were compared over 60 to 90 days of made-up users under FSRS-7's default parameters:
  - A goal of the user's usual cards alone, whatever came back, let the reviews waiting grow fivefold in a month for a user whose cards came back faster than that.
  - With the week's returning cards and a fourteenth of the overdue added, up to twice the usual, the reviews waiting fell from about the second week.
  - A goal of the reviews due alone fell to a few cards a day for a user with new cards left, who then hardly started any.
- Rejected:
  - **A goal the user may change.** It is the setting this decision takes away.
  - **Raising the least goal once four of the last seven days reached theirs.** A user who does ten cards every day then swings between ten and thirteen, and misses more days than when all seven must.
  - **Asking whether to go on once the goal is reached.** The session is ended by leaving it.

## Decision

- **A study day** is from 04:00 to 04:00, over every deck. Its reviews are the cards due before it ends, those already answered in it included.
- **The usual** is the median of the distinct cards answered a day over the last 14 study days, the lower of two in the middle.
- **The goal's reviews** are all of the day's up to twice the usual. Past that they are the larger of the usual and what keeps the reviews waiting from growing: a seventh of the cards due within seven study days and a fourteenth of the overdue, rounded up, no more than twice the usual.
- **A new user's goal** is what five minutes hold at the user's pace ([ADR 0335](0335-count-the-time-a-card-takes-in-a-day-from-the-user-s-miss-rate-and-the-day-s-repeats.md)), reviews first and then new cards, for the first six study days.
- **From the seventh** it turns to the user's own by an eighth a day, and is the user's own alone from the fourteenth.
- **While new cards are left** the goal has a least, filled with new cards: five minutes' worth, or, where the user does less, the median of the last seven study days. It goes up by an eighth of five minutes' worth once all seven reached their stored goal, and is at least five cards. While the goal turns, the least stands in the place of five minutes' worth, so it comes down for a user who falls short in those days too.
- **Never more than the cards there are.** With neither a review nor a new card there is no goal.
- **Its minutes** are told at the user's pace, and not at all where the last 30 days hold too few answers to tell them, except in the first six study days, whose goal comes from minutes.
- **The goal is fixed with the day's first answer** and stored. Before it, the goal is counted at each reading.
- **Finished** is the distinct cards answered in the day, of any kind and either answer. A day is met once they reach the goal, or, where no review was due, once one card is answered; a day met stays so.
- **What is stored** is a day's date, goal, finished cards, whether it was met and when it was changed, as before. The finished cards are stored up to the goal, which installed apps refuse a day past; the cards answered beyond it are counted from the answers. Of two devices' copies the goal the server took first stands, one of no card giving way to one of some; the greater finished; and met where either is. A past day without an answer is a day missed where a review was due in it, and otherwise a day of rest, which leaves the streak as it was, new cards left or not. A day with answers and no row is a day met.
- **The order of a session**, over the decks it is opened on:
  - a card answered in the day whose time to be shown again has come;
  - every due card, in the order of [ADR 0290](0290-show-the-cards-due-before-the-new-ones-and-a-missed-card-before-both.md) and in a backlog of [ADR 0025](0025-order-a-review-backlog-by-due-date-and-pause-new-cards.md); none waits for a later day;
  - every new card, oldest first;
  - the other cards not answered that day, studied ahead: the least likely to be recalled now first, then the lower id.
- **A card studied ahead** is answered, recorded and scheduled as any other. A card not answered keeps its due time.
- **Shown again the same day**, a card comes back at the time FSRS-7 sets, known at 0.9 and missed at 0.85, however long the day was studied and whatever stage it came from. The rest of ADR 0329 stands: three others between, a missed card at once and a known one within 30 minutes, once a day, where nothing else is left.
- **The cards of a deck told on 홈** are its reviews waiting that day: those due and not answered, and those answered "모른다" every time. Cards to study ahead are not counted in it.
- **The days ahead** ([ADR 0357](0357-count-the-cards-of-each-day-ahead-as-that-day-will-take-them-each-day-before-it-finished.md)) are counted by the reviews alone, with no new card. Each day takes its reviews up to the goal's, by the usual of the study days before today, kept for the whole week, and what is left goes to the day after. With no study day to tell the usual, a day takes every review.
- **Both clients** are held to `goal.json`, `order.json` and `reshow.json` in `supabase/fixtures/study-day/`, the goals computed apart from both, and to `same-answers.json`, the memory and due time after each answer as they were before this decision.
- **Supersessions.** This replaces:
  - ADR 0085's minutes, with the ways to see and set them of [ADR 0086](0086-show-and-change-the-daily-study-minutes-on-the-today-card-the-completion-card-a-one-time-first-run-step-the-account-screen-and-the-web-s-today-page.md), [ADR 0090](0090-pick-the-daily-study-minutes-as-one-large-number-between-minus-and-plus-typed-in-place-with-two-tiles-of-what-they-mean.md) and [ADR 0091](0091-draw-the-today-card-as-a-progress-bar-and-change-the-daily-study-minutes-only-in-settings.md);
  - ADR 0283's number of new cards a day and ADR 0289's of reviews;
  - [ADR 0049](0049-study-in-one-flow-that-goes-on-past-today-s-cards-as-recorded-study-with-the-current-card-showing-its-front-alone.md)'s stop at the day's amount, and its cards past today's being due and new ones alone;
  - ADR 0087's count of cards past the day's plan;
  - ADR 0329's end of a known card's showings with the day's minutes, and its known card past the day's plan not shown again;
  - ADR 0331's goal as the cards of the day's plan, and the later edit's counts standing;
  - ADR 0357's days ahead taking what the minutes hold.

## Consequences

- The clients take this in steps: the shared rules and the time a card is shown again first, then what is stored, then the screens. Until the screens do, the day's cards are still counted from the minutes.
- A user far behind sees a goal of about their usual, though every due card is still offered.
- A user who does only half of what they are asked is brought down to five cards, and back up within about a month of reaching it.
- One card meets a day with no review due, though the goal told is larger: the circle and the streak follow the day being met, and the goal's bar its number.
- Where few cards are left, a card known comes back the same day more often than with the minutes used up.
- Studying ahead moves a card's next review by less than waiting for it would, which FSRS-7 counts by the time between.

## Signs the decision was wrong

- Users with new cards left stop starting any.
- The reviews waiting go on growing for users who reach their goal every day.
- Users reach the goal on fewer than half of the days they study.
