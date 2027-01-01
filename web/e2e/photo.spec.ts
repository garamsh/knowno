import { randomUUID } from "node:crypto";

import { expect, type Locator, type Page, test } from "@playwright/test";
import { createServerClient } from "@supabase/ssr";
import { createClient } from "@supabase/supabase-js";

import { addByHand } from "./add-by-hand";
import { putOnPlus } from "./database";

// The local stack scripts/test-web.ts starts, whose URL and publishable key the app was built with.
const url = process.env.E2E_SUPABASE_URL;
const key = process.env.E2E_SUPABASE_KEY;
test.skip(
  !url || !key,
  "needs a throwaway local Supabase stack, which sets E2E_SUPABASE_URL and E2E_SUPABASE_KEY",
);

// Where to save screenshots of the flow in both themes; none are taken unless it names a directory.
async function capture(page: Page, name: string) {
  const directory = process.env.E2E_SCREENSHOTS;
  await page.addStyleTag({
    content: "*, *::before, *::after { transition: none !important; animation: none !important; }",
  });
  for (const width of [390, 1280]) {
    await page.setViewportSize({ width, height: width < 1024 ? 844 : 900 });
    for (const colorScheme of ["light", "dark"] as const) {
      await page.emulateMedia({ colorScheme });
      expect(
        await page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth),
      ).toBe(true);
      if (directory)
        await page.screenshot({
          path: `${directory}/${colorScheme}/web-photo-${name}-${String(width)}.png`,
        });
    }
  }
  await page.setViewportSize({ width: 390, height: 844 });
  await page.emulateMedia({ colorScheme: "light" });
}

/** The width and height a JPEG's frame header states, or null for bytes that are no JPEG. */
function jpegSize(bytes: Buffer): { width: number; height: number } | null {
  if (bytes[0] !== 0xff || bytes[1] !== 0xd8) return null;
  let at = 2;
  while (at + 9 < bytes.length) {
    if (bytes[at] !== 0xff) return null;
    const marker = bytes[at + 1] ?? 0;
    const length = bytes.readUInt16BE(at + 2);
    if (marker >= 0xc0 && marker <= 0xc3)
      return { height: bytes.readUInt16BE(at + 5), width: bytes.readUInt16BE(at + 7) };
    at += 2 + length;
  }
  return null;
}

/** An answer of the extraction function: its status and body. */
type Answer = { status: number; body: unknown };

/**
 * Answers each photo the page sends with what [answerTo] gives for its bytes. The photo reaches the
 * built app's own route, and only what the extraction function said of it is replaced.
 */
async function answerPhotos(page: Page, answerTo: (photo: Buffer) => Promise<Answer> | Answer) {
  await page.route("**/api/photo-cards", async (route) => {
    const photo = route.request().postDataBuffer();
    if (!photo) throw new Error("the page sent no photo");
    // Asked at once, so that the function's start, some seconds long, is over while the test looks on.
    const [answer, response] = await Promise.all([answerTo(photo), route.fetch()]);
    expect(response.status()).toBe(200);
    expect(response.headers()["content-type"]).toBe("text/event-stream");
    await route.fulfill({
      response,
      body: `event: answer\ndata: ${JSON.stringify(answer)}\n\n`,
    });
  });
}

/** Gathers [files] from the album on the open 카드 추가 sheet of a narrow page. */
async function gather(
  page: Page,
  files: Exclude<Parameters<Locator["setInputFiles"]>[0], string | readonly string[]>,
) {
  await page.getByRole("button", { name: "사진", exact: true }).click();
  await page.getByLabel("앨범에서 고르기", { exact: true }).setInputFiles(files);
}

/** The photos gathered, each by the URL it is drawn from, in the order of the strip. */
const orderOf = (page: Page) =>
  page
    .locator("[data-place] button")
    .evaluateAll((places) => places.map((place) => (place as HTMLElement).style.backgroundImage));

