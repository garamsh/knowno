import { randomUUID } from "node:crypto";

import { type BrowserContext, expect, type Page, test } from "@playwright/test";
import { createServerClient } from "@supabase/ssr";
import { createClient } from "@supabase/supabase-js";

import { untilReacted } from "./until-reacted";

// The local stack scripts/test-web.ts starts, whose URL and publishable key the app was built with.
const url = process.env.E2E_SUPABASE_URL;
const key = process.env.E2E_SUPABASE_KEY;
test.skip(
  !url || !key,
  "needs a throwaway local Supabase stack, which sets E2E_SUPABASE_URL and E2E_SUPABASE_KEY",
);

/** Signs a fresh account up into [context], and returns a client signed in as it. */
async function signUp(context: BrowserContext, baseURL: string) {
  if (!url || !key) throw new Error("skipped without local stack");
  const jar = new Map<string, string>();
  const auth = createServerClient(url, key, {
    cookies: {
      getAll: () => [...jar].map(([cookie, value]) => ({ name: cookie, value })),
      setAll: (cookies) => {
        for (const { name: cookie, value } of cookies) jar.set(cookie, value);
      },
    },
  });
  const email = `web-assistant-${randomUUID()}@example.com`;
  const password = "web-assistant-test-password";
  const signup = await auth.auth.signUp({ email, password });
  expect(signup.error).toBeNull();
  const userId = signup.data.user?.id;
  if (!userId) throw new Error("sign-up returned no fixture user");
  await context.addCookies(
    [...jar].map(([cookie, value]) => ({ name: cookie, value, url: baseURL })),
  );
  const db = createClient(url, key, { auth: { persistSession: false } });
  await db.auth.signInWithPassword({ email, password });
  return { db, userId };
}

const cards = (prefix: string, count: number) =>
  Array.from({ length: count }, (_, index) => ({
    id: `${prefix}${String(index)}`,
    card: {
      blocks: [
        {
          type: "senses",
          term: `word ${prefix}${String(index)}`,
          senses: [{ labels: ["명"], meaning: `뜻 ${String(index)}` }],
        },
      ],
    },
  }));

const proposal = {
  id: "p1",
  kind: "cards",
  deck: { id: null, name: "영단어 1단원" },
  groups: [
    { id: "g1", title: "1단원 단어", format: "senses", cards: cards("a", 3) },
    { id: "g2", title: "1단원 표현", format: "senses", cards: cards("b", 8) },
  ],
};

/**
 * Saves [page] at 390 and 1280 px in both themes, and at 390 px shown at 200%, when E2E_SCREENSHOTS
 * names a directory; at every size nothing reaches past the viewport's right edge, a table or code block
 * wider than its bubble scrolling inside it.
 */
async function capture(page: Page, name: string) {
  const directory = process.env.E2E_SCREENSHOTS;
  await page.addStyleTag({
    content: "*, *::before, *::after { transition: none !important; animation: none !important; }",
  });
  for (const [width, height, zoom] of [
    [390, 844, 1],
    [1280, 900, 1],
    [195, 422, 2],
  ] as const) {
    await page.setViewportSize({ width, height });
    for (const colorScheme of ["light", "dark"] as const) {
      await page.emulateMedia({ colorScheme });
      // What reaches past the viewport's right edge, but for what a box cuts: 홈's scene clips the
      // mountains drawn past the sky's sides, and its own box is still measured, as in home.spec.
      expect(
        await page.evaluate(() =>
          [...document.querySelectorAll<HTMLElement>("body *")]
            .filter((element) => !element.parentElement?.closest("[data-scene]"))
            // A table or a code block wider than its bubble scrolls inside it, and its cells are clipped there.
            .filter((element) => element.closest('[role="region"][aria-label="표"], pre') === null)
            .filter((element) => element.getBoundingClientRect().right > window.innerWidth + 0.5)
            .map((element) => `${element.tagName} ${element.className}`),
        ),
        `${name} at ${String(width)} scrolls sideways`,
      ).toEqual([]);
      if (directory)
        await page.screenshot({
          path:
            zoom === 1
              ? `${directory}/${colorScheme}/web-${name}-${String(width)}.png`
              : `${directory}/200/${colorScheme}/web-${name}-390.png`,
        });
    }
  }
  await page.setViewportSize({ width: 390, height: 844 });
  await page.emulateMedia({ colorScheme: "light" });
}

