# ADR 0305: Charge an input token read from the prompt cache as a tenth of one

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- [ADR 0195](0195-meter-the-assistant-by-a-daily-token-budget-per-plan-charged-when-a-message-ends-shorten-a-resent-reply-and-save-a-draft-after-a-check-call.md) charges a message its input and output tokens as reported. Every call of a message sends the whole conversation again, so most of what it counts is sent for the second time or more.
- The providers read that part from a prompt cache at a tenth of the input price: OpenRouter lists GPT-6 Luna and Claude Haiku 5.5 at 0.01 USD a million tokens read from the cache against 0.10 USD sent new (read 2026-12-27).
- In the eval of `tools/eval/assistant/`, over 80% of the input was read from the cache. A chat over ten photos reached Free's 200,000 tokens in about four messages, most of them tokens that cost a tenth.
- A message and a photo read each record the tokens read from the cache (#1028).

## Decision

- **The day's charge counts a token read from the cache as a tenth.** A message, and a photo read, is charged its input and output tokens less nine tenths, rounded down, of its input tokens read from the cache.
- **One function does it**, `private.assistant_tokens_today`, which the start of a message, the start of a photo job, each photo and `assistant_allowance` read, so the check and what a client shows count alike.
- **Nothing else of ADR 0195 moves**: the budgets, the day in Asia/Seoul, the charge at the end, output and new input counted whole, and no weighting by a model's price.

## Consequences

- A long chat costs the day about what it costs the service, and the same budget holds more of it.
- The tokens used that a client shows may be fewer than the input and output tokens its last event names.
- A provider that reports no cache tokens is charged as before. So is a photo the sweep charges by estimate.
- The tenth is a number in the function. A model whose cached input costs another share is counted a tenth all the same.

## Alternatives considered

- **Raising the budgets.** It would let a user of short chats, whose tokens are mostly new, spend the raise at the full price.
- **Not counting cached tokens.** They are paid for, and a chat of many calls would then cost the service without an end.
- **Weighting every token by its price.** ADR 0195 set it aside, for the budget would no longer read as tokens. A tenth for cached input is the same on the models served, so it needs no price list.

## Signs the decision was wrong

- A served model's cached input costs far from a tenth of its new input.
- A plan's spend grows while the tokens charged do not.
