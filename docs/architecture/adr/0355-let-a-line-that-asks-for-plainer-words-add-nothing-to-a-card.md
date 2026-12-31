# ADR 0355: Let a line that asks for plainer words add nothing to a card

> Status: accepted
> Date: 2026-12-28

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- [ADR 0354](0354-refuse-a-button-s-change-that-explains-a-blank-or-loses-a-limit-and-leave-a-card-whose-term-the-model-is-unsure-of.md) checks what `easier` and `shorter` do to a card, and leaves the user's own line unchecked, since a line may ask for the very change.
- A line such as "쉽게 설명해 줘" names no such change. It asks for the card's own words said more simply.
- The same route takes lines that do name one: a translation, an example, a term's meaning, the sides swapped, cards taken out.

## Decision

- **The model says in `asks` what the line is after**, before any card: `plainer` when it asks for plainer words alone, `other` for anything else or something else too. A second answer does not take `plainer` back.
- **A `plainer` change passes ADR 0354's two checks and a third, `saysMore`.** A card keeps its blocks and rows and becomes one card. It gets no new parenthesis, number or sentence, and does not grow past a question's ending or a little rewording. An answer of one or two words stays as it is. Chinese or Japanese letters are refused as by a button.
- **An `other` line is taken as before.**

## Consequences

- Most short cards are left as they are by such a line, which then answers `no_changes`.
- A line that asks for plainer words and something else is held by the instructions alone.
- A new fact worded into a sentence of about the same length passes the check; the instructions forbid it.

## Alternatives considered

- **The line's words looked for in code**, such as 쉽게. "쉽게 외우게 영어도 써 줘" has the word and asks for an addition, and a line can ask the same without it.
- **The checks on every line.** They refuse what a line asks for by name.
- **A meaning allowed when another card says it.** It can be put beside the wrong term.

## Signs the decision was wrong

- Lines that name an addition come back refused.
- A card changed by such a line says what it did not.
