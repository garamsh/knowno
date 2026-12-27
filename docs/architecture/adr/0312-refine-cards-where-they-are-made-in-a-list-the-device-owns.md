# ADR 0312: Refine cards where they are made, in a list the device owns

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- Cards made from a photo wait in a list before they are saved. The user could edit one by hand, and no more: a set of cards that were all too long was edited one at a time, or made again.
- The assistant's function takes cards with a wish and answers which changed, were added or are to go. It stores nothing.
- An answer takes up to a minute and a half. The list stays open to the user, and to the photos still being read, in that time.
- The device kept a job's photos and the cards read off them, not what the user had done to the list since, so a closed app lost every edit.
- Several photos were read together, and the cards of the first stood hidden until the last was read. A card printed on two of them stood twice.
- Rejected:
  - Waiting for every photo before the list opens. One slow or failed photo then holds the cards of all the others.
  - Listing photos in the order their reading ends. The cards of a book's pages would stand out of order.
  - Refining in a chat. The cards talked about are then in one place and the talk in another.
  - Locking the list until the answer comes. A user who sees a mistake would wait a minute to correct it.
  - Letting the answer win over an edit made meanwhile. The user's own words would go without a trace.
  - Deleting the cards the user asked to take out. A card taken out by mistake could not be put back once the undo is gone.
  - Keeping the undo across a closed app. It would keep a second list beside the first for the moment after one tap.
  - Placing the client in `photo_import` or in `deck`. A note's cards are refined too, and neither reading photos nor storing cards is what it is about.

## Decision

- Cards are refined in the list they were made in. The device holds the list, and the answer is put into it.
- Each photo's cards join the list as soon as it is read, in the photo's place among those picked. The user may read and edit them while the others are read; refining and saving wait for the last.
- Stopping sends no more photos. Those sent are counted already, so they are read to their end and their cards join the list.
- A card another photo gave with the same front and the same answer, as the photos gave them, stands once and is both photos'. With another answer it is a card of its own.
- A card is left out where it stands and put back there. The list has no checks.
- A row whose card was refined, or was edited as a card, stands as its 칸 say, whatever form its section takes.
- A card changed since it was sent keeps what the user made of it, and what came back for it is left aside and counted.
- A split card's further cards stand right after it, in their order. Cards made of a photo stand at the end of that photo's rows.
- A card to take out is left out where it stands.
- One refinement runs at a time. What one request cannot hold goes in the next, and a failure keeps what came before it.
- The last refinement that changed the list can be taken back until the next one does. Taking it back restores the cards it touched and leaves every other change, and what the user included or left out since, as it is.
- The device keeps the list with every change the user makes to it. It does not keep the undo.
- `app/lib/refinement/` is a domain of its own. Its responsibility is asking for cards to be refined, and reading what comes back.

## Consequences

- A refined row no longer follows its section's form: turning the section leaves it as it is.
- A job kept by an earlier build names no account, so it is no one's and is forgotten, its cards with it.
- The state the device writes at each change grows with the list.

## Signs the decision was wrong

- Users wait for an answer without touching the list, and an overtaken card never occurs.
- Users ask for the undo after opening the app again.