/** Drags the photo at [from] of the strip to the place of the one at [to]. */
async function drag(page: Page, from: number, to: number) {
  const centre = async (at: number) => {
    const box = await page.locator("[data-place]").nth(at).boundingBox();
    if (!box) throw new Error("the strip draws no such photo");
    return [box.x + box.width / 2, box.y + box.height / 2] as const;
  };
  const end = await centre(to);
  await page.mouse.move(...(await centre(from)));
  await page.mouse.down();
  await page.mouse.move(...end, { steps: 12 });
  await page.mouse.up();
}

/** The function's answer of [cards], and its answer when the provider failed. */
const cardsOf = (...cards: object[]): Answer => ({ status: 200, body: { cards } });
const providerFailed: Answer = { status: 502, body: { error: "model_error" } };

/** A JPEG with an EXIF orientation of 6, rotated 90° clockwise to show upright. */
function withOrientation6(jpeg: Buffer): Buffer {
  const tiff = Buffer.from([
    0x4d, 0x4d, 0x00, 0x2a, 0x00, 0x00, 0x00, 0x08, 0x00, 0x01, 0x01, 0x12, 0x00, 0x03, 0x00, 0x00,
    0x00, 0x01, 0x00, 0x06, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
  ]);
  const exif = Buffer.concat([Buffer.from("Exif\0\0", "binary"), tiff]);
  const app1 = Buffer.alloc(4);
  app1.writeUInt16BE(0xffe1, 0);
  app1.writeUInt16BE(exif.length + 2, 2);
  return Buffer.concat([jpeg.subarray(0, 2), app1, exif, jpeg.subarray(2)]);
}

/** A PDF of [pages], each with its number and a blue block on A4, as its bytes are written by hand. */
function pdfOf(pages: number): Buffer {
  const kids = Array.from({ length: pages }, (_, at) => 4 + at * 2);
  const objects = [
    "<</Type/Catalog/Pages 2 0 R>>",
    `<</Type/Pages/Count ${String(pages)}/Kids[${kids.map((id) => `${String(id)} 0 R`).join(" ")}]>>`,
    "<</Type/Font/Subtype/Type1/BaseFont/Helvetica>>",
    ...kids.flatMap((id, at) => {
      const drawn = `BT /F1 72 Tf 100 600 Td (Page ${String(at + 1)}) Tj ET 0 0 1 rg 100 200 300 200 re f`;
      return [
        `<</Type/Page/Parent 2 0 R/MediaBox[0 0 595 842]/Contents ${String(id + 1)} 0 R/Resources<</Font<</F1 3 0 R>>>>>>`,
        `<</Length ${String(drawn.length)}>>stream\n${drawn}\nendstream`,
      ];
    }),
  ];
  let file = "%PDF-1.4\n";
  const table = objects.map((object, at) => {
    const offset = String(file.length).padStart(10, "0");
    file += `${String(at + 1)} 0 obj${object}\nendobj\n`;
    return `${offset} 00000 n \n`;
  });
  const size = String(objects.length + 1);
  const start = String(file.length);
  file += `xref\n0 ${size}\n0000000000 65535 f \n${table.join("")}`;
  file += `trailer<</Size ${size}/Root 1 0 R>>\nstartxref\n${start}\n%%EOF`;
  return Buffer.from(file, "latin1");
}

/** A note card of the function's answer. */
const note = (front: string, answer: string) => ({
  kind: "note",
  type: "concept",
  topic: "도시",
  front,
  answer,
});

/** A vocabulary card of the function's answer, with two senses, a pronunciation and an extra. */
const apple = {
  kind: "vocabulary",
  type: "concept",
  topic: "단어",
  front: "apple",
  answer: "사과",
  pronunciation: "ˈæpəl",
  extras: [{ label: "유의어", text: "pome" }],
  senses: [
    {
      labels: [{ kind: "part_of_speech", category: "noun", text: "명" }],
      meaning: "사과",
      examples: [],
    },
    { labels: [], meaning: "사과나무", examples: [] },
  ],
};

