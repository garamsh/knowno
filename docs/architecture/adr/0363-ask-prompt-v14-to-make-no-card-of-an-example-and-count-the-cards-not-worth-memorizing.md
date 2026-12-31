# ADR 0363: Ask prompt v14 to make no card of an example and count the cards not worth memorizing

> Status: accepted
> Date: 2026-12-31

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- Prompt v11 ([ADR 0311](0311-name-the-places-of-a-photo-not-read-in-the-call-that-makes-its-cards.md)) asks for every item seen, says that whatever is marked is always on a card, and has the model add a card for each item none asks for.
- On a textbook page whose rules are short and whose example sentences have a word underlined or in bold, it made a blank of that word in sentence after sentence. A learner who fills such a blank recalls a word of one sentence, not the rule.
- The eval scored how much of a page was on cards, and so rewarded those cards.
- On a word list or a table everything is to be memorized, and a prompt that leaves things out must not shorten them.

## Decision

- **Prompt v14 is prompt v11 with no card for what only illustrates the material.** An example, a story, a passage quoted to read, a comparison with daily life and an activity are asked for by no card. Every fact the material states, every word of a list and every cell of a table still is. It keeps every other rule of v11.
- **It shows short examples of cards not to make** rather than long rules. One splits a sentence holding a year, a name and a reason into three cards. They name subjects no eval page has, and a blank in them is written in the card markup of the output contract ([ADR 0124](0124-send-a-fixed-output-contract-after-every-prompt-version-and-keep-a-reply-s-valid-cards.md)).
- **A mark in an example sentence points to the rule**, not to the marked word. Any other mark still puts what it marks on a card.
- **A fact that only stands beside a blank is not asked for yet**, as v11 says of one that stands on a front, and gets its own card.
- **What is left out is had by asking for more**, not by a question before the cards are made.
- **A prompt is scored on two sides**: the items recalled, and the cards not worth memorizing. It takes the served prompt's place when, over pages it was not tuned on, read three times by each and marked without the prompt's name, it
  - recalls at least 99% of the items the served prompt recalls, and misses no more items in two or more of its readings;
  - makes no more wrong cards;
  - makes under a third of the cards not worth memorizing;
  - recalls no fewer items on word lists and tables;
  - costs at most 1.5 times as much a photo.
- **A migration activates it on every plan**, adding a version and configurations and changing none, and holds the revert.
- This supersedes ADR 0311's decision on prompt v11. Its places not read stand.

## Consequences

- The scoring needs a person: which item a card asks for, and whether it is worth memorizing, is judged and not matched by terms. The eval's own scores stay for what terms can settle.
- The prompt does not say which field of a card holds a fact. A second column of a table may come as the card's `extras`, which the import list keeps off a saved card until the user turns them on ([ADR 0075](0075-store-a-vocabulary-card-s-senses-as-a-typed-block-and-show-each-label-in-brackets-before-its-meaning.md)).
- The model may still make a card of a passage printed for reading.

## Alternatives considered

- **Rewriting the prompt around choosing what to memorize.** Rejected: measured the same way twice, it put years, reasons and meanings on a front and asked for none of them.
- **A check of the cards in a second call.** Rejected: it adds a call to every photo for what one prompt can ask.
- **Dropping blanks over example sentences in code.** Rejected: the parser cannot tell an example sentence from a statement.
- **Asking the user what to memorize first.** Rejected: it puts a question before every photo.

## Signs the decision was wrong

- Users ask for more on ordinary textbook pages and get facts the page states.
- Word lists or tables come back shorter than the page.
- Blanks over example sentences are reported again.
