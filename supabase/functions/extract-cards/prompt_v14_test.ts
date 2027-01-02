// Prompt v14 (ADR 0363) is prompt v11 with no card for what only illustrates the material.
import assert from "node:assert/strict";
import { SYSTEM_PROMPT as V11 } from "./prompt_v11.ts";
import { PROMPT_VERSION, SYSTEM_PROMPT } from "./prompt_v14.ts";

/** The store's limit on a version's text (`20261019210000_prompts.sql`). */
const STORE_MAX_CHARS = 20000;

Deno.test("prompt v14 keeps every line of v11 but the three it changes", () => {
  assert.equal(PROMPT_VERSION, "v14");
  const kept = new Set(SYSTEM_PROMPT.split("\n"));
  const changed = V11.split("\n").filter((line) => !kept.has(line));
  assert.deepEqual(changed.map((line) => line.slice(0, 40)), [
    "- What the learner wrote on the material",
    "- Answer the cards of all the items at o",
    "- Each item is asked for by exactly one ",
  ]);
});

Deno.test("prompt v14 asks for no example and for every fact, the ones beside a blank too", () => {
  for (
    const phrase of [
      "An example sentence, a story told beside the lesson, a passage quoted to read",
      "Every fact the material itself states still has its card, the small ones too.",
      "A mark on a word inside an example sentence is the one exception",
      "no word of a list and no cell of a table is left out",
      "in its front, beside a blank, in its topic",
    ]
  ) {
    assert.ok(SYSTEM_PROMPT.includes(phrase), phrase);
    assert.ok(!V11.includes(phrase), `control: v11 does not say ${phrase}`);
  }
});

Deno.test("prompt v14 fits the prompt store, so an admin can save it as a version", () => {
  assert.ok([...SYSTEM_PROMPT].length <= STORE_MAX_CHARS);
});
