/**
 * The assistant eval: conversations a learner could have, run through the `assistant` function's own
 * handler (its prompt, tools, proposals, commit and photo worker) with Supabase in memory and the
 * model behind OpenRouter. From the repository root:
 *
 *   deno run --allow-read --allow-write=<out>,<ledger> --allow-net=openrouter.ai \
 *     tools/eval/assistant/run.ts --out <dir> --ledger <file> --cap <usd> --key-file <file> \
 *     --candidates haiku,luna --prompts v1,v5 [--cases <id>,<id> | --screen] [--more <cases.json>] \
 *     [--lanes <n>] [--krw <won a dollar>] [--fake]
 *
 * A run writes `<out>/results.json`, `<out>/summary.md` and a transcript per conversation. The ledger
 * holds every run's calls, and a call that could take it past the cap is not sent. The key is read
 * from its file and goes only into the request's header. `--fake` answers every call here, unpaid.
 */

import { cardFormSkills } from "../../../supabase/functions/_shared/card_forms.ts";
import { formOf } from "../../../supabase/functions/_shared/card_forms.ts";
import type { HandlerDeps } from "../../../supabase/functions/assistant/answer.ts";
import { createHandler } from "../../../supabase/functions/assistant/handler.ts";
import type { Proposal } from "../../../supabase/functions/assistant/tools.ts";
import { type Case, parseCases, type SeedCard } from "./cases.ts";
import { Chat, type Exchange } from "./chat.ts";
import { fakeOpenRouter, listed } from "./fake_openrouter.ts";
import { asks, cardsOf, cardText, type Check, grade } from "./grade.ts";
import { type CallRecord, type Candidate, Provider } from "./provider.ts";
import { Ledger } from "./spend.ts";
import { EvalSupabase, URL_BASE } from "./supabase.ts";

const HERE = new URL(".", import.meta.url).pathname;
const MIGRATIONS = `${HERE}../../../supabase/migrations`;

/** A candidate without its price, which is the one listed for the endpoint of [tag] at the run's start. */
type Unpriced = Omit<Candidate, "price" | "reader"> & {
  readonly tag: string;
  readonly reader?: Unpriced;
};

const HAIKU: Unpriced = {
  label: "haiku",
  model: "anthropic/claude-haiku-5.5",
  effort: "none",
  only: ["google-vertex"],
  tag: "google-vertex/global",
};
const LUNA: Unpriced = {
  label: "luna",
  model: "openai/gpt-6-luna",
  effort: "none",
  only: ["openai"],
  tag: "openai",
};

export const CANDIDATES: readonly Unpriced[] = [
  HAIKU,
  LUNA,
  { ...LUNA, label: "luna-low", effort: "low", reader: HAIKU },
  {
    ...LUNA,
    label: "luna-flex",
    tier: "flex",
    tag: "openai/flex",
    reader: HAIKU,
  },
  { ...LUNA, label: "luna-haiku", reader: HAIKU },
  {
    ...LUNA,
    label: "luna-terra",
    reader: {
      label: "terra",
      model: "openai/gpt-6.1-terra",
      effort: "none",
      only: ["openai"],
      tag: "openai",
    },
  },
  {
    ...LUNA,
    label: "luna-terra-flex",
    reader: {
      label: "terra-flex",
      model: "openai/gpt-6.1-terra",
      effort: "none",
      only: ["openai"],
      tier: "flex",
      tag: "openai/flex",
    },
  },
  {
    ...LUNA,
    label: "luna-flash",
    reader: {
      label: "flash",
      model: "google/gemini-3.8-flash",
      effort: "low",
      only: ["google-vertex"],
      tag: "google-vertex/global",
    },
  },
];

/** Exa's price a search in its default mode, from OpenRouter's web search guide, read 2026-12-27. */
const EXA_SEARCH_USD = 0.007;

