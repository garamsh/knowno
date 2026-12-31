import { randomUUID } from "node:crypto";

import { expect, test } from "@playwright/test";
import { createServerClient } from "@supabase/ssr";
import { createClient } from "@supabase/supabase-js";

const supabaseUrl = process.env.E2E_SUPABASE_URL;
const supabaseKey = process.env.E2E_SUPABASE_KEY;
// Where to save the page in both themes at 390 and 1280 px, for review; none is taken unless it
// names a directory.
const screenshots = process.env.E2E_SCREENSHOTS;

test.skip(
  !supabaseUrl || !supabaseKey,
  "needs the local Supabase stack scripts/test-web.ts starts, which sets E2E_SUPABASE_URL and E2E_SUPABASE_KEY",
);

test("draws a note's 사진 card at most the thumbnail height, its row no taller than the photo and its answers (#629)", async ({
  page,
  context,
  baseURL,
}) => {
  if (!supabaseUrl || !supabaseKey || !baseURL) throw new Error("skipped above");
  const email = `web-card-list-${randomUUID()}@example.com`;
  const password = "web-card-list-password";
  const cookies = new Map<string, string>();
  const browserSession = createServerClient(supabaseUrl, supabaseKey, {
    cookies: {
      getAll: () => [...cookies].map(([name, value]) => ({ name, value })),
      setAll: (written) => {
        for (const { name, value } of written) cookies.set(name, value);
      },
    },
  });
  const signUp = await browserSession.auth.signUp({ email, password });
  expect(signUp.error).toBeNull();
  await context.addCookies([...cookies].map(([name, value]) => ({ name, value, url: baseURL })));
  const userId = signUp.data.user?.id;

  const phone = createClient(supabaseUrl, supabaseKey, { auth: { persistSession: false } });
  expect((await phone.auth.signInWithPassword({ email, password })).error).toBeNull();
  const deckId = randomUUID();
  const now = Date.now();
  const at = (offset: number) => new Date(now + offset * 1000).toISOString();
  expect(
    (
      await phone.from("decks").insert({
        id: deckId,
        user_id: userId,
        name: "한국사",
        created_at: at(0),
        updated_at: at(0),
      })
    ).error,
  ).toBeNull();
  const kinds: [string, unknown[]][] = [
    [
      "ephemeral",
      [
        {
          type: "senses",
          v: 2,
          id: randomUUID(),
          payload: {
            term: "ephemeral",
            ask: "term",
            senses: [{ labels: [], meaning: "덧없는, 순식간의", examples: [] }],
          },
        },
      ],
    ],
    [
      "조선의 최고 법전은?",
      [
        {
          type: "text",
          v: 3,
          id: randomUUID(),
          payload: { front: "조선의 최고 법전은?", back: "경국대전, 성종 때 완성" },
        },
      ],
    ],
    [
      "태조는 1392년에 조선을 세웠다.",
      [
        {
          type: "text",
          v: 3,
          id: randomUUID(),
          payload: { front: "태조의 건국", back: "이성계" },
        },
        {
          type: "cloze",
          v: 2,
          id: randomUUID(),
          payload: { text: "태조는 {{c1::1392}}년에 조선을 세웠다." },
        },
      ],
    ],
    [
      "세종대왕은 1443년에 훈민정음을 창제했다.",
      [
        {
          type: "cloze",
          v: 2,
          id: randomUUID(),
          payload: { text: "세종대왕은 {{c1::1443}}년에 {{c2::훈민정음}}을 창제했다." },
        },
      ],
    ],
    [
      "조선 전기 왕과 업적",
      [
        {
          type: "text",
          v: 3,
          id: randomUUID(),
          payload: { front: "조선 전기 왕과 업적", back: "" },
        },
        {
          type: "table",
          v: 1,
          id: randomUUID(),
          payload: {
            columns: ["왕", "업적"],
            rows: [
              ["태종", "호패법"],
              ["세종", "훈민정음"],
              ["세조", "직전법"],
              ["성종", "경국대전"],
            ],
            blanks: [0, 1, 2, 3].map((row) => ({ row, column: 1 })),
            spans: [],
          },
        },
      ],
    ],
    [
      "지도",
      [
        {
          type: "image",
          v: 2,
          id: randomUUID(),
          payload: {
            media: randomUUID(),
            width: 3,
            height: 2,
            boxes: [
              { id: randomUUID(), x: 0.1, y: 0.15, w: 0.3, h: 0.2, answer: "한양" },
              { id: randomUUID(), x: 0.55, y: 0.6, w: 0.35, h: 0.2, answer: "개성" },
            ],
          },
        },
      ],
    ],
  ];
  const inserted = await phone.from("cards").insert(
    kinds.map(([key, cells], index) => ({
      id: randomUUID(),
      user_id: userId,
      deck_id: deckId,
      front: cells,
      back: [],
      template: "free",
      template_version: 2,
      card_key: key,
      source: "manual",
      created_at: at(index + 1),
      updated_at: at(index + 1),
    })),
  );
  expect(inserted.error).toBeNull();

  await page.goto(`/decks/${deckId}`);
  await expect(page.getByRole("heading", { name: "한국사", exact: true })).toBeVisible();
  for (const width of [390, 1280]) {
    await page.setViewportSize({ width, height: width === 390 ? 844 : 800 });
    // The 사진 card's row: the one link holding a photo.
    const row = page.locator("a", { has: page.locator("[data-image]") });
    const frame = await row.locator("[data-image]").boundingBox();
    const answers = await row.getByText("한양, 개성").boundingBox();
    const box = await row.boundingBox();
    if (!frame || !answers || !box) throw new Error("the 사진 row is not laid out");
    // The photo at its 3:2, at the thumbnail's 96 px height, or lower where the front's column
    // is narrower than the photo at that height.
    expect(frame.width / frame.height).toBeCloseTo(1.5, 1);
    if (width === 1280) expect(frame.height).toBe(96);
    else expect(frame.height).toBeLessThanOrEqual(96);
    // The answers stand beside the photo, and the row is its padding and the photo alone.
    expect(answers.x).toBeGreaterThan(frame.x + frame.width);
    expect(box.height).toBeCloseTo(12 + frame.height + 12, 0);
    // Every added part's box draws its text at the body size.
    const sizes = await page
      .locator("[data-hidden-box]")
      .evaluateAll((boxes) => boxes.map((box) => getComputedStyle(box).fontSize));
    expect(sizes.length).toBeGreaterThan(0);
    expect(new Set(sizes)).toEqual(new Set(["16px"]));
    if (!screenshots) continue;
    for (const colorScheme of ["light", "dark"] as const) {
      await page.emulateMedia({ colorScheme });
      await page.screenshot({
        path: `${screenshots}/${colorScheme}/web-card-list-${String(width)}.png`,
        fullPage: true,
      });
    }
    await page.emulateMedia({ colorScheme: null });
  }
});