test("normalises each photo, tells of a 502 over the cards of the rest, retries that photo in its place, and saves the cards", async ({
  page,
  context,
  baseURL,
}) => {
  if (!url || !key || !baseURL) throw new Error("skipped without local stack");
  // Encoding the fixtures, preparing them in the page and twelve captures take longer than 30 s.
  test.setTimeout(120_000);
  const jar = new Map<string, string>();
  const auth = createServerClient(url, key, {
    cookies: {
      getAll: () => [...jar].map(([name, value]) => ({ name, value })),
      setAll: (cookies) => {
        for (const { name, value } of cookies) jar.set(name, value);
      },
    },
  });
  const email = `web-photo-${randomUUID()}@example.com`;
  const password = "web-photo-test-password";
  const signup = await auth.auth.signUp({ email, password });
  expect(signup.error).toBeNull();
  const userId = signup.data.user?.id;
  if (!userId) throw new Error("sign-up returned no fixture user");
  putOnPlus(userId);
  await context.addCookies([...jar].map(([name, value]) => ({ name, value, url: baseURL })));

  await page.setViewportSize({ width: 390, height: 844 });
  await page.goto("/");
  // The fixtures are drawn by Chromium's own encoder: a noisy 3200×2400 JPEG well over the
  // former 6 MiB refusal, a 600×400 JPEG given an EXIF orientation, and a small PNG.
  const [large, landscape, png] = await page.evaluate(async () => {
    async function draw(width: number, height: number, type: string, noise: boolean) {
      const canvas = document.createElement("canvas");
      canvas.width = width;
      canvas.height = height;
      const context = canvas.getContext("2d");
      if (!context) throw new Error("no canvas");
      if (noise) {
        const pixels = context.createImageData(width, height);
        for (let at = 0; at < pixels.data.length; at += 1)
          pixels.data[at] = at % 4 === 3 ? 255 : Math.floor(Math.random() * 256);
        context.putImageData(pixels, 0, 0);
      } else {
        context.fillStyle = "#c00";
        context.fillRect(0, 0, width / 2, height);
        context.fillStyle = "#00c";
        context.fillRect(width / 2, 0, width / 2, height);
      }
      const blob = await new Promise<Blob | null>((resolve) => {
        canvas.toBlob(resolve, type, 0.95);
      });
      if (!blob) throw new Error("no blob");
      // Base64 crosses to the test in one string; an array of numbers this large does not.
      const data = await new Promise<string>((resolve) => {
        const reader = new FileReader();
        reader.onload = () => {
          resolve(typeof reader.result === "string" ? reader.result : "");
        };
        reader.readAsDataURL(blob);
      });
      return data.slice(data.indexOf(",") + 1);
    }
    return [
      await draw(3200, 2400, "image/jpeg", true),
      await draw(600, 400, "image/jpeg", false),
      await draw(800, 600, "image/png", false),
    ];
  });
  const largeBytes = Buffer.from(large, "base64");
  expect(largeBytes.length).toBeGreaterThan(6 * 1024 * 1024);

  // Three photos are read at once, so each is known by its size. The large one fails once.
  const sizes: string[] = [];
  let release: () => void = () => undefined;
  const held = new Promise<void>((resolve) => {
    release = resolve;
  });
  let reachedAll: () => void = () => undefined;
  const allReached = new Promise<void>((resolve) => {
    reachedAll = resolve;
  });
  await answerPhotos(page, async (photo) => {
    const size = jpegSize(photo);
    const name = size ? `${String(size.width)}x${String(size.height)}` : "no JPEG";
    const again = sizes.includes(name);
    sizes.push(name);
    if (sizes.length === 3) reachedAll();
    await held;
    if (name === "400x600") return cardsOf(note("도쿄", "일본의 수도"));
    if (name === "800x600") return cardsOf(note("파리", "프랑스의 수도"), apple);
    return again ? cardsOf(note("서울", "한국의 수도")) : providerFailed;
  });

  // A first note, whose 카드 추가 sheet is opened; the photos' cards then go to a new one.
  await page.goto("/decks");
  await addByHand(page, "노트 메뉴");
  await page.getByRole("textbox", { name: "노트 이름", exact: true }).fill("임시");
  await page.getByRole("button", { name: "만들기", exact: true }).click();
  await expect(page.getByRole("heading", { level: 1, name: "임시", exact: true })).toBeVisible();
  await addByHand(page);
  await expect(page.getByRole("dialog", { name: "카드 추가", exact: true })).toBeVisible();
  await gather(page, [
    { name: "large.jpg", mimeType: "image/jpeg", buffer: largeBytes },
    {
      name: "rotated.jpg",
      mimeType: "image/jpeg",
      buffer: withOrientation6(Buffer.from(landscape, "base64")),
    },
    { name: "small.png", mimeType: "image/png", buffer: Buffer.from(png, "base64") },
  ]);
  // The three are put in order by dragging, in either direction, before any is sent.
  await expect(page.getByRole("heading", { name: "사진 3장", exact: true })).toBeVisible();
  const [first, middle, last] = await orderOf(page);
  await drag(page, 1, 2);
  expect(await orderOf(page)).toEqual([first, last, middle]);
  await expect(
    page.getByRole("button", { name: "사진 3 크게 보기", exact: true }).first(),
    "the photo dragged is the one shown",
  ).toBeVisible();
  await drag(page, 2, 0);
  expect(await orderOf(page)).toEqual([middle, first, last]);
  await drag(page, 0, 1);
  expect(await orderOf(page)).toEqual([first, middle, last]);
  await capture(page, "gathering");
  expect(sizes).toEqual([]);
  await page.getByRole("button", { name: "3장으로 카드 만들기", exact: true }).click();
  await allReached;
  await expect(
    page.getByRole("heading", { name: "카드를 만들고 있어요", exact: true }),
  ).toBeVisible();
  await expect(page.getByText("사진 3장 중 0장 읽음", { exact: true })).toBeVisible();
  await capture(page, "reading");
  release();

  await expect(
    page.getByRole("heading", { name: "카드 3장을 만들었어요", exact: true }),
    "the first requests to the function wait for its start",
  ).toBeVisible({ timeout: 20_000 });
  await expect(page.getByText("사진 1에서 카드를 만들지 못했어요", { exact: true })).toBeVisible();
  await capture(page, "failed");
  await page.getByRole("button", { name: "다시 시도", exact: true }).click();

  await expect(
    page.getByRole("heading", { name: "카드 4장을 만들었어요", exact: true }),
  ).toBeVisible();
  expect(sizes.slice(0, 3).sort()).toEqual(["2048x1536", "400x600", "800x600"]);
  expect(sizes.slice(3), "only the failed photo is sent again").toEqual(["2048x1536"]);
  const target = page.getByRole("button", { name: "임시 노트에 추가돼요", exact: true });
  await expect(target).toBeVisible();
  await capture(page, "list");

  // The list is the whole window at either width, with the photo beside it from 1024 px alone.
  const add = page.getByRole("button", { name: "카드 4장 추가", exact: true });
  const beside = page.getByRole("button", { name: "사진 1", exact: true });
  for (const [width, height] of [
    [390, 844],
    [1280, 900],
  ] as const) {
    await page.setViewportSize({ width, height });
    // It takes the window's height as the browser tells of the resize, a moment later.
    await expect
      .poll(() => page.getByRole("dialog").boundingBox())
      .toEqual({ x: 0, y: 0, width, height });
    const foot = await add.boundingBox();
    if (!foot) throw new Error("the list draws its action");
    expect(height - (foot.y + foot.height), "the action at the foot").toBeLessThanOrEqual(33);
    await expect(beside).toBeVisible({ visible: width >= 1024 });
  }
  await page.setViewportSize({ width: 390, height: 844 });

  const second = page.getByRole("button", { name: "사진 2, 카드 1장", exact: true });
  await second.click();
  await expect(second).toHaveAttribute("aria-expanded", "false");
  await capture(page, "collapsed");

  // The third photo's words, by the one menu of the list.
  const menuButton = page.getByRole("button", { name: "사진 작업", exact: true });
  const openWords = async () => {
    await menuButton.click();
    await page.getByRole("menuitem", { name: "사진 3, 단어", exact: true }).click();
  };
  await openWords();
  await page.getByRole("menuitemcheckbox", { name: "발음 표시", exact: true }).click();
  await openWords();
  await expect(page.getByRole("menu", { name: "사진 3, 단어", exact: true })).toBeVisible();
  // The menu stays open through each capture: a viewport change does not close it.
  await capture(page, "menu");
  await page.getByRole("menuitemradio", { name: "양쪽 방향 모두", exact: true }).click();
  await target.click();
  await capture(page, "deck-choice");
  await page.getByRole("radio", { name: "새 노트", exact: true }).click();
  await page.getByRole("button", { name: "카드 5장 추가", exact: true }).click();
  await page.getByRole("textbox", { name: "이름", exact: true }).fill("사진 노트");
  // The router's reads answer late, as under load: the backs that close the sheets then come
  // one after another before any of them lands (the save once ended on the note it left).
  await page.route(/[?&]_rsc=/, async (route) => {
    await new Promise((resolve) => setTimeout(resolve, 1_000));
    await route.continue();
  });
  await page.getByRole("button", { name: "만들기", exact: true }).click();
  await expect(page.getByRole("heading", { name: "사진 노트", exact: true })).toBeVisible();

  const client = createClient(url, key, { auth: { persistSession: false } });
  expect((await client.auth.signInWithPassword({ email, password })).error).toBeNull();
  const read = await client
    .from("cards")
    .select("card_key,source,revision")
    .eq("user_id", userId)
    .order("card_key");
  expect(read.error).toBeNull();
  // "양쪽 방향" saved the entry both ways: its word, and its meanings as a front of their own.
  expect(read.data?.map((card) => String(card.card_key)).sort()).toEqual(
    ["[명] 사과 사과나무", "apple", "도쿄", "서울", "파리"].sort(),
  );
  for (const card of read.data ?? []) {
    expect(card).toMatchObject({ source: "import" });
    expect(Number(card.revision)).toBeGreaterThan(0);
  }
});