/** [known] with the price its endpoint is listed at, and so its reader. */
async function priced(
  known: Unpriced,
  list: (model: string) => Promise<unknown>,
): Promise<Candidate> {
  const { tag, reader, ...candidate } = known;
  // deno-lint-ignore no-explicit-any
  const body = await list(candidate.model) as any;
  const pricing = body?.data?.endpoints?.find((one: { tag: string }) =>
    one.tag === tag
  )?.pricing;
  const usd = (name: string, fallback?: number) => {
    const value = Number(pricing?.[name] ?? fallback);
    if (!Number.isFinite(value)) {
      throw new Error(`${candidate.model} lists no ${name} at ${tag}`);
    }
    return value;
  };
  const input = usd("prompt");
  return {
    ...candidate,
    ...(reader === undefined ? {} : { reader: await priced(reader, list) }),
    price: {
      input,
      output: usd("completion"),
      cacheRead: usd("input_cache_read", input),
      cacheWrite: usd("input_cache_write", input),
      search: EXA_SEARCH_USD,
    },
  };
}

/** The assistant prompt a migration seeds, or a draft in `prompts/`. */
export function promptText(name: string): string {
  const seeded: Record<string, string> = {
    v1: "20261104150000_assistant.sql",
    v2: "20261105150000_card_form_skills.sql",
  };
  const file = seeded[name];
  if (file === undefined) {
    return Deno.readTextFileSync(`${HERE}prompts/${name}.txt`).trim();
  }
  const text = Deno.readTextFileSync(`${MIGRATIONS}/${file}`).match(
    /insert into private\.assistant_prompts[^$]*\$prompt\$([\s\S]*?)\$prompt\$/,
  )?.[1];
  if (text === undefined) throw new Error(`${file} seeds no assistant prompt`);
  return text;
}

export type Result = {
  readonly candidate: string;
  readonly prompt: string;
  readonly id: string;
  readonly kind: string;
  readonly title: string;
  /** Whether the prompt was changed to pass it (`Case.tuned`). */
  readonly tuned: boolean;
  readonly checks: readonly Check[];
  readonly exchanges: readonly Exchange[];
  readonly readings: readonly string[];
  readonly calls: readonly CallRecord[];
  readonly usd: number;
  readonly ms: number;
  /** Whether the cap ended it before its end, so it is not a result of the model's. */
  readonly stopped: boolean;
};

/** Plays [one] with [candidate] on [prompt] and grades it. */
export async function play(
  one: Case,
  candidate: Candidate,
  prompt: { readonly name: string; readonly text: string },
  key: string,
  ledger: Ledger,
  send: typeof fetch,
  photo: (path: string) => string,
): Promise<Result> {
  const now = () => performance.timeOrigin + performance.now();
  const supabase = new EvalSupabase({
    id: 1,
    provider: "openrouter",
    model: candidate.model,
    promptVersionId: 1,
    prompt: prompt.text,
    // As 플러스 is served: search on, three a message.
    webSearch: true,
    maxSearches: 3,
    effort: candidate.effort,
  }, candidate.reader ?? candidate);
  const provider = new Provider(
    candidate,
    ledger,
    `${candidate.label}/${prompt.name}/${one.id}`,
    (address) => supabase.signedPhoto(address),
    send,
    now,
  );
  const tasks: Promise<void>[] = [];
  const deps: HandlerDeps = {
    config: {
      kind: "configured",
      supabaseUrl: URL_BASE,
      anonKey: "anon",
      serviceRoleKey: "service",
    },
    fetch: (input, init) =>
      String(input).startsWith(URL_BASE)
        ? supabase.fetch(input, init)
        : provider.fetch(input, init),
    log: () => {},
    keys: { get: () => Promise.resolve(key), forget: () => {} },
    skills: cardFormSkills(now),
    background: (task) => {
      tasks.push(task);
    },
    wait: (ms) => new Promise((resolve) => setTimeout(resolve, ms)),
    keepAliveMs: 60_000,
    now,
    random: (bytes) => crypto.getRandomValues(new Uint8Array(bytes)),
    resolve: () => Promise.resolve([]),
    timeout: (ms) => AbortSignal.timeout(ms),
  };
  const handle = createHandler(deps);
  supabase.work = handle;
  const chat = new Chat(
    handle,
    async () => {
      while (tasks.length > 0) await tasks.shift();
    },
    now,
  );
  await seed(one, chat, supabase);
  const stored = new Map(
    supabase.cards.map((card) => {
      const text = storedText(card);
      return [String(card.id), { text, name: text.split(" / ")[0] ?? "" }];
    }),
  );

  const started = now();
  const answers = [...one.answers ?? []];
  for (const step of one.steps) {
    if (step.addFirst === true) {
      const last = chat.proposals.at(-1);
      if (last !== undefined) await chat.add(last);
    }
    let reply = await chat.send(
      step.say,
      "say",
      (step.photos ?? []).map((path) => supabase.upload(photo(path))),
    );
    while (asks(reply) && answers.length > 0 && !provider.stopped) {
      const answer = answers.shift();
      reply = await chat.send(
        typeof answer === "number"
          ? reply.choice?.options[answer] ?? "추천대로 해줘"
          : answer ?? "",
        "answer",
      );
    }
    if (provider.stopped) break;
  }
  const ms = Math.round(now() - started);
  await provider.settled();
  const last = chat.proposals.at(-1);
  if (one.expect.stored !== undefined && last !== undefined) {
    await chat.add(last);
  }
  const usd = provider.calls.reduce(
    (sum, call) => sum + (call.reportedUsd ?? call.computedUsd),
    0,
  );
  return {
    candidate: candidate.label,
    prompt: prompt.name,
    id: one.id,
    kind: one.kind,
    title: one.title,
    tuned: one.tuned ?? one.screen ?? false,
    checks: grade(one.expect, {
      exchanges: chat.exchanges,
      proposals: chat.proposals,
      stored,
      after: {
        decks: supabase.decks.filter((deck) => deck.deleted_at === null).length,
        cards: supabase.cards.filter((card) => card.deleted_at === null).map(
          storedText,
        ),
      },
      searches: provider.calls.reduce(
        (sum, call) => sum + call.tokens.searches,
        0,
      ),
    }),
    exchanges: chat.exchanges,
    readings: supabase.readings,
    calls: provider.calls,
    usd,
    ms,
    stopped: provider.stopped,
  };
}

