import { randomUUID } from "node:crypto";

import { type BrowserContext, expect, test } from "@playwright/test";
import { createServerClient } from "@supabase/ssr";
import { createClient } from "@supabase/supabase-js";

import { database, putOnPlus, runSql } from "./database";

// The local stack scripts/test-web.ts starts, whose URL and publishable key the app was built with.
const url = process.env.E2E_SUPABASE_URL;
const key = process.env.E2E_SUPABASE_KEY;
test.skip(
  !url || !key || !database,
  "needs a throwaway local Supabase stack, which sets E2E_SUPABASE_URL, E2E_SUPABASE_KEY and E2E_DB_CONTAINER",
);

/**
 * Signs a fresh account up into [context] with a card to study and an exam on it, so 홈 draws the
 * most it draws under the day's goal.
 */
async function signUpWithAnExam(context: BrowserContext, baseURL: string) {
  if (!url || !key) throw new Error("skipped without local stack");
  const jar = new Map<string, string>();
  const auth = createServerClient(url, key, {
    cookies: {
      getAll: () => [...jar].map(([name, value]) => ({ name, value })),
      setAll: (cookies) => {
        for (const { name, value } of cookies) jar.set(name, value);
      },
    },
  });
  const email = `web-small-home-${randomUUID()}@example.com`;
  const password = "web-small-home-test-password";
  const signup = await auth.auth.signUp({ email, password });
  expect(signup.error).toBeNull();
  const userId = signup.data.user?.id;
  if (!userId) throw new Error("sign-up returned no fixture user");
  await context.addCookies([...jar].map(([name, value]) => ({ name, value, url: baseURL })));
  runSql(`insert into private.exam_mode_early (user_id) values ('${userId}')`);
  putOnPlus(userId);
  const db = createClient(url, key, { auth: { persistSession: false } });
  await db.auth.signInWithPassword({ email, password });
  const time = new Date().toISOString();
  const deck = { id: randomUUID(), user_id: userId, name: "영단어", visibility: "private" };
  expect(
    (await db.from("decks").insert({ ...deck, created_at: time, updated_at: time })).error,
  ).toBeNull();
  const front = [{ type: "text", v: 3, id: "f", payload: { front: "candid", back: "솔직한" } }];
  expect(
    (
      await db.from("cards").insert({
        id: randomUUID(),
        deck_id: deck.id,
        user_id: userId,
        front,
        back: [],
        card_key: "candid",
        source: "manual",
        template: "free",
        template_version: 2,
        created_at: time,
        updated_at: time,
      })
    ).error,
  ).toBeNull();
  const examDate = new Date(Date.now() + 30 * 86_400_000).toISOString().slice(0, 10);
  expect(
    (await db.rpc("save_exam", { exam_date: examDate, deck_ids: [deck.id], updated_at: time }))
      .error,
  ).toBeNull();
}

test("keeps 공부하기 whole above the tab bar on a small phone, with an exam's line", async ({
  page,
  context,
  baseURL,
}) => {
  if (!baseURL) throw new Error("E2E_BASE_URL names the server");
  await signUpWithAnExam(context, baseURL);
  await page.setViewportSize({ width: 320, height: 568 });
  await page.goto("/");
  const start = page.getByRole("link", { name: "공부하기", exact: true });
  // The drawing that moves: the still image the server draws is replaced by it once the page sees
  // the mascot on screen, and one measured as it is replaced has no box.
  const mascot = page.locator("svg.size-mascot-hero[data-motion]").filter({ visible: true });
  const tabs = page.getByRole("navigation", { name: "주 메뉴" }).filter({ visible: true });
  await expect(page.getByText(/시험까지 \d+일/)).toBeVisible();

  for (const [width, height] of [
    [320, 568],
    [360, 640],
  ] as const) {
    await page.setViewportSize({ width, height });
    const at = `at ${String(width)} × ${String(height)}`;
    await expect(start, at).toBeVisible();
    await expect(mascot, at).toBeVisible();
    await expect(tabs, at).toBeVisible();
    const [button, drawn, tabBar] = await Promise.all([
      start.boundingBox(),
      mascot.boundingBox(),
      tabs.boundingBox(),
    ]);
    if (!button || !drawn || !tabBar) throw new Error(`홈 is not all drawn ${at}`);
    expect.soft(drawn.height, at).toBe(68);
    // The button stands on an edge 7 px under it.
    expect.soft(button.y + button.height + 7, at).toBeLessThanOrEqual(tabBar.y);
    expect
      .soft(await page.evaluate(() => document.documentElement.scrollHeight - innerHeight), at)
      .toBeLessThanOrEqual(0);
  }
});