test("leaves a failed photo import by the browser's back in one step, and the next import starts afresh", async ({
  page,
  context,
  baseURL,
}) => {
  if (!url || !key || !baseURL) throw new Error("skipped without local stack");
  test.setTimeout(60_000);
  const jar = new Map<string, string>();
  const auth = createServerClient(url, key, {
    cookies: {
      getAll: () => [...jar].map(([name, value]) => ({ name, value })),
      setAll: (cookies) => {
        for (const { name, value } of cookies) jar.set(name, value);
      },
    },
  });
  const signup = await auth.auth.signUp({
    email: `web-photo-back-${randomUUID()}@example.com`,
    password: "web-photo-test-password",
  });
  expect(signup.error).toBeNull();
  await context.addCookies([...jar].map(([name, value]) => ({ name, value, url: baseURL })));

  await page.setViewportSize({ width: 390, height: 844 });
  await page.goto("/");
  const jpeg = await page.evaluate(() => {
    const canvas = document.createElement("canvas");
    canvas.width = 600;
    canvas.height = 400;
    const context = canvas.getContext("2d");
    if (!context) throw new Error("no canvas");
    context.fillStyle = "#c00";
    context.fillRect(0, 0, 300, 400);
    context.fillStyle = "#00c";
    context.fillRect(300, 0, 300, 400);
    const data = canvas.toDataURL("image/jpeg", 0.9);
    return data.slice(data.indexOf(",") + 1);
  });
  // The first read fails as the provider's; the next one reads a card.
  let calls = 0;
  const sent: Buffer[] = [];
  await answerPhotos(page, (photo) => {
    calls += 1;
    sent.push(photo);
    return calls === 1 ? providerFailed : cardsOf(note("서울", "한국의 수도"));
  });

  await page.goto("/decks");
  await addByHand(page, "노트 메뉴");
  await page.getByRole("textbox", { name: "노트 이름", exact: true }).fill("임시");
  await page.getByRole("button", { name: "만들기", exact: true }).click();
  await expect(page.getByRole("heading", { level: 1, name: "임시", exact: true })).toBeVisible();
  await addByHand(page);
  const sheet = page.getByRole("dialog", { name: "카드 추가", exact: true });
  await expect(sheet).toBeVisible();
  const photo = { name: "page.jpg", mimeType: "image/jpeg", buffer: Buffer.from(jpeg, "base64") };
  await gather(page, [photo]);
  // Turned a quarter to the right, it is sent so: its left side is then its top.
  await page.getByRole("button", { name: "돌리기", exact: true }).click();
  await page.getByRole("button", { name: "카드 만들기", exact: true }).click();
  await expect(
    page.getByRole("heading", { name: "카드를 만들지 못했어요", exact: true }),
  ).toBeVisible();
  await capture(page, "failed-one");
  expect(jpegSize(sent[0] ?? Buffer.alloc(0))).toEqual({ width: 400, height: 600 });
  const top = await page.evaluate(
    async (data) => {
      const image = new Image();
      image.src = `data:image/jpeg;base64,${data}`;
      await image.decode();
      const canvas = document.createElement("canvas");
      const context = canvas.getContext("2d");
      if (!context) throw new Error("no canvas");
      context.drawImage(image, 0, 0);
      return Array.from(context.getImageData(100, 50, 1, 1).data);
    },
    sent[0]?.toString("base64") ?? "",
  );
  expect(top[0], "red, as its left side was").toBeGreaterThan(150);
  expect(top[2]).toBeLessThan(80);

  // One step out, with no question: nothing read would be lost (#690).
  await page.goBack();
  await expect(page.getByRole("dialog")).toHaveCount(0);
  expect(calls).toBe(1);

  await addByHand(page);
  await expect(sheet).toBeVisible();
  await gather(page, [photo]);
  await page.getByRole("button", { name: "카드 만들기", exact: true }).click();
  await expect(
    page.getByRole("heading", { name: "카드 1장을 만들었어요", exact: true }),
  ).toBeVisible();
  expect(calls).toBe(2);
});

