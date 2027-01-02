// `POST /assistant/refine` end to end, with Supabase and the provider replaced by an in-memory fake.
// No network.
import assert from "node:assert/strict";
import { cardFormSkills } from "../_shared/card_forms.ts";
import type { LogEntry } from "./answer.ts";
import { readConfig } from "./config.ts";
import { createHandler } from "./handler.ts";
import { OPENROUTER_URL } from "./providers.ts";
import {
  BATCH,
  LIMITS,
  MAX_ASK,
  MAX_MATERIAL,
  MAX_PHOTO_BYTES,
  REFINE_LIMIT_MS,
} from "./refine.ts";
import { readCard } from "../_shared/input.ts";
import { askUnsaid, MAX_ADDED, REFINE_PROMPT } from "./refine_prompt.ts";

type Row = Record<string, unknown>;

const URL_BASE = "http://kong:8000";
const ADA = "00000000-0000-4000-8000-00000000000a";
const SET = "00000000-0000-4000-8000-0000000000e1";
const PHOTO = "00000000-0000-7000-8000-0000000000f1";
const SOUND = "00000000-0000-7000-8000-0000000000f2";
const id = (n: number) =>
  `00000000-0000-7000-8000-${n.toString(16).padStart(12, "0")}`;

const textBlock = (n: number, front: string, back: string) => ({
  type: "text",
  v: 3,
  id: id(0xb00000 + n),
  payload: { front, back },
});
const photoBlock = {
  type: "image",
  v: 2,
  id: id(0xc00001),
  payload: {
    media: PHOTO,
    width: 800,
    height: 600,
    boxes: [],
    side: "front",
  },
};
const soundBlock = {
  type: "audio",
  v: 2,
  id: id(0xc00002),
  payload: { media: SOUND, duration_ms: 900, side: "back" },
};
const card = (n: number, front: string, back: string, ...held: unknown[]) => ({
  id: id(n),
  blocks: [textBlock(n, front, back), ...held],
});
const LIGHT = card(1, "광합성이 일어나는 곳", "엽록체");
const MEMBRANE = card(2, "명반응이 일어나는 곳", "틸라코이드 막");
const STROMA = card(3, "캘빈 회로가 일어나는 곳", "스트로마");

/** A card as the model writes it. */
const made = (front: string, back: string) => ({
  blocks: [{ type: "text", front, back }],
});

/** What the provider is asked, read back out of its request. */
type Asked = {
  readonly request: Row;
  readonly turn: {
    readonly request: string;
    readonly cards: { number: number; blocks: Row[]; holds?: string[] }[];
    readonly other_cards?: { number: number; front: string }[];
    readonly material?: string;
  };
  /** What the call before was told of its arguments, null in a first call. */
  readonly told: string | null;
};

/** What the provider answers: a call of the tool, text alone, a status, or a cut call. */
type Reply =
  | { readonly call: unknown }
  | { readonly raw: string }
  | { readonly says: string }
  | { readonly status: number; readonly body: string }
  | { readonly broken: string }
  | { readonly cut: true };

type Fake = {
  begin: Row | null;
  begun: Row[];
  finished: Row[];
  /** Every body sent to Supabase, by the function called. */
  stored: string[];
  asked: Asked[];
  reply: (asked: Asked) => Reply;
  keyed: boolean;
  suspended: boolean;
  finishDown: boolean;
};

const STARTED: Row = {
  verdict: "started",
  plan: "free",
  set_limit: 10,
  used: 2,
  message_id: 41,
  configuration_id: 7,
  provider: "openrouter",
  model: "openai/gpt-6-luna",
  reasoning_effort: "none",
  token_budget: 200_000,
  tokens_used: 0,
};

const fakeOf = (reply: Fake["reply"], over: Partial<Fake> = {}): Fake => ({
  begin: STARTED,
  begun: [],
  finished: [],
  stored: [],
  asked: [],
  reply,
  keyed: true,
  suspended: false,
  finishDown: false,
  ...over,
});

const sse = (events: Row[]) =>
  new Response(
    events.map((event) =>
      `event: ${event.type}\ndata: ${JSON.stringify(event)}\n\n`
    ).join("") + "data: [DONE]\n\n",
    { headers: { "Content-Type": "text/event-stream" } },
  );

function provider(reply: Reply): Response {
  const usage = { input_tokens: 1000, output_tokens: 200 };
  if ("status" in reply) return new Response(reply.body, reply);
  if ("broken" in reply) return new Response(`data: ${reply.broken}\n\n`);
  if ("cut" in reply) {
    return sse([{
      type: "response.incomplete",
      response: {
        status: "incomplete",
        incomplete_details: { reason: "max_output_tokens" },
        output: [],
        usage,
      },
    }]);
  }
  const item = "says" in reply
    ? {
      type: "message",
      role: "assistant",
      status: "completed",
      content: [{ type: "output_text", text: reply.says, annotations: [] }],
    }
    : {
      type: "function_call",
      id: "fc_1",
      call_id: "call_1",
      name: "refine_cards",
      arguments: "raw" in reply ? reply.raw : JSON.stringify(reply.call),
    };
  return sse([{
    type: "response.completed",
    response: { status: "completed", output: [item], usage },
  }]);
}

function askedOf(request: Row): Asked {
  const input = request.input as Row[];
  const content = input[0]!.content;
  const text = typeof content === "string" ? content : String(
    (content as Row[]).find((part) => part.type === "input_text")!.text,
  );
  const last = input.at(-1)!;
  return {
    request,
    turn: JSON.parse(text),
    told: last.type === "function_call_output" ? String(last.output) : null,
  };
}

function fetchOf(fake: Fake): typeof fetch {
  return (input, init) => {
    const url = String(input);
    const body = typeof init?.body === "string" ? init.body : "{}";
    if (url === OPENROUTER_URL) {
      const asked = askedOf(JSON.parse(body));
      fake.asked.push(asked);
      return Promise.resolve(provider(fake.reply(asked)));
    }
    if (url === `${URL_BASE}/auth/v1/user`) {
      return Promise.resolve(Response.json({ id: ADA }));
    }
    fake.stored.push(`${url} ${body}`);
    const rpc = url.slice(`${URL_BASE}/rest/v1/rpc/`.length);
    switch (rpc) {
      case "user_suspended":
        return Promise.resolve(Response.json(fake.suspended));
      case "begin_refinement":
        fake.begun.push(JSON.parse(body));
        return Promise.resolve(
          Response.json(fake.begin === null ? [] : [fake.begin]),
        );
      case "finish_refinement":
        fake.finished.push(JSON.parse(body));
        return Promise.resolve(
          new Response(null, { status: fake.finishDown ? 500 : 204 }),
        );
    }
    throw new Error(`unexpected request to ${url}`);
  };
}

async function refine(
  fake: Fake,
  body: unknown,
  clock: { now?: () => number } = {},
  over: { fetch?: typeof fetch; background?: (task: Promise<void>) => void } =
    {},
) {
  const logs: LogEntry[] = [];
  let time = 0;
  let seed = 0;
  const handler = createHandler({
    config: readConfig((name) =>
      ({
        SUPABASE_URL: URL_BASE,
        SUPABASE_ANON_KEY: "anon-key",
        SUPABASE_SERVICE_ROLE_KEY: "service-role-key",
      })[name]
    ),
    fetch: over.fetch ?? fetchOf(fake),
    log: (entry) => logs.push(entry),
    keys: {
      get: () => Promise.resolve(fake.keyed ? "sk-test" : null),
      forget: () => {},
    },
    now: clock.now ?? (() => time++),
    random: (bytes) => new Uint8Array(bytes).fill(++seed),
    resolve: () => Promise.resolve([]),
    timeout: () => new AbortController().signal,
    skills: cardFormSkills(() => 0),
    background: over.background ?? (() => {}),
    wait: () => Promise.resolve(),
    keepAliveMs: 60_000,
  });
  const response = await handler(
    new Request("http://localhost/assistant/refine", {
      method: "POST",
      headers: { Authorization: "Bearer ada-token" },
      body: typeof body === "string" ? body : JSON.stringify(body),
    }),
  );
  return { status: response.status, json: await response.json(), logs };
}

const button = (kind: string) => (...cards: unknown[]) => ({
  set_ids: [SET],
  cards,
  ask: { kind },
});
const easier = button("easier");
/** The button whose cards the model writes. */
const shorter = button("shorter");
const asks = (text: string, ...cards: unknown[]) => ({
  set_ids: [SET],
  cards,
  ask: { kind: "text", text },
});
const more = (material: unknown, ...cards: unknown[]) => ({
  set_ids: [SET],
  cards,
  ask: { kind: "more" },
  material,
});
const answer = (call: unknown): Fake["reply"] => () => ({ call });
const change = (number: number, ...becomes: unknown[]) => ({ number, becomes });
const leave = (number: number, reason = "as_asked") => ({
  number,
  leave: reason,
});

