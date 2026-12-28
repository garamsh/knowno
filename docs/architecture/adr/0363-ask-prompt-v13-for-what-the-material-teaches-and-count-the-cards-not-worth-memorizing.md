# ADR 0363: Ask prompt v13 for what the material teaches and count the cards not worth memorizing

> Status: accepted
> Date: 2026-12-28

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- Prompt v11 ([ADR 0311](0311-name-the-places-of-a-photo-not-read-in-the-call-that-makes-its-cards.md)) asks for every item seen, says that whatever is marked is always on a card, and has the model add a card for each item none asks for.
- On a textbook page whose rules are short and whose example sentences have a word underlined or in bold, it made a blank of that word in sentence after sentence. A learner who fills such a blank recalls a word of one sentence, not the rule.
- The eval scored how much of a page was on cards, and so rewarded those cards.
- On a word list or a table everything is to be memorized, and a prompt that leaves things out must not shorten them.

## Decision

- **Prompt v13 asks for what the material teaches and leaves out what only illustrates it.** Every statement the material makes about its subject, every entry of a list and every cell of a table is an item. An example, a story, a passage quoted to read and an activity are not. An example goes on its rule's card.
- **It shows short examples of cards not to make** rather than adding rules. They name subjects no eval page has, and a blank in them is written in the card markup of the output contract ([ADR 0124](0124-send-a-fixed-output-contract-after-every-prompt-version-and-keep-a-reply-s-valid-cards.md)).
- **A mark is read by where it is.** In a statement the marked words are the item; in an example sentence they point to the rule.
- **What is left out is had by asking for more**, not by a question before the cards are made.
- **A prompt is scored on two sides**: the items recalled, and the cards not worth memorizing. It takes the served prompt's place when, over pages it was not tuned on, read twice by each and marked without the prompt's name, it
  - recalls at least 99% of the items the served prompt recalls, and loses no more items in both readings;
  - makes no more wrong cards;
  - makes under a third of the cards not worth memorizing;
  - recalls no fewer items on word lists and tables;
  - costs at most 1.5 times as much a photo.
- **A migration activates it on every plan**, adding a version and configurations and changing none, and holds the revert.
- This supersedes ADR 0311's decision on prompt v11. Its places not read stand.

## Consequences

- The scoring needs a person: which item a card asks for, and whether it is worth memorizing, is judged and not matched by terms. The eval's own scores stay for what terms can settle.
- A page that teaches only by examples, with no rule stated, gets one card for what the examples show, which the model has to work out.
- The model may still make a card of a passage printed for reading.

## Alternatives considered

- **Telling the model to choose what matters most.** Rejected: measured the same way, it left out facts the text states, in one reading and not in the other.
- **A check of the cards in a second call.** Rejected: it adds a call to every photo for what one prompt can ask.
- **Dropping blanks over example sentences in code.** Rejected: the parser cannot tell an example sentence from a statement.
- **Asking the user what to memorize first.** Rejected: it puts a question before every photo.

## Signs the decision was wrong

- Users ask for more on ordinary textbook pages and get facts the page states.
- Word lists or tables come back shorter than the page.
- Blanks over example sentences are reported again.
