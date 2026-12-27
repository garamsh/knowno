/**
 * The refining eval (ADR 0310): sets of cards refined through the `assistant` function's own handler,
 * with its prompt, tool and checks, Supabase in memory and the model behind OpenRouter. From the
 * repository root:
 *
 *   deno run --allow-read --allow-write=<out>,<ledger> --allow-net=openrouter.ai \
 *     tools/eval/assistant/refine.ts --out <dir> --ledger <file> --cap <usd> --key-file <file> \
 *     --candidates luna,haiku [--set tune|final] [--cases <id>,<id>] \
 *     [--times <n>] [--lanes <n>] [--krw <won a dollar>] [--fake]
 *
 * It writes `<out>/refine.json` and `<out>/refine.md`, a table by what was asked and the cards before
 * and after with each check, and each call's answer into `<out>/answers.jsonl` as it ends. The cases
 * of the set `final` are not looked at while the prompt is changed; `--times` runs each case so often.
 * Its candidates, ledger and cap are those of `run.ts`. `--fake` answers every call here, unpaid.
 */

import { readCard } from "../../../supabase/functions/_shared/input.ts";
import { uuidV7 } from "../../../supabase/functions/_shared/cards.ts";
import { cardFormSkills } from "../../../supabase/functions/_shared/card_forms.ts";
import { createHandler } from "../../../supabase/functions/assistant/handler.ts";
import { type Check } from "./grade.ts";
import { type CallRecord, type Candidate, Provider } from "./provider.ts";
import {
  gradeRefinement,
  parseRefineCases,
  type RefineAnswer,
  type RefineCase,
  type StoredCard,
  wordsOf,
} from "./refine_grade.ts";
import { candidatesOf, inLanes, ledgerAt, options, won } from "./run.ts";
import type { Ledger } from "./spend.ts";
import { URL_BASE } from "./supabase.ts";

const HERE = new URL(".", import.meta.url).pathname;
const SET = "00000000-0000-4000-8000-0000000000e1";

const ids = {
  now: () => Date.now(),
  random: (bytes: number) => crypto.getRandomValues(new Uint8Array(bytes)),
};

/** The cards of [one] as a client has them stored. */
export function storedCards(one: RefineCase): StoredCard[] {
  return one.cards.map(({ blocks, photo }) => {
    const read = readCard({ blocks }, ids);
    if (typeof read === "string") throw new Error(`${one.id}: ${read}`);
    const image = {
      type: "image",
      v: 2,
      id: uuidV7(ids),
      payload: {
        media: uuidV7(ids),
        width: 800,
        height: 600,
        boxes: [],
        side: "front",
      },
    };
    return {
      id: uuidV7(ids),
      blocks: [...read.blocks, ...(photo === true ? [image] : [])],
    };
  });
}

/** Supabase as the route asks it, for a user whose set is open, serving [candidate]. */
function supabase(candidate: Candidate): typeof fetch {
  return (input) => {
    const path = String(input).slice(URL_BASE.length);
    const answer = () => {
      switch (path) {
        case "/auth/v1/user":
          return Response.json({ id: "00000000-0000-4000-8000-00000000000a" });
        case "/rest/v1/rpc/user_suspended":
          return Response.json(false);
        case "/rest/v1/rpc/begin_refinement":
          return Response.json([{
            verdict: "started",
            plan: "free",
            set_limit: 10,
            used: 0,
            message_id: 1,
            configuration_id: 1,
            provider: "openrouter",
            model: candidate.model,
            reasoning_effort: candidate.effort,
            token_budget: 200_000,
            tokens_used: 0,
          }]);
        case "/rest/v1/rpc/finish_refinement":
          return new Response(null, { status: 204 });
      }
      throw new Error(`the refining eval has no ${path}`);
    };
    return Promise.resolve(answer());
  };
}

export type RefineResult = {
  readonly candidate: string;
  readonly id: string;
  readonly kind: RefineCase["ask"]["kind"];
  readonly title: string;
  readonly checks: readonly Check[];
  readonly before: readonly StoredCard[];
  readonly answer: RefineAnswer;
  readonly calls: readonly CallRecord[];
  readonly usd: number;
  readonly ms: number;
  /** Whether the cap ended it, so it is not a result of the model's. */
  readonly stopped: boolean;
};