/** Keeps [turns] in the browser as [owner]'s conversation, as the chat left it. */
async function keep(page: Page, owner: string, turns: object[]) {
  await page.goto("/");
  await page.evaluate(
    (stored) => {
      window.localStorage.setItem("knowno.assistant", stored);
    },
    JSON.stringify({ version: 1, owner, draft: "", turns }),
  );
}

const reply = (id: string, text: string, proposals: object[] = []) => ({
  role: "assistant",
  id,
  text,
  citations: [],
  choice: null,
  ending: "ok",
  proposals,
});

test("offers no chat: 홈 keeps the mascot and makes the first note by hand, and /assistant leads to 홈", async ({
  page,
  context,
  baseURL,
}) => {
  if (!baseURL) throw new Error("E2E_BASE_URL is unset");
  await signUp(context, baseURL);
  await page.setViewportSize({ width: 390, height: 844 });
  await page.goto("/assistant");
  await expect(page).toHaveURL(new URL("/", baseURL).href);
  const create = page.getByRole("button", { name: "새 노트 만들기", exact: true });
  await expect(create).toBeVisible();
  await expect(
    page.locator('main img[src*="/brand/knowno-"], main svg.mascot').first(),
  ).toBeVisible();
  await expect(page.getByRole("link", { name: /말랑이/ })).toHaveCount(0);
  await capture(page, "home-first-run");
  const name = page.getByRole("textbox", { name: "노트 이름", exact: true });
  await untilReacted(
    () => create.click(),
    () => name.isVisible(),
  );

  // With nothing said before, 설정 has no way to it.
  await page.goto("/account");
  await expect(page.getByRole("link", { name: "화면", exact: true })).toBeVisible();
  await expect(page.getByRole("link", { name: "학습", exact: true })).toHaveCount(0);
});

test("opens 지난 대화 from 설정, goes to a note 말랑이 wrote and back to the same place, and clears it", async ({
  page,
  context,
  baseURL,
}) => {
  if (!baseURL) throw new Error("E2E_BASE_URL is unset");
  const { db, userId } = await signUp(context, baseURL);
  const deckId = randomUUID();
  const time = new Date().toISOString();
  const deck = await db.from("decks").insert({
    id: deckId,
    user_id: userId,
    name: "영단어 1단원",
    visibility: "private",
    created_at: time,
    updated_at: time,
  });
  expect(deck.error).toBeNull();
  const many = Array.from({ length: 12 }, (_, index) => [
    { role: "user", id: `u${String(index)}`, text: `질문 ${String(index)}` },
    reply(`r${String(index)}`, `답 ${String(index)} `.repeat(30)),
  ]).flat();
  const added = {
    proposal: { ...proposal, deck: { id: deckId, name: "영단어 1단원" } },
    checked: { g1: ["a0", "a1", "a2"], g2: [] },
    added: { deck: { id: deckId, name: "영단어 1단원" }, count: 3 },
  };
  const ready = {
    ...added,
    added: null,
    checked: { g1: ["a0", "a1", "a2"], g2: cards("b", 8).map((card) => card.id) },
  };
  await keep(page, userId, [
    // The note's shortcut mid-list, so the place kept is not the list's end.
    ...many.slice(0, 12),
    reply("added", "3장을 넣었어요.", [added]),
    ...many.slice(12),
    reply("ready", "만들어 뒀어요.", [ready]),
  ]);

  await page.setViewportSize({ width: 390, height: 844 });
  await page.goto("/account");
  await page.getByRole("link", { name: "학습", exact: true }).click();
  const way = page.getByRole("link", { name: "말랑이와 지난 대화", exact: true });
  await expect(way).toBeVisible();
  await capture(page, "account-past-chat");
  await way.click();
  await expect(page).toHaveURL(/\/account\/conversation$/);
  await expect(page.getByRole("button", { name: "11장 추가", exact: true })).toBeVisible();
  await expect(page.getByRole("textbox")).toHaveCount(0);
  await capture(page, "past-chat-proposal");
  const shortcut = page.getByRole("link", { name: /영단어 1단원.*카드 3장/ });
  await shortcut.scrollIntoViewIfNeeded();
  await capture(page, "past-chat-added");
  await shortcut.scrollIntoViewIfNeeded();
  const list = page.locator("ol[aria-label='대화']").locator("..");
  const kept = await list.evaluate((element) => element.scrollTop);
  // Control: the place is the reader's, not the list's end the chat opens at.
  expect(kept).toBeLessThan(
    (await list.evaluate((element) => element.scrollHeight - element.clientHeight)) - 100,
  );
  await expect
    .poll(() => page.evaluate(() => window.sessionStorage.getItem("knowno.assistant.scroll")))
    .toBe(String(kept));
  await shortcut.click();
  await expect(page).toHaveURL(new RegExp(`/decks/${deckId}$`));
  await page.goBack();
  await expect.poll(() => list.evaluate((element) => element.scrollTop)).toBe(kept);

  await page.getByRole("button", { name: "대화 메뉴" }).click();
  await page.getByRole("menuitem", { name: "대화 지우기" }).click();
  await page.getByRole("dialog").getByRole("button", { name: "지우기" }).click();
  await expect(page).toHaveURL(/\/account$/);
  await expect(way).toHaveCount(0);
});

