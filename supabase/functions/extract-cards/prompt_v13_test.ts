// Prompt v13 (ADR 0363) asks for what the material teaches and leaves out what only illustrates it.
import assert from "node:assert/strict";
import { SYSTEM_PROMPT as V11 } from "./prompt_v11.ts";
import { PROMPT_VERSION, SYSTEM_PROMPT } from "./prompt_v13.ts";

/** The store's limit on a version's text (`20261019210000_prompts.sql`). */
const STORE_MAX_CHARS = 20000;

Deno.test("prompt v13 leaves out what v11 asked for that made a card of everything seen", () => {
  assert.equal(PROMPT_VERSION, "v13");
  for (
    const phrase of [
      "Never a sample of them",
      "so it is always on a card",
      "add a card for each that none asks for",
    ]
  ) {
    assert.ok(!SYSTEM_PROMPT.includes(phrase), phrase);
    assert.ok(V11.includes(phrase), `control: v11 says ${phrase}`);
  }
});

Deno.test("prompt v13 keeps every statement, word and cell an item and no example one", () => {
  for (
    const phrase of [
      "each statement it makes about its subject is an item",
      "every entry and every cell is an item, however many there are",
      "An example sentence, a sample case, a story, a passage quoted to read",
      "a marked word only shows where the rule is at work",
      "Never guess what you cannot read for sure.",
    ]
  ) {
    assert.ok(SYSTEM_PROMPT.includes(phrase), phrase);
  }
});

Deno.test("prompt v13 fits the prompt store, so an admin can save it as a version", () => {
  assert.ok([...SYSTEM_PROMPT].length <= STORE_MAX_CHARS);
});