/** A stored card's words, from the blocks the function stored. */
function storedText(card: Record<string, unknown>): string {
  const blocks = Array.isArray(card.front) ? card.front : [];
  return cardText({
    blocks: blocks.map((block) => ({ type: block.type, ...block.payload })),
  });
}

/** Writes the case's notes through the function's own commit, as the learner's cards came to be. */
async function seed(one: Case, chat: Chat, supabase: EvalSupabase) {
  for (const deck of one.decks ?? []) {
    const cards = deck.cards.map(({ missed: _missed, ...card }: SeedCard) => ({
      id: crypto.randomUUID(),
      card,
    }));
    await chat.add({
      id: crypto.randomUUID(),
      kind: "cards",
      deck: { id: null, name: deck.name },
      groups: [{
        id: crypto.randomUUID(),
        title: "전부",
        format: formOf(["text"]),
        cards,
      }],
    });
    const added = supabase.cards.slice(-cards.length);
    for (const [index, card] of deck.cards.entries()) {
      const id = added[index]?.id;
      if (card.missed !== undefined && typeof id === "string") {
        supabase.missed.set(id, card.missed);
      }
    }
  }
}

export const won = (usd: number, krw: number) => `${(usd * krw).toFixed(2)}원`;
const sum = (list: readonly number[]) => list.reduce((a, b) => a + b, 0);

/** A conversation as a person reads it, with its checks and what it cost. */
export function transcript(result: Result, krw: number): string {
  const lines = [
    `# ${result.title} (${result.id})`,
    "",
    `${result.candidate}, 프롬프트 ${result.prompt}. 모델 호출 ${result.calls.length}번, ${
      won(result.usd, krw)
    }, ${(result.ms / 1000).toFixed(1)}초.${
      result.stopped ? " **비용 상한에 닿아 멈춤.**" : ""
    }`,
    "",
  ];
  for (const { origin, text, photos, reply } of result.exchanges) {
    lines.push(
      `**${origin === "auto" ? "(앱이 대신 보냄)" : "사용자"}**: ${
        text || "(글 없음)"
      }${photos > 0 ? ` [사진 ${photos}장]` : ""}`,
      "",
    );
    if (reply.interim.length > 0) {
      lines.push(`_지나가는 말: ${reply.interim.join(" → ")}_`, "");
    }
    lines.push(`**말랑이** (${(reply.ms / 1000).toFixed(1)}초): ${reply.text}`);
    lines.push("");
    if (reply.choice !== null) {
      lines.push(
        `> ${reply.choice.prompt}`,
        ...reply.choice.options.map((option) => `> - [${option}]`),
        "",
      );
    }
    for (const proposal of reply.proposals) lines.push(...shown(proposal), "");
    if (reply.outcome !== "ok" && reply.outcome !== "choice") {
      lines.push(`_끝: ${reply.outcome}_`, "");
    }
  }
  lines.push("## 채점", "");
  for (const { name, ok, detail } of result.checks) {
    lines.push(`- ${ok ? "O" : "**X**"} ${name}${detail ? `: ${detail}` : ""}`);
  }
  for (const [index, reading] of result.readings.entries()) {
    lines.push("", `## 사진 ${index + 1}에서 읽은 것`, "", reading);
  }
  return lines.join("\n") + "\n";
}

