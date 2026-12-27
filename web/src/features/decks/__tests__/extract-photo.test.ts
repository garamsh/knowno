import { http, HttpResponse } from "msw";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { supabaseUrl, testUser } from "@/testing/mocks/handlers";
import { server } from "@/testing/mocks/server";
import { setRequestCookies } from "@/testing/next-headers";
import { jpegBytes, servePhotoCards } from "@/testing/photos";
import { signedInCookies } from "@/testing/session";
import { readPhoto, restOf } from "../extract-photo";

vi.mock("next/headers", () => import("@/testing/next-headers"));

const card = { kind: "note", type: "concept", front: "수도", answer: "서울", topic: "도시" };
beforeEach(async () => {
  servePhotoCards();
  vi.spyOn(console, "info").mockImplementation(() => undefined);
  setRequestCookies(await signedInCookies());
});
afterEach(() => {
  vi.unstubAllGlobals();
  vi.restoreAllMocks();
});

/** Everything the reading of one photo yields where the function gives [answers] in turn. */
async function readWith(...answers: { status?: number; body: unknown }[]) {
  server.use(
    http.post(`${supabaseUrl}/functions/v1/extract-cards`, () => {
      const answer = answers.shift();
      return HttpResponse.json(answer?.body as object, { status: answer?.status ?? 200 });
    }),
  );
  const file = new File([new Uint8Array(jpegBytes)], "photo.jpg", { type: "image/jpeg" });
  const parts = [];
  for await (const part of readPhoto(file, testUser.id, new AbortController().signal)) {
    if (part === "otherUser") throw new Error("the photo is the signed-in user's");
    parts.push(part);
  }
  return parts;
}

it.each([
  ["7", 7],
  ["30", 30],
  ["31", 30],
  ["0", 10],
  ["-5", 10],
  ["1.5", 10],
  ["Sun, 27 Dec 2026 10:00:00 GMT", 10],
  [undefined, 10],
])("a function too busy that says %j is left alone for %i s", (said, seconds) => {
  expect(restOf(said)).toBe(seconds * 1000);
});

describe("the parts of a photo", () => {
  it.each([
    [502, {}, { kind: "model" }],
    [503, {}, { kind: "service" }],
    [503, { error: "unavailable" }, { kind: "unavailable" }],
    [503, { error: "not_configured" }, { kind: "service" }],
    [403, { error: "suspended" }, { kind: "suspended" }],
    [403, { error: "forbidden" }, { kind: "service" }],
    [410, { error: "cursor_expired" }, { kind: "service" }],
    [413, {}, { kind: "refused" }],
    [415, {}, { kind: "refused" }],
    [422, { error: "no_cards" }, { kind: "noCards" }],
    [429, { photo_limit: 10, period: "month" }, { kind: "limit", limit: 10, period: "month" }],
    [429, {}, { kind: "service" }],
    [401, {}, { kind: "signIn" }],
    [200, { cards: [] }, { kind: "service" }],
  ])("reads a %i answer as the phone's failure kind", async (status, body, failure) => {
    expect(await readWith({ status, body })).toEqual([{ failure }]);
  });
  it("reads no session as signed out", async () => {
    setRequestCookies([]);
    expect(await readWith()).toEqual([{ failure: { kind: "signIn" } }]);
  });
  it("reads up to a photo's 500 cards, and refuses one past them", async () => {
    const many = (count: number) =>
      Array.from({ length: count }, (_, at) => ({ ...card, front: `수도 ${String(at)}` }));
    const [whole] = await readWith({ body: { cards: many(500) } });
    expect(whole && "cards" in whole && whole.cards.length).toBe(500);
    expect(await readWith({ body: { cards: many(501) } })).toEqual([
      { failure: { kind: "service" } },
    ]);
  });
  it("takes a later part of no card, whose unread places only the first part says", async () => {
    const unread = [{ line: "3줄", kind: "handwriting", box: { x: 0.5, y: 0.1, w: 0.2, h: 0.1 } }];
    expect(
      await readWith(
        { body: { cards: [card], set_id: "set", unread, partial: true, cursor: "next" } },
        { body: { cards: [], partial: false } },
      ),
    ).toMatchObject([
      { setId: "set", unread, cut: false, cursor: "next" },
      { cards: [], setId: null, unread: null, cut: false, cursor: null },
    ]);
  });
  it.each([
    [{ stopped: true }, true],
    [{ partial: true }, true],
    [{ partial: false }, false],
    [{}, false],
  ])("says of %j that the page held more cards than were made: %s", async (body, cut) => {
    expect(await readWith({ body: { cards: [card], ...body } })).toMatchObject([
      { cut, cursor: null },
    ]);
  });
  it("reads a connection that ends before the page as offline", async () => {
    vi.stubGlobal("fetch", () => Promise.resolve(new Response("event: answer\n")));
    expect(await readWith()).toEqual([{ failure: { kind: "offline" } }]);
  });
});
