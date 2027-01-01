import { randomUUID } from "node:crypto";

import { type BrowserContext, expect, type Page, test } from "@playwright/test";
import { createServerClient } from "@supabase/ssr";

const supabaseUrl = process.env.E2E_SUPABASE_URL;
const supabaseKey = process.env.E2E_SUPABASE_KEY;

const headline = "잊을 때쯤 다시 보여 드립니다";
/** A sentence of the intro page alone, as the server writes it in the HTML. */
const sentence = "단어장을 찍으면 카드가 됩니다";
/** What only 홈's HTML holds: the shell's skip link. */
const shell = "본문으로 건너뛰기";

const introHeading = (page: Page) =>
  page.getByRole("heading", { level: 1, name: headline, exact: true });
const homeMenu = (page: Page) => page.getByRole("navigation", { name: "주 메뉴", exact: true });

test.describe("without a session", () => {
  for (const [reader, userAgent] of [
    ["a page load", undefined],
    ["a crawler", "Mozilla/5.0 (compatible; Googlebot/2.1; +http://www.google.com/bot.html)"],
  ] as const) {
    test(`/ answers ${reader} with the intro page, listed and kept by no cache`, async ({
      request,
    }) => {
      const options = {
        maxRedirects: 0,
        ...(userAgent && { headers: { "user-agent": userAgent } }),
      };
      const response = await request.get("/", options);
      expect(response.status()).toBe(200);
      expect(response.headers()["cache-control"]).toMatch(/^private,.*no-store/);
      expect(response.headers()["x-robots-tag"]).toBeUndefined();
      const html = await response.text();
      expect(html).toContain(sentence);
      expect(html).toContain('<meta name="robots" content="index, follow"/>');
      expect(html).not.toContain("noindex");
      expect(html).toMatch(/<link rel="canonical" href="https:\/\/knowno\.app\/?"\/>/);
      expect(html).toContain('content="https://knowno.app/share.png"');

      const head = await request.head("/", options);
      expect(head.status()).toBe(200);
      expect(head.headers()["cache-control"]).toBe(response.headers()["cache-control"]);

      // Control: another page still names itself unlisted.
      expect(await (await request.get("/login")).text()).toContain("noindex");
    });
  }

  test("the picture of a shared link is served", async ({ request }) => {
    const response = await request.get("/share.png", { maxRedirects: 0 });
    expect(response.status()).toBe(200);
    expect(response.headers()["content-type"]).toBe("image/png");
  });

  test("/intro moves to /, the page's one address", async ({ page }) => {
    await page.goto("/intro");
    await expect(page).toHaveURL(/:\d+\/$/);
    await expect(introHeading(page)).toBeVisible();
  });

  test("the client router's moves and prefetches of / get /login, not the intro page", async ({
    page,
  }) => {
    await page.goto("/");
    for (const headers of [{ rsc: "1" }, { rsc: "1", "next-router-prefetch": "1" }]) {
      const answer = await page.evaluate(
        async (sent) => {
          const response = await fetch("/", { headers: sent });
          return { url: response.url, body: await response.text() };
        },
        headers as Record<string, string>,
      );
      expect(new URL(answer.url).pathname).toBe("/login");
      expect(answer.body).not.toContain(sentence);
    }
  });

  test("leads to /login by keyboard, and back from a legal page", async ({ page }) => {
    await page.goto("/");
    await page.keyboard.press("Tab");
    await expect(page.getByRole("link", { name: "로그인", exact: true })).toBeFocused();
    await page.keyboard.press("Tab");
    await expect(
      page.getByRole("link", { name: "무료로 시작하기", exact: true }).first(),
    ).toBeFocused();
    await page.keyboard.press("Enter");
    await expect(page).toHaveURL(/\/login$/);

    await page.goto("/terms");
    await page.getByRole("link", { name: "처음으로", exact: true }).click();
    await expect(introHeading(page)).toBeVisible();
  });

  test("scrolls sideways at no width, a phone's at 200% included, in either theme", async ({
    page,
  }) => {
    for (const colorScheme of ["light", "dark"] as const) {
      await page.emulateMedia({ colorScheme });
      for (const width of [195, 320, 390, 820, 1280, 1920]) {
        await page.setViewportSize({ width, height: 844 });
        await page.goto("/");
        await expect(introHeading(page)).toBeVisible();
        const over = await page.evaluate(
          () => document.documentElement.scrollWidth - document.documentElement.clientWidth,
        );
        expect({ colorScheme, width, over }).toEqual({ colorScheme, width, over: 0 });
      }
    }
  });

  test("the mascot moves, and holds still under reduced motion", async ({ page }) => {
    const hero = page.getByRole("img", { name: "외운 말들을 떠올리는 말랑이", exact: true });
    await page.goto("/");
    await expect(hero.locator("svg.mascot[data-motion]")).toBeVisible();

    await page.emulateMedia({ reducedMotion: "reduce" });
    await page.goto("/");
    await expect(hero.locator('img[src="/brand/knowno-thinking.svg"]')).toBeVisible();
    await expect(hero.locator("svg.mascot")).toHaveCount(0);
  });
});

test.describe("without JavaScript", () => {
  test.use({ javaScriptEnabled: false });

  test("the page reads whole and leads to /login", async ({ page }) => {
    await page.goto("/");
    await expect(introHeading(page)).toBeVisible();
    await expect(page.getByText("매달 무료로 써 보기", { exact: true })).toBeVisible();
    await page.getByRole("link", { name: "로그인", exact: true }).click();
    await expect(page).toHaveURL(/\/login$/);
  });
});

