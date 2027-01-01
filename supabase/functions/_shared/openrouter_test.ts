import assert from "node:assert/strict";

import { ADAPTERS as ASSISTANT } from "../assistant/providers.ts";
import { ADAPTERS as EXTRACT } from "../extract-cards/providers.ts";
import { CARD_LIST, type ModelId } from "../extract-cards/model.ts";
import { ask } from "../triage-reports/provider.ts";
import { noProviderForTerms, openRouterBody } from "./openrouter.ts";

const TERMS = { zdr: true, data_collection: "deny" };

Deno.test("the terms join the routing preferences a request already holds", () => {
  assert.deepEqual(
    openRouterBody({
      model: "a/b",
      provider: { require_parameters: true, zdr: false },
    }),
    { model: "a/b", provider: { require_parameters: true, ...TERMS } },
  );
  assert.deepEqual(openRouterBody({ model: "a/b" }), {
    model: "a/b",
    provider: TERMS,
  });
});

Deno.test("a photo's read states the terms and keeps its own preference", () => {
  const body = EXTRACT.openrouter.body({
    model: "a/b" as ModelId,
    instructions: "",
    image: { type: "image/jpeg", base64: "" },
    languages: {},
    form: CARD_LIST,
  }) as { provider: unknown };
  assert.deepEqual(body.provider, { require_parameters: true, ...TERMS });
});

Deno.test("an assistant call states the terms", () => {
  const body = ASSISTANT.openrouter.body({
    configuration: {
      id: 1,
      provider: "openrouter",
      model: "a/b",
      promptVersionId: 1,
      prompt: "",
      webSearch: true,
      maxSearches: 1,
      effort: "none",
    },
    system: "",
    messages: [],
    tools: [],
    resent: true,
  }) as { provider: unknown };
  assert.deepEqual(body.provider, TERMS);
});

Deno.test("a report's judgement states the terms", async () => {
  let sent: { provider?: unknown } = {};
  await ask({
    provider: "openrouter",
    model: "a/b",
    key: "k",
    instructions: "",
    user: "",
    timeoutMs: 1000,
    fetch: (_url, init) => {
      sent = JSON.parse(String(init?.body));
      return Promise.resolve(new Response("{}"));
    },
  });
  assert.deepEqual(sent.provider, TERMS);
});

/**
 * The only files that may name an OpenRouter address, each sending through `openRouterBody` as the
 * tests above show, or sending no model request. A new one gets such a test before its line here.
 */
const SENDERS = [
  "_shared/openrouter.ts",
  "admin-status/handler.ts",
  "assistant/providers.ts",
  "extract-cards/providers.ts",
  "triage-reports/provider.ts",
];

Deno.test("no other function names an OpenRouter address", async () => {
  const root = new URL("../", import.meta.url);
  const naming: string[] = [];
  const walk = async (dir: string) => {
    for await (const entry of Deno.readDir(new URL(dir, root))) {
      const path = `${dir}${entry.name}`;
      if (entry.isDirectory) await walk(`${path}/`);
      else if (path.endsWith(".ts") && !path.endsWith("_test.ts")) {
        const source = await Deno.readTextFile(new URL(path, root));
        if (/openrouter\.ai\/api|OPENROUTER_\w*URL/.test(source)) {
          naming.push(path);
        }
      }
    }
  };
  await walk("");
  assert.deepEqual(naming.sort(), SENDERS);
});

Deno.test("an unmet term is told from a model that does not exist", () => {
  const refusal = (message: string) => ({ error: { code: 404, message } });
  const unmet = refusal(
    "No endpoints found matching your data policy (Zero data retention).",
  );
  assert.equal(noProviderForTerms(404, unmet), true);
  assert.equal(
    noProviderForTerms(
      503,
      refusal("No provider meets your routing requirements"),
    ),
    true,
  );
  assert.equal(
    noProviderForTerms(404, refusal("No endpoints found for a/b.")),
    false,
  );
  assert.equal(noProviderForTerms(400, unmet), false);
  assert.equal(noProviderForTerms(404, null), false);
});
