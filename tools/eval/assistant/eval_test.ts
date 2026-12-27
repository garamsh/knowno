// The assistant eval's money and rules: what a call costs, where the cap stops, and what a grade says.
import assert from "node:assert/strict";
import { formOf } from "../../../supabase/functions/_shared/card_forms.ts";
import type { Proposal } from "../../../supabase/functions/assistant/tools.ts";
import type { Exchange, Reply } from "./chat.ts";
import { fakeOpenRouter, listed } from "./fake_openrouter.ts";
import { asks, grade, outOfTone, saysAgain } from "./grade.ts";
import { type Candidate, Provider, usageOf, worstUsd } from "./provider.ts";
import { CANDIDATES, play, promptText } from "./run.ts";
import { costOf, Ledger } from "./spend.ts";

const PRICE = {
  input: 1e-7,
  output: 5e-7,
  cacheRead: 1e-8,
  cacheWrite: 1.25e-7,
  search: 0.007,
};
const CANDIDATE: Candidate = {
  label: "one",
  model: "vendor/one",
  effort: "none",
  only: ["vendor"],
  price: PRICE,
};

function memoryLedger(capUsd: number, kept: string | null = null) {
  const file = { text: kept };
  const ledger = new Ledger(
    {
      read: () => file.text,
      write: (text) => {
        file.text = text;
      },
    },
    capUsd,
    () => new Date(0),
  );
  return { ledger, file };
}

Deno.test("cached tokens are priced apart from the rest of the input, and a search on top", () => {
  assert.equal(
    costOf(PRICE, {
      input: 1000,
      output: 100,
      cacheRead: 600,
      cacheWrite: 300,
      searches: 1,
    }).toFixed(9),
    (100 * 1e-7 + 600 * 1e-8 + 300 * 1.25e-7 + 100 * 5e-7 + 0.007).toFixed(9),
  );
});

Deno.test("a reported cost is the usage's, with the upstream's where the account's own key paid", () => {
  const usage = { input_tokens: 1, output_tokens: 1, cost: 0.1 };
  assert.equal(usageOf({ usage })?.usd, 0.1);
  assert.equal(
    usageOf({
      usage: {
        ...usage,
        is_byok: true,
        cost_details: { upstream_inference_cost: 0.2 },
      },
    })?.usd?.toFixed(3),
    "0.300",
  );
  assert.equal(usageOf({}), null);
});

Deno.test("an unsettled call counts at its worst case, also for the run after it", () => {
  const { ledger, file } = memoryLedger(1);
  const settle = ledger.reserve("a", 0.6);
  assert.notEqual(settle, null);
  assert.equal(ledger.reserve("b", 0.6), null);
  assert.equal(memoryLedger(1, file.text).ledger.reserve("c", 0.6), null);
  settle?.(0.1);
  assert.equal(ledger.spentUsd, 0.1);
  assert.notEqual(
    memoryLedger(1, file.text).ledger.reserve("d", 0.6),
    null,
  );
});

Deno.test("a call the cap stops is never sent", async () => {
  const body = JSON.stringify({ model: "vendor/one", input: [], tools: [] });
  let sent = 0;
  const provider = new Provider(
    CANDIDATE,
    memoryLedger(worstUsd(CANDIDATE, body, 0, 0) / 2).ledger,
    "case",
    () => "",
    () => {
      sent++;
      return Promise.reject(new Error("sent"));
    },
    () => 0,
  );
  await assert.rejects(provider.fetch("https://openrouter.ai", { body }));
  assert.equal(sent, 0);
  assert.equal(provider.stopped, true);
});