test("comes back to a long note where it was scrolled to, from a card and from another page", async ({
  page,
  context,
  baseURL,
}) => {
  if (!supabaseUrl || !supabaseKey || !baseURL) throw new Error("skipped above");
  const email = `web-card-scroll-${randomUUID()}@example.com`;
  const password = "web-card-list-password";
  const cookies = new Map<string, string>();
  const browserSession = createServerClient(supabaseUrl, supabaseKey, {
    cookies: {
      getAll: () => [...cookies].map(([name, value]) => ({ name, value })),
      setAll: (written) => {
        for (const { name, value } of written) cookies.set(name, value);
      },
    },
  });
  const signUp = await browserSession.auth.signUp({ email, password });
  expect(signUp.error).toBeNull();
  await context.addCookies([...cookies].map(([name, value]) => ({ name, value, url: baseURL })));
  const userId = signUp.data.user?.id;

  const phone = createClient(supabaseUrl, supabaseKey, { auth: { persistSession: false } });
  expect((await phone.auth.signInWithPassword({ email, password })).error).toBeNull();
  const deckId = randomUUID();
  const now = new Date().toISOString();
  expect(
    (
      await phone.from("decks").insert({
        id: deckId,
        user_id: userId,
        name: "긴 노트",
        created_at: now,
        updated_at: now,
      })
    ).error,
  ).toBeNull();
  const inserted = await phone.from("cards").insert(
    Array.from({ length: 40 }, (_, index) => ({
      id: randomUUID(),
      user_id: userId,
      deck_id: deckId,
      front: [
        {
          type: "text",
          v: 3,
          id: randomUUID(),
          payload: { front: `낱말 ${String(index)}`, back: "뜻" },
        },
      ],
      back: [],
      template: "free",
      template_version: 2,
      card_key: `낱말 ${String(index)}`,
      source: "manual",
      // One instant for all would leave their order to their random ids.
      created_at: new Date(Date.parse(now) + index).toISOString(),
      updated_at: now,
    })),
  );
  expect(inserted.error).toBeNull();

  await page.setViewportSize({ width: 390, height: 844 });
  await page.goto(`/decks/${deckId}`);
  const row = page.getByRole("link", { name: /^낱말 20,/ });
  await row.evaluate((element) => {
    element.scrollIntoView({ block: "center" });
  });
  const scrolled = await page.evaluate(() => window.scrollY);
  expect(scrolled).toBeGreaterThan(0);

  await row.click();
  await expect(page.getByRole("dialog", { name: "카드 편집" })).toBeVisible();
  await page.goBack();
  await expect(page.getByRole("dialog")).toHaveCount(0);
  await expect.poll(() => page.evaluate(() => window.scrollY)).toBe(scrolled);

  const notes = page.getByRole("navigation", { name: "주 메뉴" }).last();
  await notes.getByRole("link", { name: "노트", exact: true }).click();
  await expect(page).toHaveURL(`${baseURL}/decks`);
  await page.goBack();
  await expect(row).toBeVisible();
  await expect.poll(() => page.evaluate(() => window.scrollY)).toBe(scrolled);
});

