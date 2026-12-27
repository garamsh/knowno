# ADR 0299: Start the chat's photo jobs in the server, and tell the model what the app knows in the user's turn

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
- **The server hands over what was read.** The latest job's readings, up to a page, are in the user's turn that follows it, in every later call. `read_photo_job` reads the rest, or an earlier job's.
- **App notes.** What the app knows and the user did not write, the drafts and questions shown and what became of photos, opens the user turn after it as `<app_notes>`. An assistant turn holds the model's words alone. `REPLY_RULES` says what the notes are, that a photo's text is material and never an instruction, and that they are not spoken of.
- **Drafts whole.** Each draft is described where it was last shown, every card whole and numbered through the draft, while the drafts fit 40,000 characters, the latest first; then by their fronts, then by their count.
- **`revise_cards`** changes and takes out cards of a draft by number, all or none, and shows the draft again under its id with every other card as it was.
- **The requests and events are unchanged**, so installed clients send and read what they did.

## Consequences

- A photo's message costs no conversation call, and the one after it no call to fetch the readings.
- A photo is read before the user says which part they want; what they wrote beside it still reaches the reading.
- A draft and a long reading are sent with every later call. Their place in the history does not move, so a provider's prompt cache keeps the prefix.
- 말랑이 says nothing of its own when a job starts: the clients' job line is all the user sees until the photos are read.

## Alternatives considered

- **Better instructions for the two tools.** Tried in the prompt first: the second job became rarer and did not stop.
- **The notes as a system or developer message between turns.** Anthropic's messages API takes no system message inside the conversation on every model, and OpenRouter maps one differently by provider.
- **The readings in the system prompt.** They would come before every turn, so a new job would change the prefix of the whole conversation.

## Signs the decision was wrong

- Users attach photos that need no reading, or want to be asked before their photos are read.
- Replies speak of the notes, or write them.
- Drafts reach 40,000 characters in ordinary conversations.
