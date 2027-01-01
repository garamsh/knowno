# ADR 0354: Refuse a button's change that explains a blank or loses a limit, and leave a card whose term the model is unsure of

> Status: accepted
> Date: 2026-12-28

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- [ADR 0310](0310-refine-cards-by-one-request-to-the-assistant-function-that-stores-no-card-and-counts-by-set.md) has the server keep what a refinement may not change, and check that a text card's front does not come to say its answer.
- A cloze and a table show part of themselves before the reveal too, and hide the rest.
- A shorter card says the same only while its conditions, numbers and subject are on it. These are words and signs that code can look for.

## Decision

- **`easier` and `shorter` pass two checks of the card before and after**, in `refine_checks.ts`. A card that fails one is sent back once with the reason and then left, as any other.
- **Nothing shown before the reveal explains the answer.** A front, a sentence around its blanks or a table's row refuses new words of the answer, and new parentheses beside a blank, in the row of a hidden cell, or after a term its back explains. A hidden number is the exception in a table's row. What a blank hides stays as it is, and a card with a blank gets no new block: a meaning goes into the back of a text it already has, or nowhere.
- **Nothing that limits what a card says is lost**: a word such as 만, 제외, 이상 or 가장, unless another of the same meaning takes its place, a number, a formula, what stands in parentheses, and what stands before a colon at the head of a front.
- **`easier` lists the hard terms first**, each with its meaning and whether a card says it, every textbook does, or the model is unsure. A card with a term it is unsure of is left, whatever the call then does with it.

## Consequences

- A card that could have been made easier or shorter is at times left as it is.
- The words that limit are a list, in Korean and English. A card in another language is held to its numbers, formulas, parentheses and heads alone.
- An `easier` call writes the terms beside the cards, so its answer is longer.

## Alternatives considered

- **The instructions alone.** They say the same, and a check holds whatever model a plan has.
- **A meaning beside the answer inside the blank.** It changes what the learner is to recall.
- **Every word of the card compared.** Fewer words is what `shorter` is for.
- **The split and the user's own line checked too.** A split moves words between cards, and a line may ask for the very change.

## Signs the decision was wrong

- `not_done` names cards that a person finds rightly changed.
- A change that passes still explains an answer or loses a condition.
