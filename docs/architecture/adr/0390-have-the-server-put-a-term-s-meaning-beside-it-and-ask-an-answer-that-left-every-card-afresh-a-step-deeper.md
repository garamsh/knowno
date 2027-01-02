# ADR 0390: Have the server put a term's meaning beside it, and ask an answer that left every card afresh a step deeper

> Status: accepted
> Date: 2027-01-02

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- By [ADR 0310](0310-refine-cards-by-one-request-to-the-assistant-function-that-stores-no-card-and-counts-by-set.md) the model writes each changed card whole, and by [ADR 0354](0354-refuse-a-button-s-change-that-explains-a-blank-or-loses-a-limit-and-leave-a-card-whose-term-the-model-is-unsure-of.md) `easier` lists the hard terms first and then writes the cards.
- A model that writes a card again to add a meaning may put the meaning elsewhere, or change words it was not asked to.
- A call whose answer left every card of the user's own line was asked again with that answer in view. A model shown its own answer tends to give it again.
- Card text has no HTML, and a model at times writes a new line as a tag.

## Decision

- **`easier` changes no word of a card.** The model says of each card whether its words are everyday ones or it has terms of a subject, and gives each term's meaning. The server puts the meaning in parentheses, with no space, right after the first place the term stands as a word of its own and the checks of ADR 0354 take it: not in a longer word, a blank, a hidden cell, code, a formula or parentheses, nor where the term is explained already. A term with no such place is passed over. At most three terms of a card are explained. A card that is refused is no longer sent back.
- **A hard sentence is put in plainer words only by the user's own line**, as [ADR 0355](0355-let-a-line-that-asks-for-plainer-words-add-nothing-to-a-card.md) has it.
- **An answer that is none is asked afresh, a step deeper.** When a line's first answer leaves every card, or any first answer says nothing of every card, the same turn is asked again without that answer, at the next effort above. `easier` is asked at the next effort above the configuration's from its first call. The model stays, and a call is asked at most twice. At Anthropic's own API the effort stays, since a configuration is saved against a table of the efforts each model takes.
- **A `<br>` a model writes is a line break**, for every card the functions read: refining, the chat, the MCP server and photo import. One in code stays, as do those of a card about HTML, of a stored card that had one, and of a table with hidden runs.

## Consequences

- `easier` writes less, and its meanings stand in one form.
- `easier` no longer makes a hard sentence plainer.
- What may follow a Korean word is a list of particles. A term before an ending the list does not hold is passed over.
- A deeper call writes reasoning tokens, which are charged as output.

## Alternatives considered

- **A check that refuses a meaning that is not beside its term.** It costs a second call, and the second answer may do the same.
- **The server deciding which cards are easy** by their letters. A foreign word's meaning may itself be a term.
- **The first answer shown again with a request to look harder.** A model shown its answer tends to keep it.
- **Another model for the second call.** It would cost more, and the reasons for the plan's model would not hold for it.
- **The instructions alone for the line break.** A rule in words does not hold for every answer, and code can.

## Signs the decision was wrong

- Terms that are on a card are often passed over.
- The answers of `easier` still differ for one card, or take longer than before.
- Users ask the button for plainer sentences.
