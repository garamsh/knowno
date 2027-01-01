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

/** Signs a fresh account up into [context], on Plus and with exam mode open, with [notes] of one card. */
async function signUp(context: BrowserContext, baseURL: string, notes: string[]) {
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
  const email = `web-exam-${randomUUID()}@example.com`;
  const password = "web-exam-test-password";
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
  const decks = notes.map((name) => ({
    id: randomUUID(),
    user_id: userId,
    name,
    color: "blue",
    visibility: "private",
    created_at: time,
    updated_at: time,
  }));
  expect((await db.from("decks").insert(decks)).error).toBeNull();
  // A card in each: with none, 홈 has no "오늘의 목표" to open the study time's sheet from.
  const cards = await db.from("cards").insert(
    decks.map(({ id, name }) => ({
      id: randomUUID(),
      deck_id: id,
      user_id: userId,
      front: [{ type: "text", v: 3, id: "f", payload: { front: name, back: name } }],
      back: [],
      card_key: name,
      source: "manual",
      template: "free",
      template_version: 2,
      created_at: time,
      updated_at: time,
    })),
  );
  expect(cards.error).toBeNull();
}

// A narrow phone, and a phone with large text, drawn as the browser zoomed in.
const screens = [
  { name: "320 px", width: 320, height: 568 },
  { name: "large text", width: 260, height: 563 },
];

for (const { name, width, height } of screens) {
  test(`the exam sheet, cut off at ${name}, scrolls to its button`, async ({
    page,
    context,
    baseURL,
  }) => {
    if (!baseURL) throw new Error("E2E_BASE_URL names the server");
    await signUp(context, baseURL, ["하나", "둘", "셋", "넷", "다섯"]);
    await page.setViewportSize({ width, height });
    await page.goto("/");
    await page.getByRole("button", { name: "오늘의 목표" }).click();
    const studyTime = page.getByRole("dialog", { name: "하루 학습 시간" });
    await studyTime.getByRole("button", { name: /^시험 모드/ }).click();
    const sheet = page.getByRole("dialog", { name: "시험 모드" });
    const turnOn = sheet.getByRole("button", { name: "시험 모드 켜기" });
    await expect(turnOn).not.toBeInViewport({ ratio: 1 });

    // A wheel, not a scroll by the script, which would move what a user cannot.
    await sheet.getByRole("button", { name: /남음/ }).hover();
    await page.mouse.wheel(0, 2000);

    await expect(turnOn).toBeInViewport({ ratio: 1 });
  });
}