test("draws a Markdown reply in a bubble in both themes, its wide table scrolling inside it and its link opening a new tab", async ({
  page,
  context,
  baseURL,
}) => {
  if (!baseURL) throw new Error("E2E_BASE_URL is unset");
  const { userId } = await signUp(context, baseURL);
  const wide = `| ${Array.from({ length: 12 }, (_, index) => `열 ${String(index)} 아주 긴 제목`).join(" | ")} |`;
  const rule = `| ${Array.from({ length: 12 }, () => "---").join(" | ")} |`;
  const row = `| ${Array.from({ length: 12 }, (_, index) => `값 ${String(index)}`).join(" | ")} |`;
  await keep(page, userId, [
    reply(
      "markdown",
      [
        "## 정리",
        "",
        "**굵게** 그리고 `코드`, [문서](https://example.com/doc)",
        "",
        "- 하나",
        "  - 안쪽",
        "",
        wide,
        rule,
        row,
      ].join("\n"),
    ),
  ]);

  await page.setViewportSize({ width: 390, height: 844 });
  await page.goto("/account/conversation");
  await expect(page.getByRole("columnheader", { name: "열 0 아주 긴 제목" })).toBeAttached();
  const link = page.getByRole("link", { name: "문서" });
  await expect(link).toHaveAttribute("target", "_blank");
  await expect(link).toHaveAttribute("rel", "noopener noreferrer");

  const region = page.getByRole("region", { name: "표" });
  // The bubble is the bordered surface that holds the Markdown's wrapper, which holds the table's region.
  const bubble = region.locator("xpath=ancestor::div[contains(@class, 'bg-surface')][1]");
  // The table is wider than its bubble and scrolls there, the page not at all.
  const sizes = await region.evaluate((element) => ({
    scroll: element.scrollWidth,
    client: element.clientWidth,
    overflowX: getComputedStyle(element).overflowX,
    regionRight: element.getBoundingClientRect().right,
    bubbleRight: element.parentElement?.getBoundingClientRect().right ?? Infinity,
    window: window.innerWidth,
  }));
  expect(sizes.scroll).toBeGreaterThan(sizes.client);
  expect(sizes.overflowX).toBe("auto");
  expect(sizes.regionRight).toBeLessThanOrEqual(sizes.bubbleRight);
  expect(sizes.bubbleRight).toBeLessThanOrEqual(sizes.window);

  // The bubble is the surface under the hairline, in each theme, and not the ground behind it.
  const paint = (colorScheme: "light" | "dark") =>
    page.emulateMedia({ colorScheme }).then(() =>
      bubble.evaluate((element) => ({
        bubble: getComputedStyle(element).backgroundColor,
        ground: getComputedStyle(document.body).backgroundColor,
        text: getComputedStyle(element).color,
      })),
    );
  const light = await paint("light");
  const dark = await paint("dark");
  // theme.md's surface: #FFFFFF light, #232F4E dark.
  expect(light.bubble).toBe("rgb(255, 255, 255)");
  expect(dark.bubble).toBe("rgb(35, 47, 78)");
  expect(light.bubble).not.toBe(light.ground);
  expect(dark.bubble).not.toBe(dark.ground);
  expect(light.bubble).not.toBe(dark.bubble);
  expect(light.text).not.toBe(dark.text);
  await capture(page, "past-chat-markdown");
});