/** The payloads of [blocks], whose ids a change makes anew. */
const payloads = (blocks: Row[]) => blocks.map((block) => block.payload);

const EASY = "틸라코이드 막 (엽록체 속 납작한 주머니의 막)";

Deno.test("a changed card keeps its id, and the cards the model leaves are in no list", async () => {
  const fake = fakeOf(answer({
    cards: [
      leave(1),
      change(2, made("명반응이 일어나는 곳", EASY)),
      leave(3, "unsure"),
    ],
  }));
  const { status, json, logs } = await refine(
    fake,
    shorter(LIGHT, MEMBRANE, STROMA),
  );
  assert.equal(status, 200);
  assert.deepEqual(json.changed.map((one: Row) => one.id), [MEMBRANE.id]);
  assert.deepEqual(payloads(json.changed[0].blocks), [{
    front: "명반응이 일어나는 곳",
    back: EASY,
  }]);
  assert.deepEqual(json.changed[0].kept_media, []);
  assert.deepEqual([json.added, json.removed, json.not_done], [[], [], []]);
  assert.deepEqual(json.refines, { limit: 10, used: 3 });
  // One message, charged what its call used, and counted.
  assert.deepEqual(fake.begun, [{
    user_id: ADA,
    set_ids: [SET],
    reads_photo: false,
  }]);
  const [finished] = fake.finished;
  assert.equal(fake.finished.length, 1);
  assert.deepEqual(
    [
      finished!.message_id,
      finished!.changed,
      finished!.outcome,
      finished!.model_calls,
      finished!.input_tokens,
      finished!.output_tokens,
    ],
    [41, true, "ok", 1, 1000, 200],
  );
  assert.deepEqual(logs.map((log) => [log.route, log.outcome, log.plan]), [
    ["refine", "ok", "free"],
  ]);
  assert.deepEqual(logs[0]!.left_cards, { as_asked: 1, unsure: 1 });
  assert.equal(fake.asked[0]!.request.instructions, REFINE_PROMPT);
});

Deno.test("a split gives its first card the id, and the rest new ones that name it", async () => {
  const fake = fakeOf(answer({
    cards: [
      change(
        1,
        made("명반응에서 나오는 기체", "산소"),
        made("명반응에서 나오는 에너지", "ATP"),
        made("명반응에서 나오는 환원력", "NADPH"),
      ),
      // A split into one card split nothing.
      change(2, made("다르게 물은 것", "틸라코이드 막")),
    ],
  }));
  const source = card(1, "명반응에서 나오는 것", "산소, ATP, NADPH");
  const { json } = await refine(fake, {
    cards: [source, MEMBRANE],
    ask: { kind: "split" },
  });
  assert.deepEqual(json.changed.map((one: Row) => one.id), [source.id]);
  assert.deepEqual(json.added.map((one: Row) => one.from), [
    source.id,
    source.id,
  ]);
  const ids = json.added.map((one: Row) => one.id);
  assert.equal(new Set([source.id, ...ids]).size, 3);
  // Without set_ids the cards are a note's, which no set's count is told of.
  assert.equal(json.refines, null);
  assert.equal(fake.begun[0]!.set_ids, null);
});

Deno.test("a photo and a sound come back as they were sent, and the model never sees them", async () => {
  const held = card(1, "이 기관의 이름", "심장", photoBlock, soundBlock);
  const fake = fakeOf(answer({
    cards: [
      change(1, made("이 기관의 이름", "심장 (피를 온몸에 보내는 기관)")),
    ],
  }));
  const { json } = await refine(fake, shorter(held));
  const [changed] = json.changed;
  assert.deepEqual(changed.blocks.slice(1), [photoBlock, soundBlock]);
  assert.deepEqual(changed.kept_media, [PHOTO, SOUND]);
  assert.deepEqual(fake.asked[0]!.turn.cards[0]!.holds, ["photo", "sound"]);
  const sent = JSON.stringify(fake.asked[0]!.request);
  assert.ok(sent.includes("심장") && !sent.includes(PHOTO));
  // The pieces of a split leave the photo with the first.
  const split = fakeOf(answer({
    cards: [change(1, made("이름", "심장"), made("하는 일", "피를 보냄"))],
  }));
  const pieces = (await refine(split, {
    ...shorter(held),
    ask: { kind: "split" },
  })).json;
  assert.deepEqual(pieces.changed[0].kept_media, [PHOTO, SOUND]);
  assert.equal(pieces.added[0].blocks.length, 1);
});

Deno.test("a card with a photo is not taken out, against one without", async () => {
  const held = card(1, "이 기관의 이름", "심장", photoBlock);
  const fake = fakeOf(answer({ cards: [], remove: [1, 2] }));
  const { json } = await refine(fake, asks("심장 카드 빼 줘", held, LIGHT_2));
  assert.deepEqual(json.removed, [LIGHT_2.id]);
  assert.deepEqual(json.not_done, [held.id]);
  assert.match(fake.asked[1]!.told!, /card 1: it holds a photo/);
});
const LIGHT_2 = { ...LIGHT, id: id(2) };

Deno.test("a photo or sound the model writes is refused, whatever it names", async () => {
  for (
    const block of [
      { type: "image", url: "https://example.com/a.png", side: "back" },
      { type: "image", media: PHOTO, side: "back" },
      { type: "audio", media: SOUND, side: "back" },
    ]
  ) {
    const held = card(1, "이 기관의 이름", "심장", photoBlock, soundBlock);
    const fake = fakeOf(answer({
      cards: [
        change(1, {
          blocks: [{ type: "text", front: "이름", back: "염통" }, block],
        }),
      ],
    }));
    const { status, json } = await refine(fake, shorter(held));
    assert.deepEqual([status, json], [502, { error: "model_error" }]);
    assert.equal(fake.finished[0]!.changed, false);
  }
});

Deno.test("only the user's own line takes cards out, and only it splits beside a split", async () => {
  const call = { cards: [], remove: [1] };
  const button = await refine(fakeOf(answer(call)), shorter(LIGHT, MEMBRANE));
  assert.deepEqual([button.status, button.json], [422, {
    error: "no_changes",
  }]);
  const line = await refine(
    fakeOf(answer(call)),
    asks("첫 카드 빼 줘", LIGHT, MEMBRANE),
  );
  assert.deepEqual(line.json.removed, [LIGHT.id]);
  const pieces = { cards: [change(1, made("가", "나"), made("다", "라"))] };
  assert.equal(
    (await refine(fakeOf(answer(pieces)), shorter(LIGHT))).status,
    502,
  );
  assert.equal(
    (await refine(fakeOf(answer(pieces)), asks("나눠 줘", LIGHT))).json.added
      .length,
    1,
  );
});

Deno.test("nothing changed is no error of the model's and is not counted", async () => {
  // A card sent back as it was is no change either.
  for (
    const cards of [[], [change(1, made("광합성이 일어나는 곳", "엽록체"))]]
  ) {
    const fake = fakeOf(answer({ cards }));
    const { status, json, logs } = await refine(fake, shorter(LIGHT));
    assert.deepEqual([status, json], [422, { error: "no_changes" }]);
    assert.deepEqual(
      [fake.finished[0]!.changed, fake.finished[0]!.outcome],
      [false, "ok"],
    );
    assert.equal(logs[0]!.outcome, "no_changes");
  }
});

/** The effort each call of [fake] was asked with, and whether it was told of the answer before. */
const callsOf = (fake: Fake) =>
  fake.asked.map(({ request, told }) => [
    (request.reasoning as Row).effort,
    told,
  ]);

