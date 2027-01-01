# ADR 0373: Call the MCP server 알아몰라 where a user reads it, mark a change destructive, and refuse 무료 without offering a plan

> Status: accepted
> Date: 2027-01-01

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- [ADR 0134](0134-name-the-app-knowno-serve-it-at-knowno-app-identify-it-as-app-knowno-and-reach-the-backend-at-api-knowno-app.md) named the MCP server `knowno` in its `resource_name`, `serverInfo` and instructions.
- [ADR 0149](0149-edit-and-delete-cards-and-decks-through-mcp-as-the-clients-do-each-block-keeping-its-id.md) marked `update_cards` and `update_deck` not destructive.
- [ADR 0241](0241-set-a-paid-plan-from-revenuecat-s-current-entitlements-keep-store-grants-beside-admin-grants-and-refuse-mcp-to-free.md) refused a 무료 user with a sentence naming 플러스.
- The first three are changed to follow the AI services' guidance.
- [ADR 0197](0197-make-the-card-forms-versioned-skills-an-index-the-assistant-always-sees-and-a-guide-per-form-it-loads-shared-with-mcp-and-hold-each-proposal-group-to-one-form.md) served the card forms to MCP as resources alone. An AI app's permission prompt for a resource read can show an identifier and an address, which do not tell a user what is read, where a tool shows its title.
- The tools speak of decks and cards, and a model speaking Korean translates deck on its own, into a word the app does not use: the app says 노트.

## Decision

- `serverInfo`'s `title` and the protected resource metadata's `resource_name` are `알아몰라`, and the instructions and tool descriptions call the app `알아몰라`. `serverInfo`'s `name` stays `knowno`, and so do the `knowno://` resource addresses, which machines read.
- `update_cards` and `update_deck` carry `destructiveHint: true`, since each overwrites what was there. The other tools' annotations are unchanged.
- A 무료 user is refused with "AI 연결은 지금 요금제에서 쓸 수 없어요.", which offers no plan. Who is refused, and how, is unchanged.
- A read-only tool, `read_card_guide`, titled "카드 만드는 법 보기", answers the card-forms index, or a form's guide when given one of the fixed forms. The instructions and tool descriptions point at it. The resources stay, for clients already connected.
- The instructions have a model speaking Korean call a deck 노트 and a card 카드. Tool and argument names, such as `deck_id`, stay, since connected clients use them.

## Consequences

- An AI app may ask the user before a change, as it may before a deletion.
- `mcp` lists ten tools. Its card guide and its resources answer from the same rows.
- A refused user is not told by the server where a plan is started; the clients' own settings and consent screens are unchanged.
- `list_decks`'s description, which the assistant's model also reads, calls the app `알아몰라`.

## Signs the decision was wrong

- An AI app asks for confirmation so often that changing cards through it is unusable.
- A 무료 user reports not knowing why the connection was refused.
