# Refinement

The `refinement` domain: cards sent to the assistant function with a wish, such as making them easier, and what comes back changed, added and left out. It is the app side of `POST /functions/v1/assistant/refine`.

## Current decisions

### Surface and location

- The domain lives in `app/lib/refinement/`; its public surface is `app/lib/refinement/refinement.dart`, with internals under `app/lib/refinement/src/` ([ADR 0002](adr/0002-domain-public-surface-and-shared-database.md)). It is a domain of its own, since a new import's cards and a note's are refined alike and neither holds the other ([ADR 0312](adr/0312-refine-cards-where-they-are-made-in-a-list-the-device-owns.md)).
- The surface exports:
  - `RefineAsk` and its cases: `MakeEasier`, `MakeShorter`, `SplitUp`, `InWords`, the user's own line, and `MakeMore`, the one that holds a `RefineMaterial`, a `TextMaterial` or a `PhotoMaterial`;
  - `Refinement`, what came back, each card named by its place among those sent, with `RefineUse`, how often the cards' sets were refined;
  - `RefineClient`, the seam to the function, `HttpRefineClient` and `refineUrl`; `RefineAllowance`, what the user may refine;
  - `RefineFailure` and its cases;
  - `refineBatches`, which divides cards into what one request may hold, and the limits a field is held to: `maxAskChars`, `maxMaterialChars` and `maxRefineSets`.
- It depends on `deck`'s surface for the 칸 of a card and their stored form ([`deck.md`](deck.md)), and on `media`'s for a media id. It holds no list and no undo: whoever sends cards puts the answer into its own.
- The composition site builds the client from the Supabase client, as it builds photo import's: the token from the current session at each request, and the allowance through `rpc('refinement_allowance')`.

### Request and answer

- A card is sent as its 칸 list, as a deck stores it (`free` v2), under a new id of the request alone. A set names the photo the cards were made of; a note's cards are sent with none.
- One request holds up to 100 cards and 20,000 characters; `refineBatches` keeps the cards of one item, such as a word made both ways, in one request. `MakeMore` sends every card at once, so that none is made twice, and what is too much is refused by the function, never cut by the app.
- An answer is waited for 100 seconds, longer than the function takes. `RefineTimedOut` may have been counted; a request the caller cancels answers nothing.
- The answer is read at the boundary. An id that was not sent, a card no deck would take, a changed card that lost a photo or a sound it had, and a removed one that had any, each make the whole answer a `RefineServiceFailed`.
- A null allowance, whether it could not be read or the function names none, is to be taken as not open.

### Failures

| Failure | When |
|---|---|
| `RefineOffline` | the request could not reach the service |
| `RefineTimedOut` | no answer in 100 seconds |
| `RefineSignInRequired` | `401`, or no session |
| `RefineSuspended`, `RefineNotOpen`, `RefineNeedsPlan` | `403` with `suspended`, `not_open`, `plan_required` |
| `RefineSetExpired` | `404` `set_not_found` |
| `RefineTooLarge` | `413`, with the part and its limit where the body names them |
| `NothingToRefine` | `422` `no_changes` |
| `RefineLimitReached`, `RefineRateLimited`, `RefineBusy` | `429` with `refine_limit` and its numbers, `rate_limited`, `busy` |
| `RefineModelFailed` | `502` `model_error` |
| `RefineUnavailable` | `503` |
| `RefineServiceFailed` | any other status or a body outside the contract |

### Tests

- `app/test/refinement/refine_client_test.dart` runs `HttpRefineClient` over `package:http`'s `MockClient`: the request of each ask, the answer by place, a photo lost and kept, every refusal, the wait's end and a cancel, the allowance, and the sizes of the requests.

## Rationale

- [ADR 0312](adr/0312-refine-cards-where-they-are-made-in-a-list-the-device-owns.md) records why cards are refined where they are made, why the device's list stands over an answer, and why the domain stands alone.

## Open questions

None.