/** Refines the cards of [one] with [candidate], and grades the answer. */
export async function playRefinement(
  one: RefineCase,
  candidate: Candidate,
  key: string,
  ledger: Ledger,
  send: typeof fetch,
  photo: (path: string) => string,
): Promise<RefineResult> {
  const now = () => performance.timeOrigin + performance.now();
  const provider = new Provider(
    candidate,
    ledger,
    `${candidate.label}/refine/${one.id}`,
    (address) => address,
    send,
    now,
  );
  const stored = supabase(candidate);
  const handle = createHandler({
    config: {
      kind: "configured",
      supabaseUrl: URL_BASE,
      anonKey: "anon",
      serviceRoleKey: "service",
    },
    fetch: (input, init) =>
      String(input).startsWith(URL_BASE)
        ? stored(input, init)
        : provider.fetch(input, init),
    log: () => {},
    keys: { get: () => Promise.resolve(key), forget: () => {} },
    skills: cardFormSkills(now),
    background: () => {},
    wait: () => Promise.resolve(),
    keepAliveMs: 60_000,
    now,
    random: ids.random,
    resolve: () => Promise.resolve([]),
    timeout: (ms) => AbortSignal.timeout(ms),
  });
  const before = storedCards(one);
  const { material } = one;
  const started = now();
  const response = await handle(
    new Request(`${URL_BASE}/assistant/refine`, {
      method: "POST",
      headers: { Authorization: "Bearer learner" },
      body: JSON.stringify({
        set_ids: [SET],
        cards: before,
        ask: one.ask,
        ...(material === undefined ? {} : {
          material: material.kind === "text"
            ? material
            : { kind: "photo", image: photo(material.path) },
        }),
      }),
    }),
  );
  const ms = Math.round(now() - started);
  const body = await response.json();
  await provider.settled();
  const answer: RefineAnswer = {
    changed: [],
    added: [],
    removed: [],
    not_done: [],
    ...body,
    status: response.status,
    error: body.error ?? null,
  };
  return {
    candidate: candidate.label,
    id: one.id,
    kind: one.ask.kind,
    title: one.title,
    checks: gradeRefinement(one, before, answer),
    before,
    answer,
    calls: provider.calls,
    usd: provider.calls.reduce(
      (sum, call) => sum + (call.reportedUsd ?? call.computedUsd),
      0,
    ),
    ms,
    stopped: provider.stopped,
  };
}

/** [results] as a person reads them: a line a candidate, then each case with what it changed. */
export function report(results: readonly RefineResult[], krw: number): string {
  const lines = ["# 카드 고치기 평가", ""];
  for (const label of new Set(results.map(({ candidate }) => candidate))) {
    const list = results.filter(({ candidate }) => candidate === label);
    const right = list.filter(({ checks }) => checks.every(({ ok }) => ok));
    const calls = list.reduce((sum, one) => sum + one.calls.length, 0);
    const usd = list.reduce((sum, one) => sum + one.usd, 0);
    lines.push(
      `- ${label}: ${right.length}/${list.length}문제, ${calls}번, ${
        won(usd, krw)
      }, 가장 오래 걸린 것 ${
        (Math.max(...list.map(({ ms }) => ms)) / 1000).toFixed(1)
      }초`,
    );
  }
  lines.push(
    "",
    "| 모델 | 부탁 | 맞은 문제 | 맞은 확인 | 비용 | 가장 오래 걸린 것 |",
    "|---|---|---|---|---|---|",
  );
  const groups = Map.groupBy(
    results,
    ({ candidate, kind }) => `${candidate} | ${kind}`,
  );
  for (const [name, list] of groups) {
    const checks = list.flatMap((one) => one.checks);
    lines.push(
      `| ${name} | ${
        list.filter((one) => one.checks.every(({ ok }) => ok)).length
      }/${list.length} | ${
        checks.filter(({ ok }) => ok).length
      }/${checks.length} | ${
        won(list.reduce((sum, one) => sum + one.usd, 0), krw)
      } | ${(Math.max(...list.map(({ ms }) => ms)) / 1000).toFixed(1)}초 |`,
    );
  }
  for (
    const { candidate, title, id, checks, before, answer, ...one } of results
  ) {
    lines.push(
      "",
      `## ${candidate} ${id} ${title}`,
      "",
      `${one.calls.length}번, ${won(one.usd, krw)}, ${
        (one.ms / 1000).toFixed(1)
      }초${one.stopped ? ", 상한에 닿아 끝내지 못함" : ""}`,
      ...checks.filter(({ ok }) => !ok).map(({ name, detail }) =>
        `- X ${name}${detail === "" ? "" : ` (${detail})`}`
      ),
    );
    for (const card of before) {
      const after = answer.changed.find((changed) => changed.id === card.id);
      if (after !== undefined) {
        lines.push(`- ${wordsOf(card)} → ${wordsOf(after)}`);
      } else if (answer.removed.includes(card.id)) {
        lines.push(`- 뺌: ${wordsOf(card)}`);
      }
    }
    lines.push(...answer.added.map((card) => `- 더함: ${wordsOf(card)}`));
  }
  return lines.join("\n") + "\n";
}