test("reads on while the user studies, its bar heading each page and covering none of it, and opens the read cards from the bar", async ({
  page,
  context,
  baseURL,
}) => {
  if (!url || !key || !baseURL) throw new Error("skipped without local stack");
  // Two imports, the pages between them and sixteen captures take longer than 30 s.
  test.setTimeout(120_000);
  const jar = new Map<string, string>();
  const auth = createServerClient(url, key, {
    cookies: {
      getAll: () => [...jar].map(([name, value]) => ({ name, value })),
      setAll: (cookies) => {
        for (const { name, value } of cookies) jar.set(name, value);
      },
    },
  });
  const signup = await auth.auth.signUp({
    email: `web-photo-background-${randomUUID()}@example.com`,
    password: "web-photo-test-password",
  });
  expect(signup.error).toBeNull();
  const userId = signup.data.user?.id;
  if (!userId) throw new Error("sign-up returned no fixture user");
  putOnPlus(userId);
  await context.addCookies([...jar].map(([name, value]) => ({ name, value, url: baseURL })));

  await page.setViewportSize({ width: 390, height: 844 });
  await page.goto("/");
  const jpeg = await page.evaluate(() => {
    const canvas = document.createElement("canvas");
    canvas.width = 600;
    canvas.height = 400;
    const context = canvas.getContext("2d");
    if (!context) throw new Error("no canvas");
    context.fillStyle = "#00c";
    context.fillRect(0, 0, 600, 400);
    const data = canvas.toDataURL("image/jpeg", 0.9);
    return data.slice(data.indexOf(",") + 1);
  });
  // The first import reads the note's one card; the second's two photos wait until released.
  let calls = 0;
  let release: () => void = () => undefined;
  const held = new Promise<void>((resolve) => {
    release = resolve;
  });
  const cities = [
    note("서울", "한국의 수도"),
    note("도쿄", "일본의 수도"),
    note("파리", "프랑스의 수도"),
  ];
  await answerPhotos(page, async () => {
    const city = cities[calls];
    calls += 1;
    if (calls > 1) await held;
    return city ? cardsOf(city) : providerFailed;
  });

  await page.goto("/decks");
  await addByHand(page, "노트 메뉴");
  await page.getByRole("textbox", { name: "노트 이름", exact: true }).fill("수도");
  await page.getByRole("button", { name: "만들기", exact: true }).click();
  await expect(page.getByRole("heading", { level: 1, name: "수도", exact: true })).toBeVisible();
  await addByHand(page);
  const sheet = page.getByRole("dialog", { name: "카드 추가", exact: true });
  await expect(sheet).toBeVisible();
  const photo = (name: string) => ({
    name,
    mimeType: "image/jpeg",
    buffer: Buffer.from(jpeg, "base64"),
  });
  await gather(page, [photo("one.jpg")]);
  await page.getByRole("button", { name: "카드 만들기", exact: true }).click();
  await page.getByRole("button", { name: "카드 1장 추가", exact: true }).click();
  await expect(page.getByRole("dialog")).toHaveCount(0);

  // The second import, closed while it reads.
  await addByHand(page);
  await expect(sheet).toBeVisible();
  await gather(page, [photo("two.jpg"), photo("three.jpg")]);
  await page.getByRole("button", { name: "2장으로 카드 만들기", exact: true }).click();
  await expect(page.getByText("사진 2장 중 0장 읽음", { exact: true })).toBeVisible();
  await expect(
    page.getByText("이 탭을 닫거나 새로 고치면 읽기를 멈춰요", { exact: true }),
  ).toBeVisible();
  await page.getByRole("button", { name: "닫기", exact: true }).click();
  await expect(page.getByRole("dialog")).toHaveCount(0);
  const bar = page.getByRole("button", { name: "사진 읽는 중 0/2", exact: true });
  await expect(bar).toBeVisible();
  await capture(page, "background-note");

  // Away by the app's own links: the job goes with the tab.
  await page.getByRole("link", { name: "홈", exact: true }).click();
  const start = page.getByRole("link", { name: "공부하기", exact: true });
  await expect(start).toBeVisible();
  await expect(bar).toBeVisible();
  await capture(page, "background-home");
  await start.click();
  const stop = page.getByRole("link", { name: "그만하기", exact: true });
  await expect(stop).toBeVisible();
  await expect(bar).toBeVisible();
  // The bar heads the page above study's own controls, at a phone's width and a desktop's.
  for (const width of [390, 1280]) {
    await page.setViewportSize({ width, height: width < 1024 ? 844 : 900 });
    const barBox = await bar.boundingBox();
    const stopBox = await stop.boundingBox();
    if (!barBox || !stopBox) throw new Error("the bar or 그만하기 is not laid out");
    expect(stopBox.y).toBeGreaterThanOrEqual(barBox.y + barBox.height);
  }
  await page.setViewportSize({ width: 390, height: 844 });
  await capture(page, "background-study");

  release();
  const ready = page.getByRole("button", { name: "카드 2장 확인하기", exact: true });
  await expect(ready).toBeVisible();
  // Reading ends with nothing opened over study.
  await expect(page.getByRole("dialog")).toHaveCount(0);
  await expect(stop).toBeVisible();
  await ready.click();
  await expect(
    page.getByRole("heading", { name: "카드 2장을 만들었어요", exact: true }),
  ).toBeVisible();
  await capture(page, "background-import");
});

