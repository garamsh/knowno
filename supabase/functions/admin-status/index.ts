/** The admin-status Edge Function: asks the model provider how it and its stored key stand (ADR 0296). */

import { readConfig } from "./config.ts";
import { createHandler } from "./handler.ts";

Deno.serve(createHandler({
  config: readConfig((name) => Deno.env.get(name)),
  fetch,
  now: () => Date.now(),
  log: (entry) => console.log(JSON.stringify(entry)),
}));