Deno.test("a card the first answer says nothing of is asked about once more, against one left for a reason", async () => {
  const good = change(1, made("광합성이 일어나는 곳", EASY));
  const same = change(1, made("광합성이 일어나는 곳", "엽록체"));
  for (
    const [first, second, asked, status] of [
      [[good], [leave(2)], ["none", askUnsaid([2])], 200],
      [[leave(1)], [], ["none", askUnsaid([2])], 422],
      // An answer that says nothing at all is not shown: the turn is asked afresh, a step deeper.
      [[], [good, leave(2)], ["low", null], 200],
      [[], [], ["low", null], 422],
      [[good, leave(2)], null, null, 200],
      [[leave(1), leave(2, "not_meant")], null, null, 422],
      [[same, leave(2)], null, null, 422],
    ] as const
  ) {
    let calls = 0;
    const fake = fakeOf(() => ({
      call: { cards: calls++ === 0 ? first : second },
    }));
    const { status: answered, json } = await refine(
      fake,
      shorter(LIGHT, MEMBRANE),
    );
    const what = JSON.stringify([first, second]);
    assert.equal(answered, status, what);
    assert.deepEqual(
      callsOf(fake),
      [["none", null], ...(asked === null ? [] : [asked])],
      what,
    );
    // A card never spoken of stays as it was, and is no failure.
    if (status === 200) assert.deepEqual(json.not_done, [], what);
    // Every call is charged, one that changed nothing too.
    assert.deepEqual(
      [fake.finished[0]!.model_calls, fake.finished[0]!.input_tokens],
      [calls, 1000 * calls],
      what,
    );
  }
});

Deno.test("a line whose every card is left is asked afresh a step deeper, against a button and a line that changed one", async () => {
  const good = change(1, made("광합성이 일어나는 곳", EASY));
  const all = [leave(1), leave(2)];
  const unsure = [leave(1, "unsure"), leave(2, "unsure")];
  const twice = [["none", null], ["low", null]];
  const once = [["none", null]];
  for (
    const [request, first, second, asked, status] of [
      [asks("영어로", LIGHT, MEMBRANE), all, [good, leave(2)], twice, 200],
      [asks("영어로", LIGHT, MEMBRANE), unsure, [good, leave(2)], twice, 200],
      [asks("영어로", LIGHT, MEMBRANE), all, all, twice, 422],
      [asks("영어로", LIGHT, MEMBRANE), [good, leave(2)], all, once, 200],
      [shorter(LIGHT, MEMBRANE), all, [good], once, 422],
    ] as const
  ) {
    let calls = 0;
    const fake = fakeOf(() => ({
      call: { cards: calls++ === 0 ? first : second },
    }));
    const { status: answered, logs } = await refine(fake, request);
    assert.equal(answered, status);
    assert.deepEqual(callsOf(fake), asked);
    // The second turn is the first again, word for word.
    if (calls === 2) {
      assert.deepEqual(
        fake.asked[1]!.request.input,
        fake.asked[0]!.request.input,
      );
    }
    assert.deepEqual(
      logs[0]!.left_cards,
      { as_asked: status === 200 ? 1 : 2 },
    );
  }
});

Deno.test("the deeper call is a step above the plan's effort, none above the highest, and not at Anthropic's own API", async () => {
  const efforts = async (over: Row) => {
    const fake = fakeOf(answer({ cards: [leave(1)] }), {
      begin: { ...STARTED, ...over },
    });
    await refine(fake, asks("영어로", LIGHT));
    return fake.asked.map(({ request }) => (request.reasoning as Row).effort);
  };
  assert.deepEqual(await efforts({ reasoning_effort: "medium" }), [
    "medium",
    "high",
  ]);
  assert.deepEqual(await efforts({ reasoning_effort: "high" }), [
    "high",
    "high",
  ]);
  const sent: Row[] = [];
  const fake = fakeOf(answer({}), {
    begin: { ...STARTED, provider: "anthropic", model: "claude-haiku-5-5" },
  });
  const inner = fetchOf(fake);
  await refine(fake, easier(LIGHT), {}, {
    fetch: (input, init) => {
      if (!String(input).includes("anthropic.com")) return inner(input, init);
      sent.push(JSON.parse(String(init?.body)));
      return Promise.resolve(new Response("{}", { status: 500 }));
    },
  });
  assert.deepEqual(sent.map(({ thinking }) => thinking), [{
    type: "disabled",
  }]);
});

Deno.test("a card left for no reason of the list is refused, against one left for one", async () => {
  const send = async (reason: string) => {
    const fake = fakeOf(answer({ cards: [leave(1, reason)] }));
    return [(await refine(fake, shorter(LIGHT))).status, fake.asked.length];
  };
  assert.deepEqual(await send("too hard"), [502, 2]);
  assert.deepEqual(await send("not_meant"), [422, 1]);
});

Deno.test("of several calls, the one that said nothing of its cards alone is asked again", async () => {
  let empty = true;
  const fake = fakeOf((asked) => {
    if (asked.turn.cards[0]!.number !== 1 || !empty) return everyCard(asked);
    empty = false;
    return { call: { cards: [] } };
  });
  const cards = many(30);
  const { json } = await refine(fake, shorter(...cards));
  assert.deepEqual(
    fake.asked.map(({ turn }) => turn.cards[0]!.number),
    [1, 26, 1],
  );
  assert.equal(json.changed.length, 30);
  assert.equal(fake.finished[0]!.model_calls, 3);
});

Deno.test("nothing is asked again to add more", async () => {
  const fake = fakeOf(answer({ facts: [], add: [] }));
  const { status } = await refine(
    fake,
    more({ kind: "text", text: "엽록체에서 광합성이 일어난다." }, LIGHT),
  );
  assert.equal(status, 422);
  assert.equal(fake.asked.length, 1);
});

/** An entry of `easier`: what the words of a card are, and its terms. */
const entry = (number: number, words: string, ...terms: Row[]) => ({
  number,
  words,
  terms,
});
const term = (term: string, meaning: string, known = "textbook") => ({
  term,
  meaning,
  known,
});
/** The blocks a card of [before] has once [terms] are explained on it, or why it is as it was. */
const explained = async (before: Row[], ...terms: Row[]) => {
  const source = readCard({ blocks: before }, {
    now: () => 0,
    random: (bytes) => new Uint8Array(bytes),
  });
  assert.ok(typeof source !== "string", String(source));
  const { json } = await refine(
    fakeOf(answer({ cards: [entry(1, "subject", ...terms)] })),
    easier({ id: MEMBRANE.id, blocks: source.blocks }),
  );
  return json.error ?? payloads(json.changed[0].blocks);
};
const sides = async (front: string, back: string, ...terms: Row[]) => {
  const now = await explained([text(front, back)], ...terms);
  return typeof now === "string" ? now : [now[0].front, now[0].back];
};
const CYCLONE = term("저기압", "둘레보다 공기가 가벼운 곳");

Deno.test("a term's meaning stands once, right after the first place it is a word of the card", async () => {
  const back = async (before: string, ...terms: Row[]) =>
    (await sides("비가 오는 까닭", before, ...terms))[1];
  assert.equal(
    await back("저기압이며, 저기압에서는 공기가 오른다", CYCLONE),
    "저기압(둘레보다 공기가 가벼운 곳)이며, 저기압에서는 공기가 오른다",
  );
  // Not in a longer word, where another place is found.
  assert.equal(
    await back("열대저기압과 저기압성 바람, 저기압은 비를 부른다", CYCLONE),
    "열대저기압과 저기압성 바람, 저기압(둘레보다 공기가 가벼운 곳)은 비를 부른다",
  );
  // The longer term first, the shorter at a place of its own.
  assert.equal(
    await back(
      "온대 저기압이 저기압을 민다",
      CYCLONE,
      term("온대 저기압", "전선을 낀 것"),
    ),
    "온대 저기압(전선을 낀 것)이 저기압(둘레보다 공기가 가벼운 곳)을 민다",
  );
  // One that has no place itself does not keep the shorter from its own.
  assert.equal(
    await back("10²의 저기압", CYCLONE, term("10²의 저기압", "센 것")),
    "10²의 저기압(둘레보다 공기가 가벼운 곳)",
  );
  // A meaning is a few words: its own parentheses and full stop go.
  assert.equal(
    await back("저기압", term("저기압", "(공기가 (주변보다) 가벼운 곳.)")),
    "저기압(공기가 가벼운 곳)",
  );
});

Deno.test("a meaning that has no place leaves the card, against one that has", async () => {
  const send = (before: string, one = CYCLONE) =>
    sides("비가 오는 까닭", before, one);
  for (
    const before of [
      "공기가 오르기 때문",
      "열대저기압",
      "저기압 (공기가 적은 곳)",
      "**저기압**(공기가 적은 곳)",
      "`저기압`이라고 쓴다",
      "바람 = 고기압 - 저기압 × 2",
      "$저기압$",
    ]
  ) assert.equal(await send(before), "no_changes", before);
  for (
    const meaning of ["", "비가 오는 까닭", "가".repeat(121), "둥근 것) ("]
  ) {
    assert.equal(
      await send("저기압 때문", term("저기압", meaning)),
      "no_changes",
      meaning,
    );
  }
  assert.notEqual(await send("저기압 때문"), "no_changes");
});

