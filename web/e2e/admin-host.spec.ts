import { execFileSync } from "node:child_process";
import { randomUUID } from "node:crypto";

import { type BrowserContext, expect, type Page, test } from "@playwright/test";
import { createServerClient } from "@supabase/ssr";

import { overlaps } from "./overlap";
import { untilReacted } from "./until-reacted";

/**
 * The service and its admin host on the port the app answers (ADR 0178). `*.localhost` is the
 * loopback in the browser, so the admin host needs no DNS. The server is given the service's as
 * `KNOWNO_SERVICE_ORIGIN`, so it names these two hosts.
 */
function hostsOf(baseURL: string | undefined) {
  if (!baseURL) throw new Error("E2E_BASE_URL names the server the e2e specs run against");
  const { port } = new URL(baseURL);
  return { service: `http://localhost:${port}`, admin: `http://admin.localhost:${port}` };
}

/**
 * Saves [page] at [widths], 390, 1280 and 1920 px unless named, in both themes under [name], when
 * E2E_SCREENSHOTS names a directory; at each, nothing reaches past the viewport's right edge and
 * no control overlaps another or is clipped.
 */
async function capture(page: Page, name: string, widths: readonly number[] = [390, 1280, 1920]) {
  const directory = process.env.E2E_SCREENSHOTS;
  for (const width of widths) {
    const height = width < 1024 ? 844 : width < 1920 ? 900 : 1080;
    await page.setViewportSize({ width, height });
    for (const colorScheme of ["light", "dark"] as const) {
      await page.emulateMedia({ colorScheme });
      await expect(page.getByText("불러오는 중이에요.")).toHaveCount(0);
      // The theme's own lockup is a lazy image the switch has just shown.
      await page.waitForFunction(() =>
        [...document.images].every((image) => image.offsetParent === null || image.complete),
      );
      await expect
        .poll(
          () =>
            page.evaluate(() =>
              [...document.querySelectorAll<HTMLElement>("body *")]
                .filter(
                  (element) => element.getBoundingClientRect().right > window.innerWidth + 0.5,
                )
                .map((element) => `${element.tagName} ${element.className}`),
            ),
          `${name} at ${String(width)} scrolls sideways`,
        )
        .toEqual([]);
      // Soft, so one run names every page that overlaps.
      await expect
        .configure({ soft: true })
        .poll(() => overlaps(page), `${name} at ${String(width)} overlaps`)
        .toEqual([]);
      if (directory)
        await page.screenshot({
          path: `${directory}/${colorScheme}/web-${name}-${String(width)}.png`,
          fullPage: true,
          scale: "css",
        });
    }
  }
  await page.setViewportSize({ width: 1280, height: 900 });
  await page.emulateMedia({ colorScheme: "light" });
}

/**
 * Asserts that, at the width the page is at, each [centre] column of the table named [name] holds
 * its header's text and every cell's content on one centre x, and each [end] column on one right
 * x (`design/frames.md` §Table). Columns count from 0; a cell with nothing in it is passed over.
 */
async function expectAligned(
  page: Page,
  name: string,
  { centre = [], end = [] }: { centre?: number[]; end?: number[] },
) {
  const table = page.getByRole("table", { name, exact: true });
  for (const [columns, at] of [
    [centre, (box: { left: number; right: number }) => (box.left + box.right) / 2],
    [end, (box: { left: number; right: number }) => box.right],
  ] as const) {
    for (const column of columns) {
      // Each cell's distance from its header, but for those on it.
      const off = async () => {
        const [head, ...cells] = await table.evaluate((element, index) => {
          return [...element.querySelectorAll("tr")].flatMap((row) => {
            const cell = row.children[index];
            if (cell === undefined) return [];
            const range = document.createRange();
            range.selectNodeContents(cell);
            const { left, right } = range.getBoundingClientRect();
            return right - left > 0 ? [{ left, right }] : [];
          });
        }, column);
        if (head === undefined || cells.length === 0) return "no header or no cell";
        return cells.map((cell) => Math.round(Math.abs(at(cell) - at(head)))).filter(Boolean);
      };
      await expect
        .poll(off, `${name} column ${String(column)}, its cells off their header`)
        .toEqual([]);
    }
  }
}