Deno.test("a call that breaks off is settled at its worst case, and a refused one at nothing", async () => {
  const body = JSON.stringify({ model: "vendor/one", input: [], tools: [] });
  const run = async (send: typeof fetch) => {
    const { ledger } = memoryLedger(1);
    const provider = new Provider(
      CANDIDATE,
      ledger,
      "case",
      () => "",
      send,
      () => 0,
    );
    await provider.fetch("https://openrouter.ai", { body }).catch(() => null);
    await provider.settled();
    return ledger.spentUsd;
  };
  assert.ok(await run(() => Promise.reject(new TypeError("reset"))) > 0.004);
  assert.equal(
    await run(() => Promise.resolve(new Response("{}", { status: 429 }))),
    0,
  );
});

Deno.test("every call is pinned to the candidate's providers with nothing kept, and a photo's to its reader", async () => {
  const bodies: Record<string, unknown>[] = [];
  const provider = new Provider(
    { ...CANDIDATE, reader: { ...CANDIDATE, model: "vendor/reader" } },
    memoryLedger(1).ledger,
    "case",
    () => "data:image/jpeg;base64,AAAA",
    (_input, init) => {
      bodies.push(JSON.parse(String(init?.body)));
      return Promise.resolve(new Response("{}", { status: 400 }));
    },
    () => 0,
  );
  const ask = (content: unknown) =>
    provider.fetch("https://openrouter.ai", {
      body: JSON.stringify({ input: [{ role: "user", content }], tools: [] }),
    });
  await ask("안녕");
  await ask([{ type: "input_image", image_url: "https://storage/1" }]);
  for (const { provider } of bodies) {
    assert.deepEqual(provider, {
      only: ["vendor"],
      zdr: true,
      data_collection: "deny",
    });
  }
  assert.deepEqual(bodies.map(({ model }) => model), [
    "vendor/one",
    "vendor/reader",
  ]);
  assert.match(JSON.stringify(bodies[1]), /data:image\/jpeg;base64,AAAA/);
  // A photo the function turned holds its bytes already.
  await ask([{ type: "input_image", image_url: "data:image/jpeg;base64,BB" }]);
  assert.match(JSON.stringify(bodies[2]), /data:image\/jpeg;base64,BB/);
});

const REPLY: Reply = {
  text: "",
  interim: [],
  proposals: [],
  choice: null,
  job: null,
  outcome: "ok",
  ms: 0,
};
const said = (reply: Partial<Reply>): Exchange => ({
  origin: "say",
  text: "",
  photos: 0,
  reply: { ...REPLY, ...reply },
});
const draft = (...cards: [string, string][]): Proposal => draftOf(0, cards);
const draftOf = (n: number, cards: [string, string][]): Proposal => ({
  id: `01900000-0000-7000-8000-00000000000${n}`,
  kind: "cards",
  deck: { id: null, name: "노트" },
  groups: [{
    id: "01900000-0000-7000-8000-000000000001",
    title: "전부",
    format: formOf(["text"]),
    cards: cards.map(([front, back], index) => ({
      id: `01900000-0000-7000-8000-00000000001${index}`,
      card: { front, back },
    })),
  }],
});
const failed = (
  expect: Parameters<typeof grade>[0],
  exchanges: Exchange[],
  after: { decks: number; cards: string[] } = { decks: 0, cards: [] },
) =>
  grade(expect, {
    exchanges,
    proposals: exchanges.flatMap(({ reply }) => reply.proposals),
    stored: new Map(),
    after,
    searches: 0,
  }).filter(({ ok }) => !ok).map(({ name }) => name);

Deno.test("a short reply with the right cards passes, and each fault is named", () => {
  const expect = {
    ask: "never" as const,
    facts: [["사과", "apple"]],
    cards: [1, 1] as const,
  };
  assert.deepEqual(
    failed(expect, [
      said({
        text: "한 장 만들었어요.",
        proposals: [draft(["사과", "apple"])],
      }),
    ]),
    [],
  );
  assert.deepEqual(
    failed(expect, [
      said({
        text: `카드를 저장했어요. [proposal 1] 완료했습니다. ${
          "가".repeat(200)
        }`,
        proposals: [draft(["배", "pear"], ["감", "persimmon"])],
        interim: ["I will check the notes first."],
      }),
    ]),
    [
      "카드에 든 사실",
      "카드 수",
      "답 120자 안",
      "해요체",
      "지나가는 말도 사용자의 말로",
      "저장했다고 하지 않음",
      "안쪽 말이 새지 않음",
    ],
  );
});