function shown(proposal: Proposal): string[] {
  return [
    `[${
      proposal.kind === "cards" ? "새 카드" : "고칠 카드"
    }, 노트 "${proposal.deck.name}"${
      proposal.deck.id === null ? " (새 노트)" : ""
    }]`,
    ...proposal.groups.flatMap((group) => [
      `- ${group.title} (${group.format})`,
      ...cardsOf({ ...proposal, groups: [group] }).map(({ text }) =>
        `  - ${text.replace(/\n/g, " ⏎ ")}`
      ),
    ]),
  ];
}

/** The run's table: a row a candidate and prompt, then the checks each conversation failed. */
export function summary(results: readonly Result[], krw: number): string {
  const rows = new Map<string, Result[]>();
  for (const result of results.filter((one) => !one.stopped)) {
    const name = `${result.candidate} / ${result.prompt}`;
    rows.set(name, [...rows.get(name) ?? [], result]);
  }
  const lines = [
    "| 후보 / 프롬프트 | 다 맞은 문제 | 고칠 때 쓰지 않은 문제 | 맞은 항목 | 문제당 비용 | 메시지당 비용 | 메시지당 호출 | 캐시에서 읽음 | 메시지당 시간 |",
    "|---|---|---|---|---|---|---|---|---|",
  ];
  for (const [name, list] of rows) {
    const checks = list.flatMap((one) => one.checks);
    const calls = list.flatMap((one) => one.calls);
    const messages = list.flatMap((one) => one.exchanges).length;
    const usd = sum(list.map((one) => one.usd));
    const input = sum(calls.map((call) => call.tokens.input));
    const right = (some: readonly Result[]) =>
      `${
        some.filter((one) => one.checks.every((c) => c.ok)).length
      }/${some.length}`;
    lines.push(
      `| ${name} | ${right(list)} | ${
        right(list.filter((one) => !one.tuned))
      } | ${checks.filter((c) => c.ok).length}/${checks.length} | ${
        won(usd / list.length, krw)
      } | ${won(usd / messages, krw)} | ${
        (calls.length / messages).toFixed(1)
      } | ${
        Math.round(
          100 * sum(calls.map((call) => call.tokens.cacheRead)) /
            Math.max(1, input),
        )
      }% | ${
        (sum(list.map((one) => one.ms)) / messages / 1000).toFixed(1)
      }초 |`,
    );
  }
  for (const [name, list] of rows) {
    lines.push("", `## ${name}`, "");
    for (const result of list) {
      const wrong = result.checks.filter((c) => !c.ok);
      lines.push(
        `- ${
          wrong.length === 0 ? "O" : "X"
        } ${result.id} ${result.title}: ${result.calls.length}번, ${
          won(result.usd, krw)
        }${
          wrong.length === 0
            ? ""
            : ` | ${wrong.map((c) => `${c.name} (${c.detail})`).join("; ")}`
        }`,
      );
    }
  }
  const stopped = results.filter((one) => one.stopped);
  if (stopped.length > 0) {
    lines.push("", `상한에 닿아 끝내지 못한 문제 ${stopped.length}개`);
  }
  return lines.join("\n") + "\n";
}

/** Runs [jobs], [lanes] at once, in order. */
export async function inLanes<T, R>(
  jobs: readonly T[],
  lanes: number,
  run: (job: T) => Promise<R>,
): Promise<R[]> {
  const results: R[] = [];
  let next = 0;
  await Promise.all(Array.from({ length: lanes }, async () => {
    while (next < jobs.length) {
      const at = next++;
      const job = jobs[at];
      if (job !== undefined) results[at] = await run(job);
    }
  }));
  return results;
}

