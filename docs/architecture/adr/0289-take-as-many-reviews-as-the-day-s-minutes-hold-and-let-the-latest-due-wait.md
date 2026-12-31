# ADR 0289: Take as many reviews as the day's minutes hold, and let the latest due wait

> Status: accepted; its number of reviews a day, with the latest due waiting, superseded by ADR-0366
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- [ADR 0283](0283-fill-each-day-s-new-cards-by-the-time-a-card-takes-in-a-day-with-the-reviews-averaged-over-two-weeks.md) holds back a day's new cards by the daily minutes, but a day still takes every review due, so the first day after a long break runs far past them.
- In the simulation of ADR 0283, the first day after 30 days away took 125 minutes of the 20 set where every due review was taken, and 24 under the rule below. The cards remembered per minute studied were the same.
- **Alternatives considered:**
  - **Moving the due time of a review the day has no room for.** The due time is the memory model's, and sync carries it to every device. A review left as it is comes first the next day without a write.
  - **Taking the day's share from each session's decks.** A user who studies one deck first would spend the day on it, and the reviews of the others, due longer, would lose their places day after day.

## Decision

- **How many.** A day takes 1.15 × M / r review cards, rounded down and at least one, with M the daily minutes and r a review card's time, as in ADR 0283. The review cards already answered today are among them.
- **Which.** The rest of the places go to the due cards not answered today, the earliest due first over every deck, a tie going to the lower card id, so every client takes the same ones. The others wait.
- **Waiting.** A waiting card keeps its due time and nothing is written. It is neither left nor done today, so the day's count leaves it out. The next day it comes before every card due after it, so its turn always comes, however long more fall due than a day takes.
- **Past the day.** "이어서 하기" goes on with the waiting reviews of the session's decks, the earliest due first, then the new cards, oldest first. A review card answered past the day's reviews is counted apart, as [ADR 0087](0087-count-the-cards-studied-past-the-day-s-plan-apart-so-they-never-reopen-the-day-or-grow-its-goal.md) counts a new one.
- **The backlog** of [ADR 0025](0025-order-a-review-backlog-by-due-date-and-pause-new-cards.md) is found over every due card, waiting ones included.
- **A card's time** is taken as at least a millisecond, since the reviews are divided by it.
- This supersedes ADR 0025's every due card in a session, and [ADR 0049](0049-study-in-one-flow-that-goes-on-past-today-s-cards-as-recorded-study-with-the-current-card-showing-its-front-alone.md)'s going on with the new cards alone.

## Consequences

- After days away each day takes about the daily minutes, and the waiting reviews spread over the days after.
- Studying one deck past its share of the day uses the places of the others: the day's count stays the same, and their cards wait instead.
- A day finished while every due review was taken is still finished: the reviews past the day's are counted apart.
- `assistant_study_record` still counts every due card of a deck, waiting ones included.
- A phone and a web app of different versions can show different counts for the same day until both take reviews by this rule.

## Signs the decision was wrong

- Users who come back find the same number of waiting reviews week after week: their minutes hold fewer reviews than fall due.