Deno.test("marks, blanks and hidden cells are whole after a meaning is put in", async () => {
  assert.deepEqual(
    await sides("비가 오는 까닭", "**저기압** 때문", term("저기압", "a*b")),
    ["비가 오는 까닭", "**저기압(a\\*b)** 때문"],
  );
  const cloud = (...rows: string[][]) => ({
    type: "table",
    columns: ["구름", "하는 일"],
    rows,
    blanks: [{ row: 0, column: 1 }],
    spans: [],
  });
  assert.deepEqual(
    (await explained(
      [cloud(["적란운", "소나기를 내린다"], ["권운", "맑은 날에 뜬다"])],
      term("적란운", "높이 솟은 구름"),
      term("소나기", "갑자기 오는 비"),
      term("권운", "새털 모양 구름"),
    ))[0].rows,
    [["적란운", "소나기를 내린다"], [
      "권운(새털 모양 구름)",
      "맑은 날에 뜬다",
    ]],
  );
  const wind = (after: string) =>
    cloze(`바람은 {{c1::고기압}}에서 ${after}으로 분다`);
  assert.equal(
    (await explained(
      [wind("저기압")],
      CYCLONE,
      term("고기압", "공기가 무거운 곳"),
    ))[0].text,
    wind("저기압(둘레보다 공기가 가벼운 곳)").text,
  );
  assert.deepEqual(
    (await explained(
      [{
        type: "senses",
        term: "front",
        ask: "term",
        senses: [{ labels: [], meaning: "전선", examples: [] }],
      }],
      term("전선", "두 공기가 만나는 면"),
    ))[0].senses[0].meaning,
    "전선(두 공기가 만나는 면)",
  );
});

Deno.test("a meaning on the front that leads to the answer is left out, against one that does not", async () => {
  assert.equal(
    await sides(
      "침식",
      "바람과 물이 땅을 깎는 일",
      term("침식", "물이 땅을 깎음"),
    ),
    "no_changes",
  );
  assert.deepEqual(
    await sides(
      "선상지가 생기는 곳",
      "골짜기 어귀",
      term("선상지", "부채 모양으로 쌓인 땅"),
    ),
    ["선상지(부채 모양으로 쌓인 땅)가 생기는 곳", "골짜기 어귀"],
  );
});

Deno.test("at most three terms of a card are explained, the first that have a place", async () => {
  const names = ["없음", "권운", "층운", "적운", "난운"];
  assert.deepEqual(
    await sides(
      "구름의 이름",
      "권운, 층운, 적운, 난운",
      ...names.map((name, index) => term(name, `${index}째 모양`)),
    ),
    ["구름의 이름", "권운(1째 모양), 층운(2째 모양), 적운(3째 모양), 난운"],
  );
});

Deno.test("easier asks a step deeper from the first, and leaves a card of everyday words or an unsure term", async () => {
  const known = term("엽록체", "광합성을 맡은 작은 기관");
  const send = async (...cards: Row[]) => {
    const fake = fakeOf(answer({ cards }));
    const { json, logs } = await refine(fake, easier(LIGHT, MEMBRANE));
    return {
      changed: json.changed?.map((one: Row) => one.id) ?? json.error,
      left: logs[0]!.left_cards,
      calls: callsOf(fake),
    };
  };
  const once = [["low", null]];
  assert.deepEqual(
    await send(entry(1, "subject", known), entry(2, "everyday")),
    {
      changed: [LIGHT.id],
      left: { as_asked: 1 },
      calls: once,
    },
  );
  assert.deepEqual(
    await send(entry(1, "everyday", known), entry(2, "subject")),
    { changed: "no_changes", left: { as_asked: 2 }, calls: once },
  );
  assert.deepEqual(
    await send(
      entry(1, "subject", known, term("곳", "", "unsure")),
      entry(2, "everyday"),
    ),
    { changed: "no_changes", left: { unsure: 1, as_asked: 1 }, calls: once },
  );
  // Said nothing of every card, it is asked afresh, deeper still; of one, for that one.
  assert.deepEqual((await send()).calls, [["low", null], ["medium", null]]);
  assert.deepEqual((await send(entry(1, "everyday"))).calls, [
    ["low", null],
    ["low", askUnsaid([2])],
  ]);
});

Deno.test("a line break written as a tag is one, against a card that had the tag", async () => {
  const send = async (before: string, after: string) =>
    (await refine(
      fakeOf(answer({
        cards: [change(1, made("광합성이 일어나는 곳", after))],
      })),
      asks("예를 써 줘", card(1, "광합성이 일어나는 곳", before)),
    )).json.changed[0].blocks[0].payload.back;
  assert.equal(
    await send("엽록체", "엽록체 <br/> 예: 잎"),
    "엽록체\n예: 잎",
  );
  assert.equal(
    await send("엽록체<br>잎", "엽록체<br>잎, 줄기"),
    "엽록체<br>잎, 줄기",
  );
});

Deno.test("a card refused is asked for once more, those that were right kept", async () => {
  const good = change(2, made("명반응이 일어나는 곳", EASY));
  const fake = fakeOf(({ told }) => ({
    call: {
      cards: told === null
        ? [good, change(3, made("캘빈 회로가 일어나는 곳", ""))]
        : [
          change(
            3,
            made("캘빈 회로가 일어나는 곳", "스트로마 (엽록체 안을 채운 액체)"),
          ),
        ],
    },
  }));
  const { json } = await refine(fake, shorter(LIGHT, MEMBRANE, STROMA));
  assert.equal(fake.asked.length, 2);
  assert.match(fake.asked[1]!.told!, /card 3: /);
  assert.deepEqual(json.changed.map((one: Row) => one.id), [
    MEMBRANE.id,
    STROMA.id,
  ]);
  assert.deepEqual(json.not_done, []);
  assert.equal(fake.finished[0]!.model_calls, 2);
  // Wrong again, it stays as it was and is named, and the other stands.
  const stubborn = fakeOf(answer({
    cards: [good, change(3, made("캘빈 회로가 일어나는 곳", ""))],
  }));
  const partly =
    (await refine(stubborn, shorter(LIGHT, MEMBRANE, STROMA))).json;
  assert.equal(stubborn.asked.length, 2);
  assert.deepEqual(partly.changed.map((one: Row) => one.id), [MEMBRANE.id]);
  assert.deepEqual(partly.not_done, [STROMA.id]);
});

Deno.test("a card taken out in the first answer is not changed by the second", async () => {
  const fake = fakeOf(({ told }) => ({
    call: told === null
      ? {
        cards: [change(1, made("명반응이 일어나는 곳", "엽록체"))],
        remove: [2],
      }
      : {
        cards: [
          change(1, made("광합성의 장소", "엽록체")),
          change(2, made("명반응의 장소", "틸라코이드 막")),
        ],
      },
  }));
  const { json } = await refine(
    fake,
    asks("명반응 카드는 빼 줘", LIGHT, MEMBRANE, STROMA),
  );
  assert.equal(fake.asked.length, 2);
  assert.deepEqual(json.changed.map((one: Row) => one.id), [LIGHT.id]);
  assert.deepEqual(json.removed, [MEMBRANE.id]);
  assert.deepEqual(json.not_done, []);
});

Deno.test("what is begun is kept running to its record, whether or not its caller waits", async () => {
  const fake = fakeOf(answer({
    cards: [leave(1), change(2, made("명반응이 일어나는 곳", EASY))],
  }));
  const inner = fetchOf(fake);
  const release = Promise.withResolvers<void>();
  const held = Promise.withResolvers<{ readonly task: Promise<void> }>();
  const answered = refine(fake, shorter(LIGHT, MEMBRANE), {}, {
    fetch: async (input, init) => {
      if (String(input) === OPENROUTER_URL) await release.promise;
      return await inner(input, init);
    },
    background: (task) => held.resolve({ task }),
  });
  // The invocation holds the work while the model has not answered, and until it is recorded.
  const { task } = await held.promise;
  assert.equal(fake.finished.length, 0);
  release.resolve();
  await task;
  assert.equal(fake.finished.length, 1);
  assert.equal(fake.finished[0]!.model_calls, 1);
  assert.equal((await answered).status, 200);
});

