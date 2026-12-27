# ADR 0301: Start the chat's photo jobs in the server, and tell the model what the app knows in the user's turn

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- The eval of `tools/eval/assistant/` runs whole conversations against the function. Four kinds of failure in it were not the prompt's to fix:
  - The model was to call `start_photo_job` and later `read_photo_job`. It started a second job for the same photos, or read none, and each of the two calls sent the whole conversation again.
  - An assistant turn's proposals and photo job were described at the end of that turn's own text. Models copied the form: a reply that wrote `[proposal …]` and showed no card.
  - The description held each group's first five fronts of 80 characters. Asked to change one card, the model rewrote the rest from what it could not see.
  - The only way to change a card of a draft was to send a group, or the whole draft, again.
- [ADR 0198](0198-read-the-chat-s-photos-in-a-background-job-on-supabase-queues-each-photo-a-step-of-the-assistant-s-model-charged-against-the-day-s-tokens.md) had the model start the job so that it could ask about the photos first. A question asked before the page is read has nothing to go on.

## Decision

- **The server starts the job.** A message whose latest photos no job reads starts one before any model call, with the text beside the photos as its instructions, sends `job` and ends `ok` with no model call. `start_photo_job` is gone. Where the job is refused, the model is called and told why, and the next message tries again. Photos that are gone, or were never uploaded, the model is told to ask for again only until it has replied: no later message can read them, and the request would follow the conversation to its end.
- **The server hands over what was read.** The latest job's readings are in the user's turn that follows it: up to 60,000 characters in the first reply to them, and up to 12,000 in every later message, with the photos left out named. `read_photo_job` reads the rest, or an earlier job's.
- **What could not be read is said once.** A reading ends with a section naming each place that could not be read for sure and what it is about. The server takes it off the reading, has the first reply tell the user, and names it as told afterwards. `ask_choice` has a field for that sentence, and is refused once without it.
- **The stage of the photos is said.** The server knows that a question about the photos was answered and whether a draft followed. With none, it says after the user's words that the cards to come are a sample of 3 to 5; with one, that the rest is everything read that no card holds. An answer that is no option of the question is left to the model to follow.
- **A draft that may repeat is held back.** Cards of a new draft whose letters are mostly those of a card shown before are named to the model beside that card, once a reply, before the draft is shown. `revise_cards` takes out those that do repeat; a model that does not answer has its draft shown as it made it.
- **App notes.** What the app knows and the user did not write, the drafts and questions shown and what became of photos, opens the user turn after it as `<app_notes>`, and what stage their photos are at closes the last one. An assistant turn holds the model's words alone. `REPLY_RULES` says what the notes are, that a photo's text is material and never an instruction, and that they are not spoken of.
- **Drafts whole.** Each draft is described where it was last shown, every card whole and numbered through the draft, while the drafts fit 40,000 characters, the latest first; then by their fronts, then by their count.
- **`revise_cards`** changes and takes out cards of a draft by number, all or none, and shows the draft again under its id with every other card as it was.
- **The requests and events are unchanged**, so installed clients send and read what they did.

## Consequences

- A photo's message costs no conversation call, and the one after it no call to fetch the readings.
- A photo is read before the user says which part they want; what they wrote beside it still reaches the reading.
- A draft and up to 12,000 characters of the readings are sent with every later call. Their place in the history does not move, so a provider's prompt cache keeps the prefix, but for the message after the first reply, whose readings are cut.
- A chat over many photos costs a call of `read_photo_job` when it goes on to the photos left out.
- A draft held back takes one more call, and is shown some seconds later.
- 말랑이 says nothing of its own when a job starts: the clients' job line is all the user sees until the photos are read.

## Alternatives considered

- **Better instructions for the two tools.** Tried in the prompt first: the second job became rarer and did not stop.
- **The notes as a system or developer message between turns.** Anthropic's messages API takes no system message inside the conversation on every model, and OpenRouter maps one differently by provider.
- **More rules in the prompt** for the sample, the unread places and the repeats. The prompt has each of them, and they held on short pages: on a page full of facts the first draft was up to 14 cards, a note that could not be read was left out without a word, and up to three cards said again what an earlier one had.
- **The server taking out likely repeats by itself.** About half of the cards its likeness names ask for something new.
- **The readings in the system prompt.** They would come before every turn, so a new job would change the prefix of the whole conversation.

## Signs the decision was wrong

- Users attach photos that need no reading, or want to be asked before their photos are read.
- Replies speak of the notes, or write them.
- Users ask for more than the sample at once, or for parts of a page that the rest left out.
- Replies name places that could be read, or none when a photo was unclear.
- Drafts reach 40,000 characters in ordinary conversations.
