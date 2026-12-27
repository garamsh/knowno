# ADR 0284: Keep FSRS-7 card memories in new tables, and each account's scheduling model over time on the server

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- The service moves from FSRS-6 to FSRS-7 (ADR 0282), one account at a time, and an account may be moved back.
- Installed builds keep writing `card_states` as FSRS-6 states and merge what they read there as their own. An FSRS-7 state has one more number and a lower least stability than that table allows.
- Every answer is kept in `reviews`, so what a card's scheduler holds about it can be computed again from them.

## Decision

- **A card's memory is in a new table, `card_memories`, which installed builds neither read nor write.** A row names the model that computed it and how many answers it covers. `card_states` is left as it is.
- **A memory is derived data.** It follows from the card's answers and its account's models over time alone: the memory is computed with the model in force now over every answer, and the due time is what the model in force at the last answer gave. Clients compute and write it; the server computes none.
- **An account's model is kept with the time it holds from, in `schedule_models`, one row a change, written by the server alone.** An account without a row runs FSRS-7. Every account there is when the table is made is held on FSRS-6.
- **The server says which memories are behind their answers,** a page at a time in card id order, and a caller reads on from the last card it got.
- **The assistant's study record reads each card from whichever of the two tables holds the later answer.**

## Consequences

- The change only adds: installed builds sync as before, and need no minimum version.
- Moving an account back is one row on the server, with no release. Due times already set stay, so no day fills up at a switch.
- Two tables hold card state while installed builds are in use, and whoever reads one card's state has to know both.
- A client that writes a memory computes it from all the card's answers, and the server cannot check the numbers.
- A memory written by a client that had not seen the latest answer stays behind until a later rebuild.

## Signs the decision was wrong

- Cards are listed as behind after the client has stored their memories.
- A switch changes due times of cards not answered since.
- The web's rebuild before a read is slow enough to be seen.
- The assistant's counts differ from the screen's for an account that uses one build alone.

## Alternatives rejected

- **A model column on `card_states`.** An installed build does not know the column and mixes the two models' numbers.
- **Refusing installed builds' writes, or a minimum app version.** Builds already out stop syncing, or carry no code that heeds the version.
- **One current model per account, with no time.** A rebuild could not tell which model set a due time, so a switch would move dates, and many cards would come due on one day.
- **Computing memories in the database.** It needs the engine a second time, in another language.