Deno.test("an error in one call is recorded with what the others used, once they end", async () => {
  const fake = fakeOf(everyCard);
  const inner = fetchOf(fake);
  let calls = 0;
  const tasks: Promise<void>[] = [];
  await assert.rejects(
    refine(fake, shorter(...many(BATCH.cards * 2)), {}, {
      fetch: async (input, init) => {
        if (String(input) === OPENROUTER_URL) {
          if (++calls === 1) throw new RangeError("a fault of our own");
          await new Promise((resolve) => setTimeout(resolve, 5));
        }
        return await inner(input, init);
      },
      background: (task) => tasks.push(task),
    }),
    RangeError,
  );
  await Promise.all(tasks);
  assert.equal(fake.finished.length, 1);
  assert.equal(fake.finished[0]!.changed, false);
  assert.equal(fake.finished[0]!.outcome, "model_error");
  assert.equal(fake.finished[0]!.model_calls, 1);
});

Deno.test("a front that now says the answer is refused, against one that said it before or was asked to", async () => {
  const told = made("명반응이 일어나는 곳 (틸라코이드 막)", "틸라코이드 막");
  const send = async (request: unknown, becomes: unknown) =>
    (await refine(fakeOf(answer({ cards: [change(1, becomes)] })), request))
      .json;
  assert.equal((await send(shorter(MEMBRANE), told)).error, "model_error");
  assert.equal(
    (await send(
      shorter(card(2, "틸라코이드 막의 다른 이름", "틸라코이드막")),
      made("틸라코이드 막 (주머니의 막)의 다른 이름", "틸라코이드막"),
    )).changed.length,
    1,
  );
  assert.equal(
    (await send(
      asks("앞뒤를 바꿔 줘", MEMBRANE),
      made("틸라코이드 막", "명반응이 일어나는 곳"),
    )).changed.length,
    1,
  );
  // One letter of an answer is in many words.
  assert.equal(
    (await send(
      shorter(card(2, "힘과 이동 거리의 곱", "일")),
      made("힘과 이동 거리(움직인 길이)의 곱: 일정한 힘일 때", "일"),
    )).changed.length,
    1,
  );
});

/** A stored card of [blocks], as `add_cards` takes them, and what a button's change of it answers. */
const tried = async (
  kind: "easier" | "shorter",
  before: Row[],
  after: Row[],
  more: Row = {},
): Promise<string> => {
  const source = readCard({ blocks: before }, {
    now: () => 0,
    random: (bytes) => new Uint8Array(bytes),
  });
  assert.ok(typeof source !== "string", String(source));
  const { json } = await refine(
    fakeOf(answer({ ...more, cards: [change(1, { blocks: after })] })),
    {
      ...shorter(MEMBRANE),
      cards: [{ id: MEMBRANE.id, blocks: source.blocks }],
      ask: { kind },
    },
  );
  return json.error ?? "changed";
};
const cloze = (text: string) => ({ type: "cloze", text });
const text = (front: string, back: string) => ({ type: "text", front, back });

Deno.test("what a blank hides is kept and not explained before the reveal, against a word it does not hide", async () => {
  const BEFORE = cloze("바람은 {{c1::고기압}}에서 저기압으로 분다");
  const refused: Row[][] = [
    [cloze(
      "바람은 {{c1::고기압}}(둘레보다 공기가 무거운 곳)에서 저기압으로 분다",
    )],
    [cloze(
      "바람은 {{c1::고기압}}에서 (둘레보다 공기가 무거운 곳) 저기압으로 분다",
    )],
    [cloze(
      "바람은 (둘레보다 공기가 무거운 곳) {{c1::고기압}}에서 저기압으로 분다",
    )],
    [cloze("바람은 {{c1::고기압::공기가 무거운 곳}}에서 저기압으로 분다")],
    [cloze("바람은 {{c1::고기압 (공기가 무거운 곳)}}에서 저기압으로 분다")],
    [cloze("바람은 {{c1::고기압}}에서 저기압(고기압의 반대)으로 분다")],
    [BEFORE, text("", "고기압은 공기가 무거운 곳이다")],
  ];
  for (const after of refused) {
    assert.equal(
      await tried("shorter", [BEFORE], after),
      "model_error",
      JSON.stringify(after),
    );
  }
  assert.equal(
    await tried("shorter", [cloze("우리나라는 {{c1::편서풍 지대}}에 있다")], [
      cloze("우리나라(편서풍이 부는 곳)는 {{c1::편서풍 지대}}에 있다"),
    ]),
    "model_error",
  );
  assert.equal(
    await tried("shorter", [BEFORE], [
      cloze(
        "바람은 {{c1::고기압}}에서 저기압(둘레보다 공기가 가벼운 곳)으로 분다",
      ),
    ]),
    "changed",
  );
  // A back the card has takes the meaning.
  assert.equal(
    await tried("shorter", [BEFORE, text("", "날씨")], [
      BEFORE,
      text("", "날씨. 고기압은 둘레보다 공기가 무거운 곳"),
    ]),
    "changed",
  );
});

Deno.test("a table's hidden cell is kept and its row not explained, against another row and a hidden number", async () => {
  const table = (rows: string[][]) => ({
    type: "table",
    columns: ["구름", "하는 일", "높이"],
    rows,
    blanks: [{ row: 0, column: 1 }, { row: 2, column: 2 }],
    spans: [],
  });
  const HIDDEN = ["적란운", "소나기를 내린다", "낮은 곳부터"];
  const OPEN = ["권운", "맑은 날에 뜬다", "높은 곳"];
  const NUMBER = ["층운", "안개처럼 낀다", "2 km"];
  const BEFORE = table([HIDDEN, OPEN, NUMBER]);
  const send = (...rows: string[][]) =>
    tried("shorter", [BEFORE], [table(rows)]);
  assert.equal(
    await send(
      ["적란운 (세찬 비를 뿌리는 구름)", ...HIDDEN.slice(1)],
      OPEN,
      NUMBER,
    ),
    "model_error",
  );
  assert.equal(
    await send(
      ["적란운", "소나기(갑자기 오는 비)를 내린다", "낮은 곳부터"],
      OPEN,
      NUMBER,
    ),
    "model_error",
  );
  assert.equal(
    await send(HIDDEN, ["권운 (새털 모양 구름)", ...OPEN.slice(1)], [
      "층운 (넓게 퍼진 구름)",
      ...NUMBER.slice(1),
    ]),
    "changed",
  );
});

Deno.test("a front whose new parentheses explain its answer is refused, against ones that explain another word", async () => {
  const send = (front: string, back: string, now: string) =>
    tried("shorter", [text(front, back)], [text(now, back)]);
  assert.equal(
    await send("침식", "바람과 물이 땅을 깎는 일", "침식 (물이 땅을 깎음)"),
    "model_error",
  );
  assert.equal(
    await send("침식", "바람과 물이 땅을 깎는 일", "침식 (닳아 없어짐)"),
    "model_error",
  );
  assert.equal(
    await send(
      "선상지가 생기는 곳",
      "골짜기 어귀",
      "선상지(부채 모양으로 쌓인 땅)가 생기는 곳",
    ),
    "changed",
  );
});

Deno.test("a card loses no limit, number, formula or subject, against the same said in fewer words", async () => {
  const kept: [string, string, string, string][] = [
    [
      "문이 열리는 때는 언제인가?",
      "비가 올 때만 열린다",
      "문이 열리는 때?",
      "비가 올 때",
    ],
    [
      "도서관이 쉬는 날은 언제인가?",
      "공휴일을 제외한 월요일",
      "도서관이 쉬는 날?",
      "월요일",
    ],
    [
      "탈 수 있는 키는 얼마인가?",
      "120 cm 이상이다",
      "탈 수 있는 키?",
      "120 cm",
    ],
    [
      "셋째 층 3호실에는 누가 사는가?",
      "화가가 산다",
      "셋째 층에는 누가?",
      "화가",
    ],
    [
      "직선 y = 2x + 1의 기울기는 얼마인가?",
      "2이다. y절편은 1이다",
      "직선의 기울기?",
      "2, y절편 1",
    ],
    [
      "물이 끓는 온도는 얼마인가? (해수면)",
      "100 °C이다",
      "물이 끓는 온도?",
      "100 °C",
    ],
    [
      "고려: 처음 만든 돈은 무엇인가?",
      "건원중보이다",
      "처음 만든 돈?",
      "건원중보",
    ],
  ];
  for (const [front, back, lostFront, lostBack] of kept) {
    assert.equal(
      await tried("shorter", [text(front, back)], [text(lostFront, lostBack)]),
      "model_error",
      lostFront,
    );
  }
  const fine: [string, string, string, string][] = [
    [
      "문이 열리는 때는 언제인가?",
      "비가 올 때만 열린다",
      "문이 열리는 때?",
      "비 올 때만",
    ],
    [
      "도서관이 쉬는 날은 언제인가?",
      "공휴일을 제외한 월요일",
      "도서관이 쉬는 날?",
      "공휴일 빼고 월요일",
    ],
    [
      "화살표로 쓰면 무엇인가?",
      "봄 -> 여름의 차례이다",
      "화살표로 쓰면?",
      "봄 → 여름",
    ],
    ["직선 y = 2x + 1의 기울기는 얼마인가?", "2이다", "y=2x+1의 기울기?", "2"],
  ];
  for (const [front, back, nowFront, nowBack] of fine) {
    assert.equal(
      await tried("shorter", [text(front, back)], [text(nowFront, nowBack)]),
      "changed",
      nowFront,
    );
  }
});