test.describe("signed out", () => {
  test("the service's /admin moves to the admin host, whose own sign-in opens there, and the service's sign-in stays", async ({
    page,
    baseURL,
  }) => {
    const { service, admin } = hostsOf(baseURL);
    const landed = await page.goto(`${service}/admin/users?q=kim`);
    await expect(page).toHaveURL(`${admin}/login`);
    // The way here: the permanent move to the same path on the admin host, then its sign-in.
    const moved = landed?.request().redirectedFrom()?.redirectedFrom();
    expect(moved?.url()).toBe(`${service}/admin/users?q=kim`);
    expect((await moved?.response())?.status()).toBe(308);
    expect(landed?.request().redirectedFrom()?.url()).toBe(`${admin}/users?q=kim`);

    await expect(
      page.getByRole("heading", { level: 1, name: "관리자 로그인", exact: true }),
    ).toBeVisible();
    await expect(
      page.getByRole("button", { name: "Google로 계속하기", exact: true }),
    ).toBeEnabled();
    await expect(page.getByRole("navigation")).toHaveCount(0);
    await capture(page, "admin-sign-in");

    await page.goto(`${admin}/login?error=cancelled`);
    await expect(page.getByRole("main").getByRole("alert")).toHaveText(
      "로그인이 취소되었어요. 다시 시도해 주세요.",
    );

    // Control: the service's own sign-in is unchanged, on the service's host.
    await page.goto(`${service}/account`);
    await expect(page).toHaveURL(`${service}/login`);
    await expect(page.getByRole("heading", { name: "알아몰라", exact: true })).toBeVisible();
  });
});

// The local stack scripts/test-web.ts starts, whose URL and publishable key the app was built with,
// and its database's container, where an admin is made as the PM makes the first one.
const url = process.env.E2E_SUPABASE_URL;
const key = process.env.E2E_SUPABASE_KEY;
const database = process.env.E2E_DB_CONTAINER;

/** Signs a fresh account up and gives [context] its session on the hosts [origins]. */
async function signUp(context: BrowserContext, origins: string[], name: string) {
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
  const email = `web-admin-${name}-${randomUUID()}@example.com`;
  const signup = await auth.auth.signUp({ email, password: "web-admin-test-password" });
  expect(signup.error).toBeNull();
  const userId = signup.data.user?.id;
  if (!userId) throw new Error("sign-up returned no fixture user");
  await context.addCookies(
    origins.flatMap((origin) =>
      [...jar].map(([cookie, value]) => ({ name: cookie, value, url: origin })),
    ),
  );
  return { userId, email };
}

/** Makes [userId] an admin, the row the PM inserts for the first admin (ADR 0070). */
function makeAdmin(userId: string) {
  runSql(`insert into private.admins (user_id) values ('${userId}')`);
}

/** Runs [sql] in the stack's database as its superuser. */
function runSql(sql: string) {
  if (!database) throw new Error("skipped without local stack");
  execFileSync(
    "docker",
    ["exec", database, "psql", "-U", "supabase_admin", "-d", "postgres"].concat([
      "-X",
      "-q",
      "-v",
      "ON_ERROR_STOP=1",
      "-c",
      sql,
    ]),
  );
}

/**
 * [count] users of this run alone, newest first from -001, -003 suspended and -002 on Pro, and a
 * public note of -004's that -005 reported, so 노트's table has a row with its actions.
 */
function seedUsers(count: number) {
  const tag = randomUUID().slice(0, 8);
  const email = (n: number) => `w651-${tag}-${String(n).padStart(3, "0")}@example.com`;
  runSql(`insert into auth.users (id, email, created_at, is_anonymous, aud, role)
    select gen_random_uuid(), format('w651-${tag}-%s@example.com', lpad(n::text, 3, '0')),
      now() - n * interval '1 minute', false, 'authenticated', 'authenticated'
    from generate_series(1, ${String(count)}) as n`);
  runSql(`insert into private.suspensions (user_id, reason)
    select id, 'e2e' from auth.users where email = '${email(3)}'`);
  runSql(`insert into private.user_plans (user_id, plan, version_id)
    select u.id, 'pro', (select v.id from private.plan_versions as v
      where v.plan = 'pro' and v.starts_at <= now() order by v.starts_at desc, v.id desc limit 1)
    from auth.users as u where u.email = '${email(2)}'`);
  runSql(`insert into public.decks (id, user_id, name, visibility, published_at, created_at, updated_at)
    select gen_random_uuid(), id, 'w651 ${tag}', 'public', now(), now(), now()
    from auth.users where email = '${email(4)}'`);
  runSql(`insert into public.deck_reports (deck_id, reporter_id, reason)
    select d.id, u.id, 'spam' from public.decks as d, auth.users as u
    where d.name = 'w651 ${tag}' and u.email = '${email(5)}'`);
  return { tag, email };
}

