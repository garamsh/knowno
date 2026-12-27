// Prompt v11 (ADR 0311) asks for every item of any material at once, one thing a card.
import assert from "node:assert/strict";
import { SYSTEM_PROMPT as V9 } from "./prompt_v9.ts";
import { PROMPT_VERSION, SYSTEM_PROMPT } from "./prompt_v11.ts";

/** The store's limit on a version's text (`20261019210000_prompts.sql`). */
const STORE_MAX_CHARS = 20000;

const states = (phrases: readonly string[]) => {
  for (const phrase of phrases) {
    assert.ok(SYSTEM_PROMPT.includes(phrase), phrase);
  }
};

Deno.test("prompt v11 asks for the cards of every item at once and checks the items against the cards", () => {
  assert.equal(PROMPT_VERSION, "v11");
  states([
    "Answer the cards of all the items at once: first those of what the learner wrote",
    "Never a sample of them",
    "go through the items once more against the cards",
  ]);
});

Deno.test("prompt v11 counts what the learner wrote as items and what only stands on a card as not asked for", () => {
  states([
    "What the learner wrote on the material is items too, each by itself",
    "An item that only stands on a card, in its front, its topic, its examples or a blank's hint, is not asked for yet",
  ]);
});

Deno.test("prompt v11 has a card ask for one thing and say only what the material says", () => {
  states([
    "A card asks for one thing, and its answer is that thing alone.",
    "Every fact, meaning, label, pronunciation and example on a card is one the material gives.",
    "Never guess what you cannot read for sure.",
  ]);
});

Deno.test("prompt v11 names no subject's own terms, so it fits any material", () => {
  const korean = /[가-힣]/;
  assert.doesNotMatch(SYSTEM_PROMPT, korean);
  assert.match(V9, korean, "control: v9 gives examples of its pages");
});

Deno.test("prompt v11 leaves the output's form to the output contract", () => {
  const fields = /"(kind|front|cloze|senses|unread)"|JSON|___/;
  assert.doesNotMatch(SYSTEM_PROMPT, fields);
  assert.match(V9, fields, "control: v9 states the fields");
});

Deno.test("prompt v11 fits the prompt store, so an admin can save it as a version", () => {
  assert.ok([...SYSTEM_PROMPT].length <= STORE_MAX_CHARS);
});