/** What a line's change of [before] to [cards] answers, the line taken for [wish]. */
const worded = async (wish: string, before: Row[], ...cards: Row[][]) => {
  const source = readCard({ blocks: before }, {
    now: () => 0,
    random: (bytes) => new Uint8Array(bytes),
  });
  assert.ok(typeof source !== "string", String(source));
  const { json } = await refine(
    fakeOf(answer({
      asks: wish,
      cards: [change(1, ...cards.map((blocks) => ({ blocks })))],
    })),
    {
      ...asks("쉽게 설명해 줘", MEMBRANE),
      cards: [{ id: MEMBRANE.id, blocks: source.blocks }],
    },
  );
  return json.error ?? "changed";
};

Deno.test("a line for plainer words adds nothing to a card, against a line for anything else", async () => {
  const BLANK = cloze("바람은 {{c1::고기압}}에서 저기압으로 분다");
  const LONG = text(
    "침식",
    "흐르는 물이나 바람이 지표의 암석과 토양을 깎아 내는 작용",
  );
  const table = (...rows: string[][]) => ({
    type: "table",
    columns: ["구름", "모양"],
    rows,
    blanks: [{ row: 0, column: 1 }],
    spans: [],
  });
  const added: [Row, ...Row[][]][] = [
    [
      text("골짜기 어귀에 쌓인 땅", "선상지"),
      [text("골짜기 어귀에 쌓인 땅", "선상지 (부채 모양의 땅)")],
    ],
    [
      text("골짜기 어귀에 쌓인 땅", "선상지"),
      [text("골짜기 어귀에 쌓인 땅", "부채꼴 땅")],
    ],
    [
      text("골짜기 어귀에 쌓인 땅", "선상지"),
      [text("골짜기 어귀에 쌓인 땅", "선상지. 부채 모양이다")],
    ],
    [LONG, [text("깎임", String(LONG.back))]],
    [LONG, [text("침식", `${LONG.back}. 강가에서 잘 보인다`)]],
    [LONG, [text("침식", `${LONG.back}으로 강가에서 잘 보인다`)]],
    [LONG, [text("침식", "물이나 바람이 땅의 돌과 흙을 2 cm씩 깎는 일")]],
    [LONG, [
      text(
        "침식",
        "흐르는 물이나 바람이 지표(땅 겉)의 암석과 토양을 깎아 내는 작용",
      ),
    ]],
    [LONG, [LONG, text("", "강가에서 잘 보인다")]],
    [LONG, [LONG], [text("침식이 잘 보이는 곳", "강가")]],
    [BLANK, [cloze(`${BLANK.text}. 공기가 무거운 곳에서 나온다`)]],
    [
      table(["권운", "새털"], ["층운", "안개"]),
      [table(["권운", "새털"], ["층운", "안개"], ["적운", "뭉게뭉게"])],
    ],
  ];
  for (const [before, ...cards] of added) {
    const said = JSON.stringify(cards);
    assert.equal(
      await worded("plainer", [before], ...cards),
      "model_error",
      said,
    );
    assert.equal(await worded("other", [before], ...cards), "changed", said);
  }
  const plain: [Row, Row][] = [
    [LONG, text("침식", "물이나 바람이 땅의 돌과 흙을 깎는 일")],
    [LONG, text("침식이란 무엇일까?", String(LONG.back))],
    [
      cloze("기압이 상이한 지역 사이에서 {{c1::바람}}이 발생한다"),
      cloze("기압이 서로 다른 곳 사이에서 {{c1::바람}}이 생긴다"),
    ],
  ];
  for (const [before, after] of plain) {
    assert.equal(
      await worded("plainer", [before], [after]),
      "changed",
      JSON.stringify(after),
    );
  }
});

Deno.test("a line for plainer words shows no answer and loses no limit, against a line for anything else", async () => {
  const CARD = text(
    "물이 가장 무거운 온도를 재는 조건은 무엇인가",
    "압력이 1기압으로 유지될 때",
  );
  for (
    const after of [
      text(String(CARD.back), String(CARD.front)),
      text("물이 무거운 온도를 재는 조건은 무엇인가", String(CARD.back)),
    ]
  ) {
    assert.equal(await worded("plainer", [CARD], [after]), "model_error");
    assert.equal(await worded("other", [CARD], [after]), "changed");
  }
});

Deno.test("a second answer does not take back that the line is for plainer words", async () => {
  const told = change(1, text("골짜기 어귀에 쌓인 땅", "선상지 (부채꼴 땅)"));
  const send = async (first: string) => {
    let calls = 0;
    return (await refine(
      fakeOf(() => ({
        call: calls++ === 0
          ? { asks: first, cards: [change(1, { type: "text" })] }
          : { asks: "other", cards: [told] },
      })),
      asks("쉽게 설명해 줘", card(1, "골짜기 어귀에 쌓인 땅", "선상지")),
    )).json.error ?? "changed";
  };
  assert.equal(await send("plainer"), "model_error");
  assert.equal(await send("other"), "changed");
});

Deno.test("Chinese or Japanese letters a button's card did not have are refused, against those it had or was asked for", async () => {
  const strayed = made("명반응이 일어나는 곳", "틸라코이드 막 (주머니から)");
  const send = async (request: unknown, becomes: unknown) =>
    (await refine(fakeOf(answer({ cards: [change(1, becomes)] })), request))
      .json;
  assert.equal((await send(shorter(MEMBRANE), strayed)).error, "model_error");
  assert.equal(
    (await send(asks("일본어도 써 줘", MEMBRANE), strayed)).changed.length,
    1,
  );
  assert.equal(
    (await send(
      shorter(card(2, "山의 뜻", "메")),
      made("山의 뜻", "메 (산)"),
    )).changed.length,
    1,
  );
});

Deno.test("a new card of several questions is as many cards, and a block alone is a card", async () => {
  const pair = (front: string) => ({ type: "text", front, back: "답" });
  const { json } = await refine(
    fakeOf(answer({
      add: [
        { blocks: [pair("하나"), pair("둘")] },
        pair("셋"),
        {
          blocks: [{ type: "text", front: "넷" }, { type: "text", back: "답" }],
        },
      ],
    })),
    more({ kind: "text", text: "글" }, LIGHT),
  );
  assert.deepEqual(
    json.added.map((one: { blocks: { payload: Row }[] }) =>
      one.blocks.map(({ payload }) => payload.front)
    ),
    [["하나"], ["둘"], ["셋"], ["넷", ""]],
  );
});

Deno.test("no card takes the front of another, against one that keeps its own", async () => {
  const taken = fakeOf(answer({
    cards: [change(2, made("광합성이  일어나는 곳", "틸라코이드 막"))],
  }));
  assert.equal((await refine(taken, shorter(LIGHT, MEMBRANE))).status, 502);
  const own = fakeOf(answer({
    cards: [change(2, made("명반응이  일어나는 곳", EASY))],
  }));
  assert.equal((await refine(own, shorter(LIGHT, MEMBRANE))).status, 200);
});

const many = (count: number, back = "답") =>
  Array.from(
    { length: count },
    (_, index) => card(index + 1, `질문 ${index + 1}`, `${back} ${index + 1}`),
  );
/** Changes every card it is sent. */
const everyCard = ({ turn }: Asked) => ({
  call: {
    cards: turn.cards.map(({ number }) =>
      change(number, made(`질문 ${number}`, `쉬운 답 ${number}`))
    ),
  },
});