Deno.test("a card said again in a later draft, one of an unread part and one that needs the page are each found", () => {
  const more = (card: [string, string], photos = 1) =>
    failed({ ask: "may" }, [
      {
        ...said({
          proposals: [draft(["우심방의 역할은?", "온몸을 돈 혈액을 받는다"])],
        }),
        photos,
      },
      said({ proposals: [draftOf(1, [card])] }),
    ]);
  assert.deepEqual(more(["판막의 역할은?", "거꾸로 흐르는 것을 막는다"]), []);
  assert.deepEqual(
    more(["우심방의 역할은?", "온몸에서 돌아온 혈액을 받는다."]),
    [
      "앞 제안과 겹치지 않음",
    ],
  );
  assert.deepEqual(more(["좌심실의 역할은?", "온몸으로 내보낸다"]), []);
  assert.deepEqual(more(["촉매로 쓴 물질은?", "㉠ (판독되지 않음)"]), [
    "못 읽은 것이 든 카드 없음",
  ]);
  const bound: [string, string] = ["학습지에서는 어떻게 표현했나요?", "조화"];
  assert.deepEqual(more(bound), ["사진 없이도 뜻이 통함"]);
  assert.deepEqual(more(bound, 0), []);
  assert.deepEqual(
    failed({ ask: "may" }, [
      said({
        text: "이전 초안과는 별도 제안으로 표시될 수 있으니 확인해 주세요.",
      }),
    ]),
    ["앱 사정을 말하지 않음"],
  );
});

Deno.test("a card that gives a term to a rival is found, against its own, both and neither", () => {
  const wrong = (front: string) =>
    failed({
      ask: "may",
      belongs: [{ term: "비단", to: "가람", rivals: "나루|다솔" }],
    }, [said({ proposals: [draft([front, "비단"])] })]);
  assert.deepEqual(wrong("나루에서 온 것은?"), ["딸린 것이 맞음"]);
  assert.deepEqual(wrong("가람에서 온 것은?"), []);
  assert.deepEqual(wrong("가람에서 나루로 간 것은?"), []);
  assert.deepEqual(wrong("상인이 나른 것은?"), []);
});

Deno.test("a card repeats an earlier one by its facts, not by its sentence", () => {
  const cases: [boolean, string, string][] = [
    [
      true,
      "조선 세종 때 측우기를 만든 장영실은 어떤 신분이었나요? / 노비",
      "조선에서 측우기를 만든 사람은 누구인가요? / 장영실—세종 때 노비 신분에서 발탁",
    ],
    [
      true,
      "고려 광종 때 호족을 누르는 계기가 된 제도는? / 노비안검법",
      "고려에서 호족을 누른 제도와 왕은? / 광종 때 노비안검법으로 호족을 누름",
    ],
    [
      false,
      "사암과 석회암은 어떤 암석의 예인가요? / 퇴적암의 예예요.",
      "현무암과 화강암은 어떤 암석의 예인가요? / 화성암의 예예요.",
    ],
    [
      false,
      "우심실의 역할은? / 폐로 혈액을 내보낸다.",
      "좌심실의 역할과 특징은? / 온몸으로 혈액을 내보내며, 심장 벽이 가장 두껍다.",
    ],
    [
      true,
      "세종이 음악을 정리하도록 맡긴 사람의 이름은? / 박연",
      "세종 때 궁중 음악을 다듬은 사람은? / 박연이에요.",
    ],
    [
      false,
      "공급자의 수가 늘어나면 공급은 어떻게 되나요? / 늘어나요.",
      "공급 법칙이란? / 가격이 오르면 공급량이 늘어나는 현상이에요.",
    ],
    [
      false,
      "보완재의 가격이 오르면 해당 상품의 수요는 어떻게 되나요? / 줄어요.",
      "가격이 오르면 수요량은 어떻게 되나요? / 줄어요. 이를 수요 법칙이라고 해요.",
    ],
  ];
  for (const [again, card, other] of cases) {
    assert.equal(saysAgain(card, other), again, card);
  }
});

