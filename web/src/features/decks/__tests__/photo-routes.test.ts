import { once } from "node:events";
import { createServer } from "node:http";
import { http, HttpResponse, passthrough } from "msw";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { POST as readPhotoRoute } from "@/app/api/photo-cards/route";
import { POST as refineRoute } from "@/app/api/photo-cards/refine/route";
import { readEvents } from "@/supabase/event-stream";
import { otherUser, supabaseUrl, testAccessToken, testUser } from "@/testing/mocks/handlers";
import { server } from "@/testing/mocks/server";
import { setRequestCookies } from "@/testing/next-headers";
import { jpegBytes } from "@/testing/photos";
import { signedInCookies } from "@/testing/session";

vi.mock("next/headers", () => import("@/testing/next-headers"));

const card = { kind: "note", type: "concept", front: "수도", answer: "서울", topic: "도시" };
const image = Buffer.from(jpegBytes).toString("base64");
const read = `${supabaseUrl}/functions/v1/extract-cards`;
const refine = `${supabaseUrl}/functions/v1/assistant/refine`;
const routes = [
  ["the reading", readPhotoRoute, read, 3 * 1024 * 1024],
  ["the refining", refineRoute, refine, 5 * 1024 * 1024],
] as const;

const log = vi.spyOn(console, "info");
beforeEach(async () => {
  log.mockReset().mockImplementation(() => undefined);
  setRequestCookies(await signedInCookies());
});
afterEach(() => {
  vi.useRealTimers();
});

/** A request as the browser sends one from a page of [site]. */
function request(
  body: BodyInit,
  {
    headers,
    ...init
  }: Omit<RequestInit, "headers"> & { headers?: Record<string, string>; duplex?: "half" } = {},
  site = "same-origin",
) {
  return new Request("https://knowno.test/api/photo-cards", {
    method: "POST",
    body,
    headers: { "Sec-Fetch-Site": site, "Import-Owner": testUser.id, ...headers },
    ...init,
  });
}
/** A body of [chunk] over and over, without an end, and how many of them were taken of it. */
function endless(chunk: Uint8Array) {
  const taken = { count: 0 };
  const body = new ReadableStream<Uint8Array>(
    {
      pull(controller) {
        taken.count += 1;
        controller.enqueue(chunk);
      },
    },
    { highWaterMark: 0 },
  );
  return { body, taken };
}
const photo = new Uint8Array(jpegBytes);

/** The answers [response] streams, in their order. */
async function answersOf(response: Response) {
  if (!response.body) throw new Error("no stream");
  const answers: unknown[] = [];
  for await (const event of readEvents(response.body)) answers.push(JSON.parse(event.data));
  return answers;
}

/** What the event [next] read holds. */
function dataOf(next: IteratorResult<{ data: string }, void>): unknown {
  if (next.done) throw new Error("the stream ended");
  return JSON.parse(next.value.data);
}

describe.each(routes)("%s's address", (_, route, upstream, most) => {
  /** Counts what reaches the function. */
  function counted() {
    const sent = { count: 0 };
    server.use(
      http.post(upstream, () => {
        sent.count += 1;
        return HttpResponse.json({ cards: [card] });
      }),
    );
    return sent;
  }
  it("passes a signed-in user's own request on", async () => {
    const sent = counted();
    const response = await route(request(photo));
    await response.text();
    expect([response.status, sent.count]).toEqual([200, 1]);
    expect(response.headers.get("Cache-Control")).toBe("no-store");
  });
  it("refuses one with no session before the function is called", async () => {
    const sent = counted();
    setRequestCookies([]);
    expect((await route(request(photo))).status).toBe(401);
    expect(sent.count).toBe(0);
  });
  it.each(["cross-site", "same-site", "none"])(
    "refuses one the browser says came %s, signed in or not",
    async (site) => {
      const sent = counted();
      expect((await route(request(photo, {}, site))).status).toBe(403);
      expect(sent.count).toBe(0);
    },
  );
  it("refuses an import of another user than the session's, and one that names none", async () => {
    const sent = counted();
    for (const headers of [{ "Import-Owner": otherUser.id }, { "Import-Owner": "" }]) {
      const response = await route(request(photo, { headers }));
      expect(response.status).toBe(403);
      expect(await response.json()).toEqual({ error: "other_user" });
    }
    expect(sent.count).toBe(0);
  });
  it("reads nothing of a body before the session is verified, and stops reading one at its bound", async () => {
    const sent = counted();
    const mebibyte = new Uint8Array(1024 * 1024);
    const refused = endless(mebibyte);
    setRequestCookies([]);
    expect((await route(request(refused.body, { duplex: "half" }))).status).toBe(401);
    expect(refused.taken.count).toBe(0);
    setRequestCookies(await signedInCookies());
    const large = endless(mebibyte);
    expect((await route(request(large.body, { duplex: "half" }))).status).toBe(413);
    expect(large.taken.count).toBe(most / mebibyte.length + 1);
    expect(sent.count).toBe(0);
  });
  it("takes a body of its bound and refuses one a byte past it", async () => {
    const sent = counted();
    const body = (size: number) => {
      const bytes = new Uint8Array(size);
      bytes.set(jpegBytes);
      return bytes;
    };
    const taken = await route(request(body(most)));
    await taken.text();
    expect([taken.status, sent.count]).toEqual([200, 1]);
    expect((await route(request(body(most + 1)))).status).toBe(413);
    expect(sent.count).toBe(1);
  });
});