Deno.test("a hundred cards are one request in calls of 25, begun beside each other", async () => {
  let running = 0;
  let most = 0;
  const fake = fakeOf(everyCard);
  const inner = fetchOf(fake);
  const cards = many(LIMITS.change.cards);
  const slow: typeof fetch = async (input, init) => {
    if (String(input) !== OPENROUTER_URL) return await inner(input, init);
    most = Math.max(most, ++running);
    await new Promise((resolve) => setTimeout(resolve, 5));
    running--;
    return await inner(input, init);
  };
  const handler = createHandler({
    config: {
      kind: "configured",
      supabaseUrl: URL_BASE,
      anonKey: "anon-key",
      serviceRoleKey: "service-role-key",
    },
    fetch: slow,
    log: () => {},
    keys: { get: () => Promise.resolve("sk-test"), forget: () => {} },
    now: () => 0,
    random: (bytes) => new Uint8Array(bytes),
    resolve: () => Promise.resolve([]),
    timeout: () => new AbortController().signal,
    skills: cardFormSkills(() => 0),
    background: () => {},
    wait: () => Promise.resolve(),
    keepAliveMs: 60_000,
  });
  const response = await handler(
    new Request("http://localhost/assistant/refine", {
      method: "POST",
      headers: { Authorization: "Bearer ada-token" },
      body: JSON.stringify(shorter(...cards)),
    }),
  );
  const json = await response.json();
  assert.equal(fake.asked.length, 4);
  assert.equal(most, 4);
  assert.ok(fake.asked.every(({ turn }) => turn.cards.length === BATCH.cards));
  assert.deepEqual(
    json.changed.map((one: Row) => one.id),
    cards.map((one) => one.id),
  );
  assert.equal(fake.finished.length, 1);
  assert.equal(fake.finished[0]!.model_calls, 4);
  assert.deepEqual(json.refines, { limit: 10, used: 3 });
});

Deno.test("long cards are sent fewer to a call, and one over a call's text alone", async () => {
  const fake = fakeOf(everyCard);
  const long = "가".repeat(BATCH.text / 2 - 20);
  await refine(
    fake,
    shorter(...many(4, long), card(9, "표", "나".repeat(1900)), LIGHT_9),
  );
  assert.deepEqual(
    fake.asked.map(({ turn }) => turn.cards.map(({ number }) => number)),
    [[1, 2], [3, 4], [5, 6]],
  );
});
const LIGHT_9 = { ...LIGHT, id: id(10) };

Deno.test("when some calls fail, what the others changed is answered and the rest is named", async () => {
  const fake = fakeOf((asked) =>
    asked.turn.cards[0]!.number === 1
      ? { status: 500, body: '{"error":{"code":"server_error"}}' }
      : everyCard(asked)
  );
  const cards = many(30);
  const { status, json, logs } = await refine(fake, shorter(...cards));
  assert.equal(status, 200);
  assert.deepEqual(json.not_done, cards.slice(0, 25).map((one) => one.id));
  assert.equal(json.changed.length, 5);
  assert.equal(fake.finished[0]!.changed, true);
  assert.equal(logs[0]!.provider_status, 500);
});

Deno.test("an answer cut at its cap is asked for again in two halves, once", async () => {
  const fake = fakeOf((asked) =>
    asked.turn.cards.length > 5 ? { cut: true } : everyCard(asked)
  );
  const { json } = await refine(fake, shorter(...many(10)));
  assert.deepEqual(fake.asked.map(({ turn }) => turn.cards.length), [10, 5, 5]);
  assert.equal(json.changed.length, 10);
  const always = fakeOf(() => ({ cut: true }));
  const { status } = await refine(always, shorter(...many(10)));
  assert.equal(status, 502);
  assert.equal(always.asked.length, 3);
  assert.equal(always.finished[0]!.outcome, "cut");
});

Deno.test("no call begins once the request's time is nearly out", async () => {
  let time = 0;
  const wrong = answer({ cards: [change(1, made("", ""))] });
  const fake = fakeOf((asked) => {
    time = REFINE_LIMIT_MS - 1_000;
    return wrong(asked);
  });
  const late = await refine(fake, shorter(LIGHT), { now: () => time });
  assert.equal(late.status, 502);
  assert.equal(fake.asked.length, 1);
  assert.equal(fake.finished[0]!.outcome, "time_limit");
  // The control: in time, the same answer is asked for again.
  const early = fakeOf(wrong);
  await refine(early, shorter(LIGHT), { now: () => 0 });
  assert.equal(early.asked.length, 2);
});

Deno.test("the user's line sees the fronts of the cards other calls hold, a button's does not", async () => {
  const cards = many(26);
  const line = fakeOf(answer({ cards: [] }));
  await refine(line, asks("겹치는 카드 빼 줘", ...cards));
  assert.deepEqual(line.asked[0]!.turn.other_cards, [{
    number: 26,
    front: "질문 26",
  }]);
  assert.equal(line.asked[1]!.turn.other_cards!.length, 25);
  const button = fakeOf(answer({ cards: [] }));
  await refine(button, shorter(...cards));
  assert.equal(button.asked[0]!.turn.other_cards, undefined);
});

Deno.test("more adds cards from the material alone, none that repeats a front, and no more than its most", async () => {
  const material = { kind: "text", text: "스트로마에서 캘빈 회로가 일어난다." };
  const fake = fakeOf(answer({
    add: [
      made("광합성이 일어나는 곳", "잎"),
      ...Array.from(
        { length: MAX_ADDED + 5 },
        (_, index) => made(`새 질문 ${index}`, "답"),
      ),
    ],
    cards: [change(1, made("바뀐 것", "답"))],
    remove: [1],
  }));
  const { json } = await refine(fake, more(material, LIGHT));
  assert.deepEqual([json.changed, json.removed], [[], []]);
  assert.equal(json.added.length, MAX_ADDED);
  assert.ok(json.added.every((one: Row) => one.from === null));
  assert.ok(
    json.added.every((one: { blocks: { payload: Row }[] }) =>
      one.blocks[0]!.payload.front !== "광합성이 일어나는 곳"
    ),
  );
  assert.equal(fake.asked[0]!.turn.material, material.text);
});

/** A JPEG of `size` bytes, its one part a scan. */
const jpeg = (size = 64) =>
  btoa("\xff\xd8\xff\xda\0\x02" + "A".repeat(size - 8) + "\xff\xd9");

Deno.test("more reads the photo sent again, with the plan's reading model asked for", async () => {
  const fake = fakeOf(answer({ add: [made("새 질문", "답")] }));
  const { status } = await refine(
    fake,
    more({ kind: "photo", image: jpeg() }, LIGHT),
  );
  assert.equal(status, 200);
  assert.equal(fake.begun[0]!.reads_photo, true);
  assert.ok(
    JSON.stringify(fake.asked[0]!.request).includes(
      `data:image/jpeg;base64,${jpeg()}`,
    ),
  );
  // A call that fails is charged an image's tokens and never its bytes.
  const big = jpeg(3_000_000);
  const failing = fakeOf(() => ({ broken: "no json" }));
  await refine(failing, more({ kind: "photo", image: big }, LIGHT));
  const charged = Number(failing.finished[0]!.input_tokens);
  assert.ok(charged > 4784 && charged < 10_000, `${charged} tokens`);
});

Deno.test("a photo is sent as its pixels alone, and one that is no whole picture is refused with 415 and not sent", async () => {
  const [start, scan] = ["\xff\xd8", "\xff\xda\0\x02A\xff\xd9"];
  const comment = "\xff\xfe\0\x09Halcyon";
  const fake = fakeOf(answer({ add: [made("새 질문", "답")] }));
  const sent = await refine(
    fake,
    more({ kind: "photo", image: btoa(start + comment + scan) }, LIGHT),
  );
  assert.equal(sent.status, 200);
  const asked = JSON.stringify(fake.asked[0]!.request);
  assert.ok(asked.includes(`data:image/jpeg;base64,${btoa(start + scan)}"`));

  const refused = [
    ["a GIF", btoa("GIF89a")],
    ["a JPEG cut off", btoa(start + comment.slice(0, -4))],
    ["no bytes", ""],
  ];
  for (const [what, image] of refused) {
    const fake = fakeOf(answer({ add: [] }));
    const { status, json } = await refine(
      fake,
      more({ kind: "photo", image }, LIGHT),
    );
    assert.deepEqual(
      [status, json],
      [415, { error: "unsupported_type" }],
      what,
    );
    assert.deepEqual([fake.begun.length, fake.asked.length], [0, 0], what);
  }
});

