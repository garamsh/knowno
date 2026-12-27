# ADR 0298: Let an assistant configuration name another model to read the chat's photos

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- A photo job reads each photo with the provider, model and effort of the configuration its conversation runs on ([ADR 0198](0198-read-the-chat-s-photos-in-a-background-job-on-supabase-queues-each-photo-a-step-of-the-assistant-s-model-charged-against-the-day-s-tokens.md)).
- Reading a page and talking with a learner are different work. In the eval of `tools/eval/assistant/`, the model that followed the conversation's instructions best was not the one that read photos best, and one setting could not name both.

## Decision

- **Three settings.** `private.assistant_configurations` holds `reading_provider`, `reading_model` and `reading_effort`, all null or all set, held to the same checks as the conversation's three. Null means the conversation's model reads the photos.
- **Every configuration that exists keeps null**, so no plan's model changes with the migration or the bundle.
- **One place resolves it.** `next_assistant_job_step` answers each photo with the reading model, or the conversation's where none is named; the worker calls what it is given.
- **A key is needed for both.** No job starts, and no draft is applied, while the reading model's provider has no key.
- **Saving.** The draft route takes an optional `reading`, checks it by a call of its own, and a save that names none keeps the draft's or else the active configuration's, as a prompt version is kept.

## Consequences

- The admin area shows and saves the conversation's model alone. Until its screen shows the reading model, one set through the route stays in force through a save made on that screen, unseen there.
- Going back to one model is naming the conversation's model as the reading model too, or the migration's revert; a save cannot clear the three.

## Alternatives considered

- **A configuration of its own for reading, with its own labels and draft.** The two could then be applied apart. Rejected: a job and its conversation would run on settings nobody tested together, and the append-only table, labels and activation would be built twice.
- **The photo configuration of `extract-cards`.** It exists for each plan, but its prompt and answer are a list of cards, and changing it would change 사진으로 만들기 at the same time.

## Signs the decision was wrong

- Every plan names the same model twice for months.
- An admin applies a draft without knowing that it reads photos with another model.