describe("the reading of a photo", () => {
  it("refuses what is no JPEG, PNG or WebP", async () => {
    expect((await readPhotoRoute(request("text"))).status).toBe(415);
    expect((await readPhotoRoute(request(""))).status).toBe(415);
  });
  it("streams each part of a page as it is read, sending the cursor back with the same photo", async () => {
    const bodies: unknown[] = [];
    const { promise: held, resolve: release } = Promise.withResolvers<void>();
    const parts = [
      { cards: [card], partial: true, cursor: "next" },
      { cards: [], partial: false },
    ];
    server.use(
      http.post(read, async ({ request }) => {
        expect(request.headers.get("authorization")).toBe(`Bearer ${testAccessToken}`);
        bodies.push(await request.json());
        if (bodies.length === 2) await held;
        return HttpResponse.json(parts[bodies.length - 1]);
      }),
    );
    const response = await readPhotoRoute(request(photo));
    expect(response.headers.get("Content-Type")).toBe("text/event-stream");
    if (!response.body) throw new Error("no stream");
    const events = readEvents(response.body);
    // The first part comes while the second is still being read.
    const first = await events.next();
    expect(dataOf(first)).toEqual({ status: 200, body: parts[0] });
    release();
    const second = await events.next();
    expect(dataOf(second)).toEqual({ status: 200, body: parts[1] });
    expect((await events.next()).done).toBe(true);
    expect(bodies).toEqual([
      { image, unread: true },
      { image, unread: true, cursor: "next" },
    ]);
  });
  it("passes on that the function is too busy with how long it asks to rest, sending the photo once", async () => {
    let count = 0;
    server.use(
      http.post(read, () => {
        count += 1;
        return HttpResponse.json(
          { error: "busy" },
          { status: 503, headers: { "Retry-After": "7" } },
        );
      }),
    );
    expect(await answersOf(await readPhotoRoute(request(photo)))).toEqual([
      { status: 503, body: { error: "busy" }, retryAfter: "7" },
    ]);
    expect(count).toBe(1);
  });
  it("reads a page on from the cursor the browser names", async () => {
    const bodies: unknown[] = [];
    server.use(
      http.post(read, async ({ request }) => {
        bodies.push(await request.json());
        return HttpResponse.json({ cards: [], partial: false });
      }),
    );
    // Longer than the headers of a request may be together.
    const cursor = "가".repeat(20_000);
    const headers = { "Photo-Length": String(photo.length) };
    await answersOf(await readPhotoRoute(request(new Blob([photo, cursor]), { headers })));
    expect(bodies).toEqual([{ image, unread: true, cursor }]);
  });
  it("refuses a length that is none, and a photo past its bound with a cursor after it", async () => {
    const sized = (length: string, body: BodyInit) =>
      readPhotoRoute(request(body, { headers: { "Photo-Length": length } }));
    expect((await sized("four", photo)).status).toBe(400);
    expect((await sized("-1", photo)).status).toBe(400);
    const large = new Uint8Array(3 * 1024 * 1024 + 1);
    large.set(jpegBytes);
    expect((await sized(String(large.length), new Blob([large, "next"]))).status).toBe(413);
  });
  it("reads on only from a cursor beside partial true", async () => {
    for (const body of [
      { cards: [card], partial: "yes", cursor: "next" },
      { cards: [card], partial: true },
      { cards: [card], partial: true, cursor: "" },
      { cards: [card], cursor: "next" },
    ]) {
      server.use(http.post(read, () => HttpResponse.json(body)));
      expect(await answersOf(await readPhotoRoute(request(photo)))).toEqual([
        { status: 200, body },
      ]);
    }
  });
  it("stops at the part under way once the browser goes, never asking for the rest of the page", async () => {
    const { promise: arrived, resolve: arrive } = Promise.withResolvers<void>();
    let count = 0;
    server.use(
      http.post(read, async () => {
        count += 1;
        if (count === 1) return HttpResponse.json({ cards: [card], partial: true, cursor: "a" });
        arrive();
        return new Promise<never>(() => undefined);
      }),
    );
    const response = await readPhotoRoute(request(photo));
    const reader = response.body?.getReader();
    await reader?.read();
    await arrived;
    await reader?.cancel();
    await vi.waitFor(() => {
      expect(log).toHaveBeenCalledTimes(2);
    });
    expect(JSON.parse(String(log.mock.calls[1]?.[0]))).toMatchObject({ status: "left" });
    expect(count).toBe(2);
  });
  it("passes a failure on with its body, sending the photo once", async () => {
    let count = 0;
    server.use(
      http.post(read, () => {
        count += 1;
        return HttpResponse.json({ error: "model_error" }, { status: 502 });
      }),
    );
    expect(await answersOf(await readPhotoRoute(request(photo)))).toEqual([
      { status: 502, body: { error: "model_error" } },
    ]);
    expect(count).toBe(1);
  });
  describe("over a real connection", () => {
    /** The function's stand-in: the requests it read whole, and whether it drops them then. */
    const upstream = { got: 0, drops: false };
    const local = createServer((incoming, outgoing) => {
      incoming.resume().on("end", () => {
        upstream.got += 1;
        if (upstream.drops) incoming.socket.destroy();
        else
          outgoing
            .setHeader("Content-Type", "application/json")
            .end(JSON.stringify({ cards: [card] }));
      });
    });
    let address = "";
    beforeEach(async () => {
      Object.assign(upstream, { got: 0, drops: false });
      local.listen(0, "127.0.0.1");
      await once(local, "listening");
      const at = local.address();
      if (at === null || typeof at === "string") throw new Error("no port");
      address = `http://127.0.0.1:${String(at.port)}/`;
    });
    afterEach(async () => {
      vi.unstubAllGlobals();
      local.closeAllConnections();
      local.close();
      await once(local, "close");
    });
    /** Sends the requests for the function to [addresses] in turn, the last for the rest. */
    function sendTo(...addresses: (string | Error)[]) {
      const sent = { count: 0 };
      const onward = globalThis.fetch;
      server.use(http.post(/^http:\/\/(127\.0\.0\.1|nowhere\.invalid)/u, () => passthrough()));
      vi.stubGlobal("fetch", (input: RequestInfo | URL, init?: RequestInit) => {
        if (input !== read) return onward(input, init);
        const to = addresses[Math.min(sent.count, addresses.length - 1)];
        sent.count += 1;
        return typeof to === "string" ? onward(to, init) : Promise.reject(to ?? new Error("none"));
      });
      return sent;
    }
    /** An address nothing listens at. */
    async function closedAddress() {
      const closed = createServer().listen(0, "127.0.0.1");
      await once(closed, "listening");
      const at = closed.address();
      closed.close();
      await once(closed, "close");
      if (at === null || typeof at === "string") throw new Error("no port");
      return `http://127.0.0.1:${String(at.port)}/`;
    }

    it("sends a photo once more after a refused connection, and logs one line without the photo or the token", async () => {
      sendTo(await closedAddress(), address);
      expect(await answersOf(await readPhotoRoute(request(photo)))).toMatchObject([
        { status: 200 },
      ]);
      expect(upstream.got).toBe(1);
      expect(log).toHaveBeenCalledTimes(1);
      const line = String(log.mock.calls[0]?.[0]);
      expect(JSON.parse(line)).toMatchObject({
        event: "read_photo",
        status: 200,
        attempts: 2,
        cards: 1,
        ms: expect.any(Number) as unknown,
      });
      expect(line).not.toContain(testAccessToken);
      expect(line).not.toContain(image);
    });
    it("sends it once more after an address not found and a connection not taken in time", async () => {
      const slow = new TypeError("fetch failed", {
        cause: Object.assign(new Error("slow"), { code: "UND_ERR_CONNECT_TIMEOUT" }),
      });
      for (const first of ["http://nowhere.invalid/", slow]) {
        const sent = sendTo(first, address);
        expect(await answersOf(await readPhotoRoute(request(photo)))).toMatchObject([
          { status: 200 },
        ]);
        expect(sent.count).toBe(2);
        vi.unstubAllGlobals();
      }
    });
    it("gives up after a second refused connection", async () => {
      const sent = sendTo(await closedAddress());
      expect(await answersOf(await readPhotoRoute(request(photo)))).toMatchObject([
        { status: 503 },
      ]);
      expect(sent.count).toBe(2);
    });
    it("sends it once where the connection drops after the photo was sent", async () => {
      upstream.drops = true;
      const sent = sendTo(address);
      expect(await answersOf(await readPhotoRoute(request(photo)))).toMatchObject([
        { status: 503 },
      ]);
      expect([sent.count, upstream.got]).toEqual([1, 1]);
    });
  });
  it("waits out the function's worst case, about 135 s, and stops before its 150 s wall clock, sending once", async () => {
    vi.useFakeTimers({ toFake: ["setTimeout", "clearTimeout"] });
    // Node's own timeout signal runs on a timer the fake clock does not move; this one does.
    const timeouts = vi.spyOn(AbortSignal, "timeout").mockImplementation((ms) => {
      const controller = new AbortController();
      setTimeout(() => {
        controller.abort(new DOMException("signal timed out", "TimeoutError"));
      }, ms);
      return controller.signal;
    });
    for (const [answersIn, status] of [
      [139_000, 200],
      [600_000, 503],
    ] as const) {
      let count = 0;
      const { promise: arrived, resolve: arrive } = Promise.withResolvers<void>();
      server.use(
        http.post(read, async () => {
          count += 1;
          const answered = new Promise((done) => setTimeout(done, answersIn));
          arrive();
          await answered;
          return HttpResponse.json({ cards: [card] });
        }),
      );
      const answers = answersOf(await readPhotoRoute(request(photo)));
      await arrived;
      await vi.advanceTimersByTimeAsync(149_000);
      expect(await answers).toMatchObject([{ status }]);
      expect(count).toBe(1);
    }
    timeouts.mockRestore();
  });
});