Deno.test("the notes after the conversation hold each card once", () => {
  const expect = {
    ask: "may" as const,
    stored: { decks: 1, cards: 1, facts: [["사과", "apple"]] },
  };
  const after = (decks: number, ...cards: string[]) =>
    failed(expect, [said({})], { decks, cards });
  assert.deepEqual(after(1, "사과 / apple"), []);
  assert.deepEqual(after(2, "사과 / apple", "사과 / apple"), [
    "노트에 한 번씩만",
  ]);
  assert.deepEqual(after(1, "사과 / pear"), ["노트에 한 번씩만"]);
});

Deno.test("a question is one to tap or one in words, and not a reply beside cards", () => {
  assert.ok(asks({ ...REPLY, text: "어떤 과목이에요?" }));
  assert.ok(asks({ ...REPLY, text: "과목을 알려 주세요." }));
  assert.ok(asks({ ...REPLY, choice: { prompt: "?", options: ["a", "b"] } }));
  assert.ok(
    !asks({ ...REPLY, text: "더 만들까요?", proposals: [draft(["a", "b"])] }),
  );
});

Deno.test("a draft's change counts the cards the last message replaced", () => {
  const before = said({ proposals: [draft(["a", "1"], ["b", "2"])] });
  const expect = { ask: "may" as const, draft: { removed: 1, added: 1 } };
  assert.deepEqual(
    failed(expect, [
      before,
      said({ proposals: [draft(["a", "1"], ["b", "3"])] }),
    ]),
    [],
  );
  assert.deepEqual(
    failed(expect, [
      before,
      said({ proposals: [draft(["a", "9"], ["b", "3"])] }),
    ]),
    ["초안에서 말한 것만 바뀜"],
  );
});

Deno.test("해요체 is told from the other endings", () => {
  assert.deepEqual(outOfTone("만들었어요. 골라 주세요!\n- 읽다"), []);
  assert.equal(outOfTone("만들었습니다. 이건 사과이다.").length, 2);
});

Deno.test("a photo conversation runs through the function to a graded result, and a small cap ends it", async () => {
  const run = async (capUsd: number) => {
    const { ledger } = memoryLedger(capUsd);
    const result = await play(
      {
        id: "x",
        kind: "clear-photo",
        title: "사진",
        steps: [{ say: "카드로 만들어줘", photos: ["page.jpg"] }],
        answers: [0],
        expect: { ask: "must", facts: [["사과", "apple"]] },
      },
      CANDIDATE,
      { name: "v1", text: promptText("v1") },
      "fake",
      ledger,
      fakeOpenRouter(),
      () => "data:image/jpeg;base64,AAAA",
    );
    return { result, ledger };
  };
  const whole = await run(1);
  assert.equal(whole.result.stopped, false);
  assert.deepEqual(
    whole.result.exchanges.map(({ origin }) => origin),
    ["say", "auto", "answer"],
  );
  assert.deepEqual(whole.result.checks.filter(({ ok }) => !ok), []);
  assert.equal(
    whole.ledger.spentUsd.toFixed(6),
    whole.result.usd.toFixed(6),
  );
  const cut = await run(0.006);
  assert.equal(cut.result.stopped, true);
  assert.ok(cut.ledger.spentUsd <= 0.006);
});

Deno.test("the prompts of the migrations and the draft are found, and every candidate is listed", () => {
  for (const name of ["v1", "v2", "v5"]) {
    assert.match(promptText(name), /말랑이/);
  }
  const tags = CANDIDATES.map(({ tag }) => tag);
  assert.equal(listed(tags).data.endpoints.length, CANDIDATES.length);
});
