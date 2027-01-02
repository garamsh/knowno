# ADR 0392: Count the cards known past the day's goal

> Status: accepted
> Date: 2027-01-02

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- Past the goal the top bar read "n / m장", n the cards answered "Know" in the day and m every card ([ADR 0389](0389-count-a-card-toward-the-day-s-goal-only-once-it-is-known.md)).
- Beside every card, a count of the day alone leaves out the cards learned before it, so the bar does not say how much of the notes is known.

## Decision

Past the goal, n is the cards known, and this replaces that part of ADR 0389 alone.

- A card is known where its latest answer is "Know" and it was either answered in the study day or is next due after the day. This is the complement, among reviewed cards, of what the day still has to ask: a card due today or overdue and not yet answered is not known, nor is a new card or one last answered "Don't know".
- m and n are counted over every card of the user's own notes not deleted.
- A session counts n once, as it opens, and then changes it only by its answers, a card's last answer changed included. Time passing takes nothing off it while the session is open.
- The rule is one pure function a client, on a fixture both are tested on (`supabase/fixtures/study-day/known.json`).
- The count toward the goal, the met day, the streak, 홈, the stored goals, the next review times, the engine and the database are unchanged.
- The web reads each reviewed card's latest answer through the API as it opens a session, one embedded row a card.

## Consequences

- The top bar can show a much smaller share once the goal is reached than the full bar just before it.
- A card last answered "Don't know" and due after the day is neither known nor among the day's cards, so answering every due and new card "Know" leaves the bar short of full by such cards until they are studied ahead.
- The count drops from one study day to the next as cards fall due.
- The web's session page reads one more row a reviewed card, three more requests at 3,000 cards.
- An installed app goes on showing the day's count.

## Alternatives considered

- **Every card ever last answered "Know".** It would count cards the day is asking for again.
- **Counting again after each answer.** It reads every card for a change of one, and cards falling due during a session would make the count drop with no answer.
- **A count kept in the database.** It changes what every installed app writes to, for a number the stored answers already give.

## Signs the decision was wrong

- Reports that the count fell with no answer given, or did not fill after everything asked was known.
- The web session page's start slows with the number of cards.