test("opens a PDF in the page itself, and saves the cards of the pages picked", async ({
  page,
  context,
  baseURL,
}) => {
  if (!url || !key || !baseURL) throw new Error("skipped without local stack");
  test.setTimeout(90_000);
  const jar = new Map<string, string>();
  const auth = createServerClient(url, key, {
    cookies: {
      getAll: () => [...jar].map(([name, value]) => ({ name, value })),
      setAll: (cookies) => {
        for (const { name, value } of cookies) jar.set(name, value);
      },
    },
  });
  const email = `web-photo-pdf-${randomUUID()}@example.com`;
  const password = "web-photo-test-password";
  const signup = await auth.auth.signUp({ email, password });
  expect(signup.error).toBeNull();
  const userId = signup.data.user?.id;
  if (!userId) throw new Error("sign-up returned no fixture user");
  await context.addCookies([...jar].map(([name, value]) => ({ name, value, url: baseURL })));

  // The service here takes no PDF, so what it lets be picked is written into its answer.
  let offered = 0;
  await page.route("**/*", async (route) => {
    if (!route.request().headers()["next-action"]) return route.fallback();
    const response = await route.fetch();
    const body = await response.text();
    if (!body.includes('"pdf":null')) return route.fulfill({ response, body });
    offered += 1;
    return route.fulfill({
      response,
      body: body.replace('"pdf":null', '"pdf":{"pages":3,"maxMb":10}'),
    });
  });
  const strangers: string[] = [];
  page.on("request", (request) => {
    if (/pdfjs|\.pdf/u.test(request.url()) && !request.url().startsWith(baseURL))
      strangers.push(request.url());
  });
  const sent: Buffer[] = [];
  await answerPhotos(page, (photo) => {
    sent.push(photo);
    return cardsOf(note(`질문 ${String(sent.length)}`, "답"));
  });

  await page.setViewportSize({ width: 390, height: 844 });
  await page.goto("/decks");
  await addByHand(page, "노트 메뉴");
  await page.getByRole("textbox", { name: "노트 이름", exact: true }).fill("교재");
  await page.getByRole("button", { name: "만들기", exact: true }).click();
  await expect(page.getByRole("heading", { level: 1, name: "교재", exact: true })).toBeVisible();
  await addByHand(page);
  await expect(page.getByRole("dialog", { name: "카드 추가", exact: true })).toBeVisible();
  await page
    .getByLabel("PDF 파일", { exact: true })
    .setInputFiles({ name: "book.pdf", mimeType: "application/pdf", buffer: pdfOf(5) });
  expect(offered).toBeGreaterThan(0);
  await expect(page.getByText("book.pdf, 5쪽", { exact: true })).toBeVisible();
  // Each page near the screen is drawn: its picture stands in its place.
  const second = page.getByRole("checkbox", { name: "2쪽", exact: true });
  await expect(page.locator('[data-page="2"] span[style*="blob:"]')).toBeVisible();
  await second.check({ force: true });
  await page.getByRole("checkbox", { name: "4쪽", exact: true }).check({ force: true });
  await capture(page, "pdf-pages");
  await page.getByRole("button", { name: "2쪽으로 카드 만들기", exact: true }).click();
  await expect(
    page.getByRole("heading", { name: "카드 2장을 만들었어요", exact: true }),
  ).toBeVisible({ timeout: 20_000 });
  await expect(page.getByRole("button", { name: "4쪽, 카드 1장", exact: true })).toBeVisible();
  await capture(page, "pdf-list");
  expect(sent).toHaveLength(2);
  for (const photo of sent) expect(jpegSize(photo)?.height).toBe(2048);
  expect(strangers).toEqual([]);

  await page.getByRole("button", { name: "카드 2장 추가", exact: true }).click();
  await expect(page.getByRole("dialog")).toHaveCount(0);
  const client = createClient(url, key, { auth: { persistSession: false } });
  expect((await client.auth.signInWithPassword({ email, password })).error).toBeNull();
  const read = await client.from("cards").select("card_key").eq("user_id", userId);
  expect(read.error).toBeNull();
  expect(read.data?.map((card) => String(card.card_key)).sort()).toEqual(["질문 1", "질문 2"]);
});