describe("the reading of a photo again", () => {
  const set = "6c1f7e0a-0000-4000-8000-000000000001";
  const again = (reread: string) =>
    new Request(`https://knowno.test/api/photo-cards?reread=${reread}`, {
      method: "POST",
      body: photo,
      headers: { "Sec-Fetch-Site": "same-origin", "Import-Owner": testUser.id },
    });
  it("names the set of its cards beside the same photo, and sends it once whatever comes", async () => {
    const bodies: unknown[] = [];
    server.use(
      http.post(read, async ({ request }) => {
        bodies.push(await request.json());
        return HttpResponse.error();
      }),
    );
    expect(await answersOf(await readPhotoRoute(again(set)))).toMatchObject([{ status: 503 }]);
    expect(bodies).toEqual([{ image, unread: true, reread: set }]);
  });
  it("refuses a set that is no uuid before the function is called", async () => {
    let count = 0;
    server.use(
      http.post(read, () => {
        count += 1;
        return HttpResponse.json({ cards: [card] });
      }),
    );
    expect((await readPhotoRoute(again("other"))).status).toBe(400);
    expect(count).toBe(0);
  });
});

describe("the refining of cards", () => {
  it("passes the body and the function's own status and answer through, logging neither", async () => {
    let got: unknown;
    server.use(
      http.post(refine, async ({ request }) => {
        got = await request.json();
        return HttpResponse.json({ error: "no_changes" }, { status: 422 });
      }),
    );
    const body = { set_ids: ["a"], cards: [], ask: { kind: "shorter" } };
    const response = await refineRoute(request(JSON.stringify(body)));
    expect(response.status).toBe(422);
    expect(await response.json()).toEqual({ error: "no_changes" });
    expect(got).toEqual(body);
    expect(JSON.parse(String(log.mock.calls[0]?.[0]))).toEqual({
      event: "refine_cards",
      status: 422,
      ms: expect.any(Number) as unknown,
    });
  });
  it("answers 503 where the function cannot be reached", async () => {
    server.use(http.post(refine, () => HttpResponse.error()));
    expect((await refineRoute(request("{}"))).status).toBe(503);
  });
});