test.describe("signed in", () => {
  test.skip(
    !url || !key || !database,
    "needs a throwaway local Supabase stack, which sets E2E_SUPABASE_URL, E2E_SUPABASE_KEY and E2E_DB_CONTAINER",
  );

  test("an admin gets the admin shell and none of the service's pages on the admin host, signed in there alone", async ({
    browser,
    baseURL,
  }) => {
    const { service, admin } = hostsOf(baseURL);
    const context = await browser.newContext();
    const { userId, email } = await signUp(context, [admin], "admin");
    makeAdmin(userId);
    const page = await context.newPage();
    await page.setViewportSize({ width: 1280, height: 900 });

    await page.goto(`${admin}/`);
    await expect(page.getByRole("heading", { level: 1, name: "개요", exact: true })).toBeVisible();
    const menu = page.getByRole("navigation", { name: "관리 메뉴", exact: true });
    await expect(menu.getByRole("link")).toHaveText([
      "개요",
      "사용자",
      // Its count of new reports, which other specs' reports make, follows the name.
      /^신고/,
      "공개 노트",
      "사진 읽기",
      "말랑이",
      "요금제",
      "키와 비밀값",
      "관리자",
      "작업 기록",
    ]);
    await expect(menu.getByRole("link", { name: "개요" })).toHaveAttribute("aria-current", "page");
    await expect(page.getByRole("navigation", { name: "주 메뉴" })).toHaveCount(0);
    await expect(page.getByText(email, { exact: true }).first()).toBeVisible();
    await capture(page, "admin-shell");

    await untilReacted(
      () => menu.getByRole("link", { name: "사용자", exact: true }).click(),
      () => Promise.resolve(page.url() === `${admin}/users`),
    );
    await expect(
      page.getByRole("heading", { level: 1, name: "사용자", exact: true }),
    ).toBeVisible();
    await expect(menu.getByRole("link", { name: "사용자", exact: true })).toHaveAttribute(
      "aria-current",
      "page",
    );

    // Below 1024 px the menu is a full screen, which a section's link closes as it opens it.
    await page.setViewportSize({ width: 390, height: 844 });
    const menuScreen = page.getByRole("dialog", { name: "관리 메뉴" });
    await untilReacted(
      () => page.getByRole("button", { name: "메뉴", exact: true }).click(),
      () => menuScreen.isVisible(),
    );
    await expect(menuScreen).toHaveJSProperty("offsetWidth", 390);
    await capture(page, "admin-menu", [390]);
    await page.setViewportSize({ width: 390, height: 844 });
    await menuScreen.getByRole("link", { name: "공개 노트", exact: true }).click();
    await expect(page).toHaveURL(`${admin}/decks`);
    await expect(menuScreen).toBeHidden();
    await expect(
      page.getByRole("heading", { level: 1, name: "공개 노트", exact: true }),
    ).toBeVisible();
    // The menu left no entry of its own behind: the back returns to the section before.
    await page.goBack();
    await expect(page).toHaveURL(`${admin}/users`);

    // Each page of the service is looked for in the admin area, and is not there.
    for (const path of ["/record", "/account", "/study", "/terms", "/oauth/consent"]) {
      const response = await page.goto(`${admin}${path}`);
      expect(response?.status(), path).toBe(404);
      await expect(page.getByText("찾는 페이지가 없어요", { exact: true })).toBeVisible();
    }

    // The admin host's session is its own: the service's host is still signed out.
    await page.goto(`${service}/account`);
    await expect(page).toHaveURL(`${service}/login`);

    // 로그아웃 ends the admin host's session and opens its sign-in.
    await page.setViewportSize({ width: 1280, height: 900 });
    await page.goto(`${admin}/`);
    await untilReacted(
      () => page.getByRole("button", { name: "로그아웃", exact: true }).click(),
      () => Promise.resolve(page.url() === `${admin}/login?signedOut=1`),
    );
    await page.goto(`${admin}/users`);
    await expect(page).toHaveURL(`${admin}/login`);
    await context.close();
  });

  // Next prerenders a page once more beside a navigation by a link, unseen in the browser:
  // `scripts/test-web.ts` fails where the app's log holds an error of one.
  test("an admin opens every section from another by the menu's links", async ({
    browser,
    baseURL,
  }) => {
    const { admin } = hostsOf(baseURL);
    const context = await browser.newContext();
    const { userId } = await signUp(context, [admin], "sections");
    makeAdmin(userId);
    const page = await context.newPage();
    await page.setViewportSize({ width: 1280, height: 900 });
    await page.goto(`${admin}/users`);
    const links = page
      .getByRole("navigation", { name: "관리 메뉴", exact: true })
      .getByRole("link");
    const paths = await links.evaluateAll((all) => all.map((link) => link.getAttribute("href")));
    expect(paths).toContain("/");
    // 사용자, the page this starts on, comes last, so that each press leaves for another page.
    for (const path of [...paths.filter((path) => path !== "/users"), "/users"]) {
      const link = links.and(page.locator(`[href="${String(path)}"]`));
      await untilReacted(
        () => link.click(),
        async () => (await link.getAttribute("aria-current")) === "page",
      );
      // Everything read, 개요's service status too, whose read may take its 20 seconds.
      await expect(page.getByText("불러오는 중이에요.").filter({ visible: true })).toHaveCount(0, {
        timeout: 20_000,
      });
    }
    await context.close();
  });

  test("an admin pages through every user, sized and filtered above the table, and opens one beside it, no control overlapping another", async ({
    browser,
    baseURL,
  }) => {
    const { admin } = hostsOf(baseURL);
    const context = await browser.newContext();
    const { userId } = await signUp(context, [admin], "users");
    makeAdmin(userId);
    // 22 pages of 20, enough for the pager to skip pages on both sides of the 10th.
    const { tag, email } = seedUsers(425);
    const page = await context.newPage();
    await page.setViewportSize({ width: 1280, height: 900 });
    const table = page.getByRole("table", { name: "사용자 목록", exact: true });
    const emails = table.getByRole("link");
    const pager = page.getByRole("navigation", { name: "사용자 페이지", exact: true });

    const search = page.getByRole("searchbox", { name: "이메일로 찾기", exact: true });
    // Types [word] into the search, which no address holds, and waits until [shown] rows answer,
    // the first of them holding it: the list not yet searched may hold as many rows.
    const find = async (word: string, shown: number) => {
      await untilReacted(
        async () => {
          await search.fill("");
          await search.fill(word);
        },
        async () =>
          (await emails.count()) === shown &&
          ((await emails.first().textContent()) ?? "").includes(word),
      );
    };
    await page.goto(`${admin}/users`);
    await find(tag, 20);
    await expect(page).toHaveURL(`${admin}/users`);
    await expect(emails.first()).toHaveText(email(1));
    await expect(pager.getByText("1–20 / 425", { exact: true })).toBeVisible();
    await capture(page, "admin-users");
    // From 1024 px 노트 and 카드 end at one x, under their headers.
    await expectAligned(page, "사용자 목록", { end: [5, 6, 7] });

    // The 10th of 22 pages, reached by the pager so the search stays: its page of how many opens
    // the first, the last and the pages beside it.
    for (let shown = 2; shown <= 10; shown++) {
      await pager.getByText(`${String(shown - 1)} / 22`, { exact: true }).click();
      await pager.getByRole("link", { name: `${String(shown)}페이지`, exact: true }).click();
      await expect(page).toHaveURL(`${admin}/users?page=${String(shown)}`);
    }
    await expect(pager.getByText("181–200 / 425", { exact: true })).toBeVisible();
    await capture(page, "admin-users-pages");
    // On a phone too, the page of how many and the arrows alone (design/frames.md §Table).
    await page.setViewportSize({ width: 390, height: 844 });
    await expect(pager.getByText("10 / 22", { exact: true })).toBeVisible();
    await expect(pager.getByRole("link", { name: "10페이지", exact: true })).toBeHidden();
    await expect(pager.getByRole("link", { name: "다음 페이지", exact: true })).toBeVisible();
    await pager.getByText("10 / 22", { exact: true }).click();
    await expect(pager.getByRole("link", { name: /^\d+페이지$/ })).toHaveText(
      ["1", "9", "10", "11", "22"].map((shown) => new RegExp(`^${shown}$`)),
    );
    await page.setViewportSize({ width: 1280, height: 900 });

    await page.goto(`${admin}/users`);
    await find(tag, 20);

    await pager.getByText("1 / 22", { exact: true }).click();
    await pager.getByRole("link", { name: "2페이지", exact: true }).click();
    await expect(page).toHaveURL(`${admin}/users?page=2`);
    await expect(emails).toHaveCount(20);
    await expect(pager.getByText("21–40 / 425", { exact: true })).toBeVisible();
    await expect(pager.getByRole("link", { name: "1페이지", exact: true })).toBeHidden();

    await page.getByRole("combobox", { name: "몇 명씩 보기", exact: true }).selectOption("50");
    await expect(page).toHaveURL(`${admin}/users?size=50`);
    await expect(emails).toHaveCount(50);
    await expect(pager.getByText("1–50 / 425", { exact: true })).toBeVisible();

    await page.getByRole("combobox", { name: "상태", exact: true }).selectOption("suspended");
    await expect(page).toHaveURL(`${admin}/users?status=suspended&size=50`);
    await expect(emails).toHaveText([email(3)]);
    await page.getByRole("combobox", { name: "상태", exact: true }).selectOption("");
    await page.getByRole("combobox", { name: "요금제", exact: true }).selectOption("pro");
    await expect(page).toHaveURL(`${admin}/users?plan=pro&size=50`);
    await expect(emails).toHaveText([email(2)]);

    // The search applies once the typing pauses, on the first page, keeping the filters.
    await search.fill(`${tag}-00`);
    await expect(emails).toHaveText([email(2)]);
    await expect(page).toHaveURL(`${admin}/users?plan=pro&size=50`);
    await page.getByRole("combobox", { name: "요금제", exact: true }).selectOption("");
    await expect(emails).toHaveCount(9);

    // A row opens its user beside the list from 1536 px, and over it from the right below that.
    await page.setViewportSize({ width: 1920, height: 1080 });
    const chosen = email(2);
    // The search is still held, so choosing a row reads it again. The answer is let in slowly, and
    // the list has to stay drawn while it comes.
    await table.evaluate((list) => {
      new MutationObserver(() => {
        if (list.getClientRects().length === 0) list.dataset.wasHidden = "true";
      }).observe(document.body, { subtree: true, childList: true, attributes: true });
    });
    const network = await context.newCDPSession(page);
    const speed = (download: number) =>
      network.send("Network.emulateNetworkConditions", {
        offline: false,
        latency: 0,
        downloadThroughput: download,
        uploadThroughput: -1,
      });
    await speed(6 * 1024);
    await page.getByRole("row", { name: chosen }).click({ position: { x: 600, y: 10 } });
    const panel = page.getByRole("complementary", { name: chosen, exact: true });
    await expect(panel.getByRole("heading", { level: 2, name: chosen, exact: true })).toBeVisible();
    await expect(page).toHaveURL(/\/users\?size=50&user=/);
    // The row is marked chosen by the list read again, so its answer is in.
    await expect(table.getByRole("row", { name: chosen }).getByRole("link")).toHaveAttribute(
      "aria-current",
      "true",
      { timeout: 20_000 },
    );
    await speed(-1);
    await expect(table).not.toHaveAttribute("data-was-hidden");
    // Beside the list: to its right, and starting above its end rather than below it. Both boxes
    // are read in one evaluation, so they are of one layout.
    await expect
      .poll(() =>
        panel.evaluate((aside) => {
          const list = document.querySelector('table[aria-label="사용자 목록"]');
          if (list === null) return null;
          const listBox = list.getBoundingClientRect();
          const panelBox = aside.getBoundingClientRect();
          return {
            right: panelBox.x > listBox.x + 200,
            above: panelBox.y < listBox.bottom,
          };
        }),
      )
      .toEqual({ right: true, above: true });
    await capture(page, "admin-user-panel", [1920]);
    await page.setViewportSize({ width: 1280, height: 900 });
    await expect(panel.getByRole("button", { name: "무료로 되돌리기", exact: true })).toBeVisible();
    await capture(page, "admin-user-panel");
    await page.setViewportSize({ width: 1280, height: 900 });
    // 요금제 바꾸기 opens its form in the sheet, whose one primary is 지정.
    const sheet = page.getByRole("dialog", { name: "요금제 바꾸기", exact: true });
    await untilReacted(
      () => panel.getByRole("button", { name: "요금제 바꾸기", exact: true }).click(),
      () => sheet.isVisible(),
    );
    await expect(sheet.getByRole("button", { name: "지정", exact: true })).toBeVisible();
    await capture(page, "admin-user-plan-sheet");
    await sheet.getByRole("button", { name: "닫기", exact: true }).click();
    await expect(sheet).toBeHidden();
    await page.setViewportSize({ width: 390, height: 844 });
    await expect(panel).toHaveJSProperty("offsetWidth", 390);
    await panel.getByRole("link", { name: "닫기", exact: true }).click();
    await expect(page).toHaveURL(`${admin}/users?size=50`);
    await expect(table).toBeVisible();
    await page.setViewportSize({ width: 1280, height: 900 });

    // A suspended user's panel ends on its suspension and 정지 해제.
    const suspended = email(3);
    await page.goto(`${admin}/users`);
    await find(suspended, 1);
    await emails.first().click();
    const suspendedPanel = page.getByRole("complementary", { name: suspended, exact: true });
    await expect(
      suspendedPanel.getByRole("button", { name: "정지 해제", exact: true }),
    ).toBeVisible();
    await capture(page, "admin-user-panel-suspended");

    // The panel's header holds 닫기 alone: the user's page has no link from it.
    await page.goto(`${admin}/users`);
    await find(chosen, 1);
    await emails.first().click();
    await expect(panel.getByRole("link", { name: "닫기", exact: true })).toBeVisible();
    await expect(panel.getByRole("link", { name: "크게 보기" })).toHaveCount(0);
    await context.close();
  });

  test("every section's page, and a plan's sheet, holds no control that overlaps another", async ({
    browser,
    baseURL,
  }) => {
    const { admin } = hostsOf(baseURL);
    const context = await browser.newContext();
    const { userId } = await signUp(context, [admin], "sections");
    makeAdmin(userId);
    const { tag, email } = seedUsers(5);
    const page = await context.newPage();
    await page.setViewportSize({ width: 1280, height: 900 });

    for (const [path, heading, name] of [
      ["/", "개요", "admin-overview"],
      ["/reports", "신고", "admin-reports"],
      ["/reports?view=held", "신고", "admin-reports-held"],
      ["/reports?view=triage", "신고", "admin-reports-triage"],
      ["/reports?view=triage-settings", "신고", "admin-reports-triage-settings"],
      ["/decks", "공개 노트", "admin-notes"],
      ["/decks?view=hidden", "공개 노트", "admin-notes-hidden"],
      ["/decks?view=terms", "공개 노트", "admin-notes-terms"],
      ["/ai?view=prompts", "사진 읽기", "admin-ai-prompts"],
      ["/ai?view=failures", "사진 읽기", "admin-ai-failures"],
      ["/assistant", "말랑이", "admin-assistant"],
      ["/plans", "요금제", "admin-plans"],
      ["/keys", "키와 비밀값", "admin-keys"],
      ["/admins", "관리자", "admin-admins"],
      ["/log", "작업 기록", "admin-log"],
    ] as const) {
      await page.goto(`${admin}${path}`);
      await expect(
        page.getByRole("heading", { level: 1, name: heading, exact: true }),
      ).toBeVisible();
      await capture(page, name);
    }
    // From 1024 px a count ends at its header's x (공개 노트's 카드 and 가져오기, 요금제's 가입자) and 노트's 신고 chips are centred.
    // Searched, so the run's own note is the one listed; the word goes into no address.
    const findNote = async () => {
      await page.goto(`${admin}/decks`);
      const field = page.getByRole("searchbox");
      await untilReacted(
        async () => {
          await field.fill(tag);
          await field.press("Enter");
        },
        async () => (await page.getByRole("row", { name: /w651/ }).count()) === 1,
      );
      await expect(page).toHaveURL(`${admin}/decks`);
    };
    await findNote();
    await expectAligned(page, "노트 목록", { centre: [5], end: [2, 3] });
    await page.goto(`${admin}/plans`);
    await expectAligned(page, "요금제 목록", { end: [3] });

    // A plan's 한도 바꾸기 opens its versions and its form in the sheet, the page under it unchanged.
    await page.goto(`${admin}/plans`);
    const plan = page.getByRole("dialog", { name: "플러스 한도 바꾸기", exact: true });
    await untilReacted(
      () =>
        page
          .getByRole("row", { name: /^플러스/ })
          .getByRole("button", { name: "한도 바꾸기", exact: true })
          .click(),
      () => plan.isVisible(),
    );
    await expect(plan.getByRole("button", { name: "만들기", exact: true })).toBeVisible();
    await capture(page, "admin-plan-sheet");

    // A note's ⋯ sheet opens its owner's page, which the entry the sheet held does not undo.
    const notes = `${admin}/decks`;
    await findNote();
    const more = page.getByRole("dialog", { name: `w651 ${tag}`, exact: true });
    await untilReacted(
      () => page.getByRole("button", { name: `'w651 ${tag}' 더 보기`, exact: true }).click(),
      () => more.isVisible(),
    );
    await more.getByRole("link", { name: "만든 사람 보기", exact: true }).click();
    await expect(
      page.getByRole("heading", { level: 1, name: email(4), exact: true }),
    ).toBeVisible();
    expect(page.url()).toMatch(new RegExp(`^${admin}/users/[0-9a-f-]{36}$`));
    await capture(page, "admin-user");
    // The sheet left no entry of its own behind: the back returns to the notes.
    await page.goBack();
    await expect(page).toHaveURL(notes);
    await expect(more).toBeHidden();
    await context.close();
  });

  test("an admin opens AI on the plan with a draft, its prompt's lines against the active one's, and every edge whole", async ({
    browser,
    baseURL,
  }) => {
    const { admin } = hostsOf(baseURL);
    const context = await browser.newContext();
    const { userId } = await signUp(context, [admin], "ai");
    makeAdmin(userId);
    // Pro's draft: its active provider and model with a new prompt version, one line longer.
    runSql(`with version as (
        insert into private.prompt_versions (text, note)
        select text || E'\\nName each rule once.', 'w650 e2e' from private.prompt_versions
        order by id desc limit 1
        returning id
      ), draft as (
        insert into private.ai_configurations (plan, provider, model, prompt_version_id)
        select 'pro', c.provider, c.model, version.id
        from version, private.ai_configuration_labels as l
        join private.ai_configurations as c on c.id = l.configuration_id
        where l.plan = 'pro' and l.label = 'active'
        returning id
      )
      insert into private.ai_configuration_labels (plan, label, configuration_id)
      select 'pro', 'test', id from draft
      on conflict (plan, label) do update set configuration_id = excluded.configuration_id`);
    const page = await context.newPage();
    await page.setViewportSize({ width: 1280, height: 900 });

    await page.goto(`${admin}/ai`);
    await expect(
      page.getByRole("heading", { level: 1, name: "사진 읽기", exact: true }),
    ).toBeVisible();
    const panel = page.getByRole("region", {
      name: "플러스 · 초안 (관리자만 시험 중)",
      exact: true,
    });
    await expect(panel.getByRole("button", { name: "모두에게 적용", exact: true })).toBeVisible();
    await panel.getByText(/^프롬프트 v\d+ → v\d+ 다른 점$/).click();
    await expect(
      panel.getByRole("listitem").filter({ hasText: "더함: Name each rule once." }),
    ).toBeVisible();
    await capture(page, "admin-ai");
    // From 1024 px the cost, the photos and the rate end at their headers' x.
    await expectAligned(page, "요금제별 사용 중인 구성", { end: [4, 5, 6] });
    await context.close();
  });

  test("an admin opens 말랑이 on the plan with a draft, its settings and prompt's lines against the active one's, its token budget, and every edge whole", async ({
    browser,
    baseURL,
  }) => {
    const { admin } = hostsOf(baseURL);
    const context = await browser.newContext();
    const { userId } = await signUp(context, [admin], "assistant");
    makeAdmin(userId);
    // Pro's draft: its active provider and model on a new prompt, one line longer, reasoning low.
    runSql(`with version as (
        insert into private.assistant_prompts (text, note)
        select text || E'\\nAsk before a long list.', 'w140 e2e' from private.assistant_prompts
        order by id desc limit 1
        returning id
      ), draft as (
        insert into private.assistant_configurations (plan, provider, model, prompt_version_id,
          web_search, max_searches, reasoning_effort)
        select 'pro', c.provider, c.model, version.id, c.web_search, c.max_searches, 'low'
        from version, private.assistant_configuration_labels as l
        join private.assistant_configurations as c on c.id = l.configuration_id
        where l.plan = 'pro' and l.label = 'active'
        returning id
      )
      insert into private.assistant_configuration_labels (plan, label, configuration_id)
      select 'pro', 'test', id from draft
      on conflict (plan, label) do update set configuration_id = excluded.configuration_id`);
    const page = await context.newPage();
    await page.setViewportSize({ width: 1280, height: 900 });

    await page.goto(`${admin}/assistant`);
    await expect(
      page.getByRole("heading", { level: 1, name: "말랑이", exact: true }),
    ).toBeVisible();
    const panel = page.getByRole("region", {
      name: "플러스 · 초안 (관리자만 시험 중)",
      exact: true,
    });
    await expect(panel.getByRole("button", { name: "모두에게 적용", exact: true })).toBeVisible();
    await panel.getByText(/^프롬프트 v\d+ → v\d+ 다른 점$/).click();
    await expect(
      panel.getByRole("listitem").filter({ hasText: "더함: Ask before a long list." }),
    ).toBeVisible();
    await expect(
      page
        .getByRole("form", { name: "플러스 하루 토큰 예산", exact: true })
        .getByRole("button", { name: "예산 저장", exact: true }),
    ).toBeVisible();
    await capture(page, "admin-assistant");
    // From 1024 px the daily tokens (하루 토큰) end at their header's x and the draft chips are centred.
    await expectAligned(page, "요금제별 사용 중인 구성", { centre: [7], end: [6] });
    await page.goto(`${admin}/assistant?plan=pro&write=`);
    await expect(page.getByRole("form", { name: "새 버전", exact: true })).toBeVisible();
    await capture(page, "admin-assistant-write");
    await context.close();
  });

  test("an account that is not an admin gets one line on the admin host, and the service as before", async ({
    browser,
    baseURL,
  }) => {
    const { service, admin } = hostsOf(baseURL);
    const context = await browser.newContext();
    await signUp(context, [admin, service], "user");
    const page = await context.newPage();
    await page.setViewportSize({ width: 1280, height: 900 });

    await page.goto(`${admin}/users`);
    await expect(
      page.getByRole("heading", { level: 1, name: "관리자만 들어올 수 있어요.", exact: true }),
    ).toBeVisible();
    await expect(page.getByRole("navigation")).toHaveCount(0);
    await expect(
      page.getByRole("button", { name: "다른 계정으로 로그인", exact: true }),
    ).toBeVisible();
    await capture(page, "admin-refused");

    // Control: the same account on the service's host has its home in the service's shell.
    await page.goto(`${service}/`);
    await expect(page).toHaveURL(`${service}/`);
    await expect(page.getByRole("navigation", { name: "주 메뉴" }).first()).toBeAttached();

    await page.goto(`${admin}/`);
    await untilReacted(
      () => page.getByRole("button", { name: "다른 계정으로 로그인", exact: true }).click(),
      () => Promise.resolve(page.url() === `${admin}/login?signedOut=1`),
    );
    await context.close();
  });
});