Deno.test("what is no request is a 400, and nothing is begun", async () => {
  const text = { kind: "text", text: "재료" };
  const ok = shorter(LIGHT);
  const bad: [string, unknown][] = [
    ["no JSON", "{"],
    ["no ask", { ...ok, ask: undefined }],
    ["an unknown ask", { ...ok, ask: { kind: "harder" } }],
    ["a blank line", asks("  ", LIGHT)],
    ["no cards", shorter()],
    ["two cards of one id", shorter(LIGHT, LIGHT)],
    ["a card of no id", shorter({ ...LIGHT, id: "1" })],
    ["a block of no shape", shorter({ ...LIGHT, blocks: [{ type: "text" }] })],
    ["an empty list of sets", { ...ok, set_ids: [] }],
    ["a set of no id", { ...ok, set_ids: ["1"] }],
    ["material for another ask", { ...ok, material: text }],
    ["more of a note", { ...more(text, LIGHT), set_ids: undefined }],
    ["more without material", more(undefined, LIGHT)],
    ["blank material", more({ kind: "text", text: " " }, LIGHT)],
    ["a photo not in base64", more({ kind: "photo", image: "a" }, LIGHT)],
  ];
  for (const [what, body] of bad) {
    const fake = fakeOf(answer({ cards: [] }));
    const { status, json } = await refine(fake, body);
    assert.deepEqual([status, json], [400, { error: "bad_request" }], what);
    assert.equal(fake.begun.length, 0, what);
  }
});

Deno.test("what is over a limit is refused with it, and what is at it is taken", async () => {
  const photo = (bytes: number) => ({
    kind: "photo",
    image: jpeg(bytes),
  });
  const long = (over: number) => {
    // Ten cards whose words are [LIMITS.change.text] characters and [over] more.
    const each = LIMITS.change.text / 10;
    return Array.from({ length: 10 }, (_, index) =>
      card(
        index + 1,
        `질문${index}`,
        "가".repeat(each - 3 + (index === 0 ? over : 0)),
      ));
  };
  const cases: [string, number, unknown, unknown][] = [
    [
      "cards",
      LIMITS.change.cards,
      shorter(...many(LIMITS.change.cards)),
      shorter(...many(LIMITS.change.cards + 1)),
    ],
    ["card_text", LIMITS.change.text, shorter(...long(0)), shorter(...long(1))],
    [
      "ask",
      MAX_ASK,
      asks("가".repeat(MAX_ASK), LIGHT),
      asks("가".repeat(MAX_ASK + 1), LIGHT),
    ],
    [
      "material",
      MAX_MATERIAL,
      more({ kind: "text", text: "가".repeat(MAX_MATERIAL) }, LIGHT),
      more({ kind: "text", text: "가".repeat(MAX_MATERIAL + 1) }, LIGHT),
    ],
    [
      "material",
      MAX_PHOTO_BYTES,
      more(photo(MAX_PHOTO_BYTES), LIGHT),
      more(photo(MAX_PHOTO_BYTES + 1), LIGHT),
    ],
    [
      "cards",
      LIMITS.more.cards,
      more({ kind: "text", text: "재료" }, ...many(LIMITS.more.cards)),
      more({ kind: "text", text: "재료" }, ...many(LIMITS.more.cards + 1)),
    ],
  ];
  for (const [what, max, at, over] of cases) {
    const taken = fakeOf(answer({ cards: [], add: [] }));
    assert.equal((await refine(taken, at)).status, 422, `${what} at ${max}`);
    const refused = fakeOf(answer({ cards: [], add: [] }));
    const { status, json } = await refine(refused, over);
    assert.deepEqual([status, json], [413, { error: "too_large", what, max }]);
    assert.equal(refused.begun.length, 0);
  }
});

Deno.test("each refusal of the database is answered by its name, with no model called", async () => {
  const cases: [Row | null, number, Row][] = [
    [null, 503, { error: "not_configured" }],
    [{ verdict: "not_open" }, 403, { error: "not_open" }],
    [{ verdict: "plan_required" }, 403, { error: "plan_required" }],
    [{ verdict: "set_not_found" }, 404, { error: "set_not_found" }],
    [{ verdict: "unavailable" }, 503, { error: "unavailable" }],
    [{ verdict: "busy" }, 429, { error: "busy" }],
    [{ verdict: "month_limit" }, 429, { error: "month_limit" }],
    [{ verdict: "refine_limit", used: 10 }, 429, {
      error: "refine_limit",
      limit: 10,
      used: 10,
    }],
    [{ verdict: "rate_limited", tokens_used: 200_001 }, 429, {
      error: "rate_limited",
      token_budget: 200_000,
      tokens_used: 200_001,
    }],
    [{ verdict: "anything" }, 503, { error: "unavailable" }],
  ];
  for (const [over, code, body] of cases) {
    const fake = fakeOf(answer({ cards: [] }), {
      begin: over === null ? null : { ...STARTED, ...over },
    });
    const { status, json } = await refine(fake, shorter(LIGHT));
    assert.deepEqual([status, json], [code, body]);
    assert.equal(fake.asked.length + fake.finished.length, 0);
  }
  const suspended = fakeOf(answer({}), { suspended: true });
  assert.equal((await refine(suspended, shorter(LIGHT))).status, 403);
  assert.equal(suspended.begun.length, 0);
});

Deno.test("a key gone since is unavailable, and ends the message it began", async () => {
  const fake = fakeOf(answer({}), { keyed: false });
  assert.equal((await refine(fake, shorter(LIGHT))).status, 503);
  assert.deepEqual(
    [fake.finished[0]!.changed, fake.finished[0]!.outcome],
    [false, "model_error"],
  );
});

Deno.test("no text of a card, a request or a material reaches a log or the database, however it ends", async () => {
  // Marks no other text holds, one in each thing the client or the model writes.
  const marks = ["앞면표식", "뒷면표식", "부탁표식", "재료표식", "모델표식"];
  const secret = card(1, "앞면표식", "뒷면표식");
  const line = asks("부탁표식", secret);
  const material = more({ kind: "text", text: "재료표식" }, secret);
  const echo = marks.join(" ");
  const cases: [string, unknown, Reply][] = [
    ["a change", line, {
      call: { cards: [change(1, made("모델표식", "답"))] },
    }],
    ["added cards", material, { call: { add: [made("모델표식", "답")] } }],
    ["no change", line, { call: { cards: [] } }],
    ["arguments of no shape", line, { call: { cards: echo, remove: echo } }],
    ["arguments that are no JSON", line, { raw: `{"cards": ${echo}` }],
    ["a card of no shape", line, {
      call: { cards: [change(1, { blocks: [{ type: echo, front: echo }] })] },
    }],
    ["an unknown number", line, { call: { cards: [{ number: echo }] } }],
    ["words and no call", line, { says: echo }],
    ["a refusal that repeats the request", line, {
      status: 400,
      body: JSON.stringify({ error: { code: echo, message: echo } }),
    }],
    ["a refusal that is no JSON", line, { status: 502, body: echo }],
    ["a stream that is no JSON", line, { broken: echo }],
    ["a stream's own error", material, {
      broken: JSON.stringify({
        type: "error",
        code: echo,
        message: echo,
        error: { code: echo, message: echo },
      }),
    }],
    ["a cut answer", line, { cut: true }],
  ];
  const written: string[] = [];
  const kept = { ...console };
  for (const name of ["log", "error", "warn", "info", "debug"] as const) {
    console[name] = (...args: unknown[]) => {
      written.push(args.map((arg) => Deno.inspect(arg)).join(" "));
    };
  }
  const ran: string[] = [];
  try {
    for (const [what, body, reply] of cases) {
      for (const finishDown of [false, true]) {
        const fake = fakeOf(() => reply, { finishDown });
        const { json, logs } = await refine(fake, body);
        assert.ok(fake.asked.length > 0, what);
        // The model was sent the text, so there was something to leak.
        assert.ok(JSON.stringify(fake.asked[0]!.turn).includes("앞면표식"));
        const left = JSON.stringify([logs, fake.stored]);
        for (const mark of marks) {
          assert.ok(!left.includes(mark), `${what}: ${mark} in a record`);
          if ("error" in json) {
            assert.ok(!JSON.stringify(json).includes(mark), `${what}: ${mark}`);
          }
        }
        assert.equal(logs.length, 1);
      }
      ran.push(what);
    }
    // Refused before a model is called, the text is in no record either.
    for (const body of [`{"cards": "${echo}`, { ...line, cards: echo }]) {
      const fake = fakeOf(answer({}));
      const { json, logs } = await refine(fake, body);
      const left = JSON.stringify([json, logs, fake.stored]);
      assert.ok(!marks.some((mark) => left.includes(mark)));
    }
  } finally {
    Object.assign(console, kept);
  }
  assert.equal(ran.length, cases.length);
  assert.ok(!marks.some((mark) => written.join("\n").includes(mark)));
});