/** [send] with each answer appended to the file at [path] before it is read, so none paid for is lost. */
function written(send: typeof fetch, path: string, id: string): typeof fetch {
  return async (input, init) => {
    const response = await send(input, init);
    const answer = await response.text();
    Deno.writeTextFileSync(
      path,
      JSON.stringify({ id, status: response.status, answer }) + "\n",
      { append: true },
    );
    return new Response(answer, response);
  };
}

/** A model that changes nothing, to run the eval end to end unpaid. */
export const fakeRefiner: typeof fetch = (_input, init) => {
  const { tools } = JSON.parse(String(init?.body));
  const response = {
    output: [{
      type: "function_call",
      call_id: "call_1",
      name: tools[0].name,
      arguments: JSON.stringify(
        "add" in tools[0].parameters.properties ? { add: [] } : { cards: [] },
      ),
    }],
    usage: { input_tokens: 2_000, output_tokens: 20, cost: 0.00021 },
  };
  return Promise.resolve(
    new Response(
      `data: ${
        JSON.stringify({ type: "response.completed", response })
      }\n\ndata: [DONE]\n\n`,
      { headers: { "Content-Type": "text/event-stream" } },
    ),
  );
};

export async function main(args: readonly string[]): Promise<void> {
  const given = options(args);
  const need = (name: string) => {
    const value = given.get(name);
    if (value === undefined || value === "") {
      throw new Error(`${name} is needed`);
    }
    return value;
  };
  const out = need("--out");
  const capUsd = Number(need("--cap"));
  if (!(capUsd > 0)) throw new Error("--cap is a number of dollars");
  const krw = Number(given.get("--krw") ?? 1450);
  const fake = given.has("--fake");
  const wanted = given.get("--cases")?.split(",");
  const set = given.get("--set");
  if (![undefined, "tune", "final"].includes(set)) {
    throw new Error("--set is tune or final");
  }
  const times = Number(given.get("--times") ?? 1);
  const cases = parseRefineCases(
    Deno.readTextFileSync(`${HERE}refine_cases.json`),
  ).filter(({ id, final }) =>
    wanted?.includes(id) ??
      (set === undefined || (final === true) === (set === "final"))
  );
  if (cases.length === 0) throw new Error("no case is chosen");
  const candidates = await candidatesOf(need("--candidates"), fake);
  const key = fake ? "fake" : Deno.readTextFileSync(need("--key-file")).trim();
  const ledger = ledgerAt(need("--ledger"), capUsd);
  const before = ledger.spentUsd;
  Deno.mkdirSync(out, { recursive: true });
  const results = await inLanes(
    Array.from({ length: times }).flatMap(() =>
      candidates.flatMap((candidate) =>
        cases.map((one) => ({ one, candidate }))
      )
    ),
    Number(given.get("--lanes") ?? 4),
    ({ one, candidate }) =>
      playRefinement(
        one,
        candidate,
        key,
        ledger,
        fake ? fakeRefiner : written(fetch, `${out}/answers.jsonl`, one.id),
        (path) => Deno.readFileSync(HERE + path).toBase64(),
      ),
  );
  Deno.writeTextFileSync(
    `${out}/refine.json`,
    JSON.stringify(results, null, 1),
  );
  const text = report(results, krw);
  Deno.writeTextFileSync(`${out}/refine.md`, text);
  console.log(text);
  console.log(
    `이번에 $${(ledger.spentUsd - before).toFixed(4)}, 모두 $${
      ledger.spentUsd.toFixed(4)
    } / $${capUsd}`,
  );
}

if (import.meta.main) await main(Deno.args);