test.describe("around a session", () => {
  test.skip(
    !supabaseUrl || !supabaseKey,
    "needs the local Supabase stack scripts/test-web.ts starts, which sets E2E_SUPABASE_URL and E2E_SUPABASE_KEY",
  );

  /** Signs a new user up, and returns the session's cookies. */
  async function session() {
    if (!supabaseUrl || !supabaseKey) throw new Error("skipped above");
    const cookies = new Map<string, string>();
    const client = createServerClient(supabaseUrl, supabaseKey, {
      cookies: {
        getAll: () => [...cookies].map(([name, value]) => ({ name, value })),
        setAll: (written) => {
          for (const { name, value } of written) cookies.set(name, value);
        },
      },
    });
    const { error } = await client.auth.signUp({
      email: `web-intro-${randomUUID()}@example.com`,
      password: "web-intro-password",
    });
    expect(error).toBeNull();
    return [...cookies].map(([name, value]) => ({ name, value }));
  }

  const signIn = async (context: BrowserContext, url: string) => {
    await context.addCookies((await session()).map((cookie) => ({ ...cookie, url })));
  };

  test("/ is each reader's own whichever asks first, as a page, a move and a prefetch", async ({
    playwright,
    baseURL,
  }) => {
    if (!baseURL) throw new Error("baseURL is unset");
    const { hostname } = new URL(baseURL);
    const visitor = await playwright.request.newContext({ baseURL });
    const user = await playwright.request.newContext({
      baseURL,
      // In the cookie jar: a cookie header of our own is dropped when a redirect is followed.
      storageState: {
        cookies: (await session()).map((cookie) => ({
          ...cookie,
          domain: hostname,
          path: "/",
          expires: -1,
          httpOnly: false,
          secure: false,
          sameSite: "Lax" as const,
        })),
        origins: [],
      },
    });
    const kinds: Record<string, string>[] = [
      { "sec-fetch-dest": "document" },
      { "sec-fetch-dest": "empty", rsc: "1" },
      { "sec-fetch-dest": "empty", rsc: "1", "next-router-prefetch": "1" },
      {
        "sec-fetch-dest": "empty",
        rsc: "1",
        "next-router-prefetch": "1",
        "next-router-segment-prefetch": "/_tree",
      },
    ];
    for (const headers of kinds) {
      const asVisitor = async () => {
        const response = await visitor.get("/", { headers, maxRedirects: 0 });
        const body = await response.text();
        expect(body).not.toContain(shell);
        if (headers["sec-fetch-dest"] === "document") {
          expect(response.status()).toBe(200);
          expect(body).toContain(sentence);
          expect(response.headers()["cache-control"]).toContain("no-store");
        } else {
          expect(response.status()).toBe(307);
          expect(response.headers().location).toBe("/login");
        }
      };
      const asUser = async () => {
        // Next.js first sends a router's request to the same path with its `_rsc` key.
        const response = await user.get("/", { headers });
        // Next.js answers 404 to a whole page asked for ahead where parts of it are drawn on request,
        // so a prefetch of `/` is held to what another of the user's pages answers.
        const other = await user.get("/account", { headers });
        expect({ headers, status: response.status() }).toEqual({ headers, status: other.status() });
        if (!("next-router-prefetch" in headers)) expect(response.status()).toBe(200);
        expect(new URL(response.url()).pathname).toBe("/");
        const body = await response.text();
        expect(body).not.toContain(sentence);
        if (headers["sec-fetch-dest"] === "document") {
          expect(body).toContain(shell);
          expect(response.headers()["cache-control"]).toContain("no-store");
        }
      };
      // Both orders, twice, so what the server kept from one answer would reach the next.
      for (const ask of [asVisitor, asUser, asVisitor, asUser, asUser, asVisitor]) await ask();
    }
    await visitor.dispose();
    await user.dispose();
  });

  test("after sign-in / is 홈, and the browser's back does not bring the intro page back", async ({
    page,
    context,
    baseURL,
  }) => {
    if (!baseURL) throw new Error("baseURL is unset");
    await page.goto("/");
    await expect(introHeading(page)).toBeVisible();
    await page.getByRole("link", { name: "로그인", exact: true }).click();
    await expect(page).toHaveURL(/\/login$/);
    await signIn(context, baseURL);
    await page.goto("/");
    await expect(homeMenu(page)).toBeVisible();

    // Past /login to the entry the intro page was opened at.
    await page.goBack();
    await expect(page).toHaveURL(/\/login$/);
    await page.goBack();
    await expect(page).toHaveURL(`${baseURL}/`);
    await expect(homeMenu(page)).toBeVisible();
    await expect(introHeading(page)).toHaveCount(0);
  });

  test("signing out opens /login, and then / is the intro page", async ({
    page,
    context,
    baseURL,
  }) => {
    if (!baseURL) throw new Error("baseURL is unset");
    await signIn(context, baseURL);
    await page.goto("/account/me");
    await page.getByRole("button", { name: "로그아웃", exact: true }).click();
    await expect(page).toHaveURL(/\/login\?signedOut=1$/);
    await page.goto("/");
    await expect(introHeading(page)).toBeVisible();
    await expect(homeMenu(page)).toHaveCount(0);
  });

  test("a session that has ended goes to /login, past the intro page", async ({
    page,
    context,
    baseURL,
  }) => {
    if (!baseURL) throw new Error("baseURL is unset");
    const cookies = await session();
    await context.addCookies(
      cookies.map(({ name }) => ({ name, value: "base64-e30", url: baseURL })),
    );
    await page.goto("/");
    await expect(page).toHaveURL(/\/login$/);
  });
});