export function options(args: readonly string[]): Map<string, string> {
  const read = new Map<string, string>();
  for (let i = 0; i < args.length; i++) {
    const name = args[i] ?? "";
    if (!name.startsWith("--")) throw new Error(`${name} is no option`);
    if (["--fake", "--screen"].includes(name)) read.set(name, "yes");
    else read.set(name, args[++i] ?? "");
  }
  return read;
}

/** The candidates [labels] names, parted by commas, at the prices listed now, or at made up ones when [fake]. */
export async function candidatesOf(
  labels: string,
  fake: boolean,
): Promise<Candidate[]> {
  const tags = CANDIDATES.flatMap(({ tag, reader }) =>
    reader === undefined ? [tag] : [tag, reader.tag]
  );
  const list = fake
    ? () => Promise.resolve(listed(tags))
    : async (model: string) =>
      await (await fetch(
        `https://openrouter.ai/api/v1/models/${model}/endpoints`,
      )).json();
  return await Promise.all(
    labels.split(",").map((label) => {
      const known = CANDIDATES.find((one) => one.label === label);
      if (known === undefined) {
        throw new Error(`no candidate is named ${label}`);
      }
      return priced(known, list);
    }),
  );
}

/** The ledger kept in the file at [path], begun when there is none. */
export function ledgerAt(path: string, capUsd: number): Ledger {
  return new Ledger(
    {
      read: () => {
        try {
          return Deno.readTextFileSync(path);
        } catch (error) {
          if (error instanceof Deno.errors.NotFound) return null;
          throw error;
        }
      },
      write: (text) => Deno.writeTextFileSync(path, text),
    },
    capUsd,
    () => new Date(),
  );
}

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
  const ledgerPath = need("--ledger");
  const capUsd = Number(need("--cap"));
  if (!(capUsd > 0)) throw new Error("--cap is a number of dollars");
  const krw = Number(given.get("--krw") ?? 1450);
  const fake = given.has("--fake");

  const files = [`${HERE}cases.json`, ...given.get("--more")?.split(",") ?? []];
  const all = files.flatMap((file) =>
    parseCases(Deno.readTextFileSync(file)).map((one) => ({
      one,
      folder: file.slice(0, file.lastIndexOf("/") + 1),
    }))
  );
  const wanted = given.get("--cases")?.split(",");
  const chosen = all.filter(({ one }) =>
    wanted !== undefined
      ? wanted.includes(one.id)
      : !given.has("--screen") || one.screen === true
  );
  if (chosen.length === 0) throw new Error("no case is chosen");

  const candidates = await candidatesOf(need("--candidates"), fake);
  const prompts = need("--prompts").split(",").map((name) => ({
    name,
    text: promptText(name),
  }));
  const key = fake ? "fake" : Deno.readTextFileSync(need("--key-file")).trim();
  const ledger = ledgerAt(ledgerPath, capUsd);
  const before = ledger.spentUsd;

  const jobs = chosen.flatMap((entry) =>
    prompts.flatMap((prompt) =>
      candidates.map((candidate) => ({ ...entry, prompt, candidate }))
    )
  );
  Deno.mkdirSync(out, { recursive: true });
  const results = await inLanes(
    jobs,
    Number(given.get("--lanes") ?? 8),
    async ({ one, folder, prompt, candidate }) => {
      const result = await play(
        one,
        candidate,
        prompt,
        key,
        ledger,
        fake ? fakeOpenRouter() : fetch,
        (path) =>
          `data:image/jpeg;base64,${
            Deno.readFileSync(folder + path).toBase64()
          }`,
      );
      Deno.writeTextFileSync(
        `${out}/${one.id}.${candidate.label}.${prompt.name}.md`,
        transcript(result, krw),
      );
      return result;
    },
  );
  Deno.writeTextFileSync(
    `${out}/results.json`,
    JSON.stringify(results, null, 1),
  );
  const table = summary(results, krw);
  Deno.writeTextFileSync(`${out}/summary.md`, table);
  console.log(table);
  console.log(
    `이번에 $${(ledger.spentUsd - before).toFixed(4)}, 모두 $${
      ledger.spentUsd.toFixed(4)
    } / $${capUsd}`,
  );
}

if (import.meta.main) await main(Deno.args);