test("starts a cloze near its first blank where its lines would not reach it, and as written where they do", async ({
  page,
  context,
  baseURL,
}) => {
  if (!supabaseUrl || !supabaseKey || !baseURL) throw new Error("skipped above");
  const email = `web-near-blank-${randomUUID()}@example.com`;
  const password = "web-card-list-password";
  const cookies = new Map<string, string>();
  const browserSession = createServerClient(supabaseUrl, supabaseKey, {
    cookies: {
      getAll: () => [...cookies].map(([name, value]) => ({ name, value })),
      setAll: (written) => {
        for (const { name, value } of written) cookies.set(name, value);
      },
    },
  });
  const signUp = await browserSession.auth.signUp({ email, password });
  expect(signUp.error).toBeNull();
  await context.addCookies([...cookies].map(([name, value]) => ({ name, value, url: baseURL })));
  const userId = signUp.data.user?.id;
  const phone = createClient(supabaseUrl, supabaseKey, { auth: { persistSession: false } });
  expect((await phone.auth.signInWithPassword({ email, password })).error).toBeNull();
  const deckId = randomUUID();
  const now = new Date().toISOString();
  expect(
    (
      await phone.from("decks").insert({
        id: deckId,
        user_id: userId,
        name: "빈칸 노트",
        created_at: now,
        updated_at: now,
      })
    ).error,
  ).toBeNull();
  const texts = [
    "아침에 {{c1::사과}}를 먹고 학교에 갔다가 저녁에는 동생과 함께 공원을 천천히 걸었다",
    `아침에 일어나 창문을 열고 물을 마신 다음 ${"가방을 챙겨 학교에 가면서 ".repeat(16)}동생과 함께 길에 떨어진 노란 {{c1::은행잎}}을 주웠다`,
  ];
  expect(
    (
      await phone.from("cards").insert(
        texts.map((text, at) => ({
          id: randomUUID(),
          user_id: userId,
          deck_id: deckId,
          front: [{ type: "cloze", v: 2, payload: { text } }],
          back: [],
          card_key: String(at),
          source: "manual",
          created_at: new Date(Date.parse(now) + at).toISOString(),
          updated_at: now,
        })),
      )
    ).error,
  ).toBeNull();

  await page.setViewportSize({ width: 390, height: 844 });
  await page.goto(`/decks/${deckId}`);
  /** The row's text, and whether the blank of [answer] ends inside what the row shows. */
  const row = (answer: string) =>
    page.locator("[data-blank]", { hasText: answer }).evaluate((blank) => {
      const text = blank.closest(".line-clamp-8");
      if (!text) throw new Error("no cut text around the blank");
      const end = [...blank.getClientRects()].at(-1);
      return {
        text: text.textContent,
        shown: (end?.bottom ?? Infinity) <= text.getBoundingClientRect().bottom + 1,
      };
    });
  await expect(async () => {
    const far = await row("은행잎");
    expect(far.shown).toBe(true);
    expect(far.text).toMatch(/^…\S.* 노란 은행잎을 주웠다$/);
  }).toPass({ timeout: 5_000 });
  const near = await row("사과");
  expect(near.shown).toBe(true);
  expect(near.text).toMatch(/^아침에 사과를/);
  // A row wide enough for the whole sentence shows it from its start.
  await page.setViewportSize({ width: 1280, height: 800 });
  await expect(async () => {
    expect((await row("은행잎")).text).toMatch(/^아침에 일어나/);
  }).toPass({ timeout: 5_000 });
});
