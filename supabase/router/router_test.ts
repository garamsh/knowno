import { strict as assert } from "node:assert";

import { MAX_REQUEST_BYTES } from "../functions/assistant/message.ts";
import {
  createRouter,
  MAX_BODY_BYTES,
  type RouterDeps,
  VERIFY_JWT,
} from "./router.ts";

const SECRET = "a-test-secret-of-at-least-32-characters";
const NOW = 1_800_000_000_000;

function base64url(bytes: Uint8Array): string {
  return btoa(String.fromCharCode(...bytes))
    .replaceAll("+", "-").replaceAll("/", "_").replaceAll("=", "");
}

function unsigned(header: object, claims: object): string {
  return [header, claims]
    .map((part) => base64url(new TextEncoder().encode(JSON.stringify(part))))
    .join(".");
}

async function hs256(claims: object, secret = SECRET): Promise<string> {
  const data = unsigned({ alg: "HS256" }, claims);
  const key = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(secret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = await crypto.subtle.sign(
    "HMAC",
    key,
    new TextEncoder().encode(data),
  );
  return `${data}.${base64url(new Uint8Array(signature))}`;
}

function router(...published: unknown[]) {
  // Each fetch answers the next of [published] as its keys, and the last one from then on.
  const served: string[] = [];
  let fetches = 0;
  const handle = createRouter({
    jwtSecret: SECRET,
    jwksUrl: "http://auth.test/jwks.json",
    fetch: () => {
      const keys = published[Math.min(fetches++, published.length - 1)] ?? [];
      return Promise.resolve(Response.json({ keys }));
    },
    now: () => NOW,
    bodyBytesAtOnce: 100,
    bodyIdleMs: 1000,
    bodyMs: 5000,
    withBody: (request, body) => new Request(request, { body }),
    serve: (name, request) => {
      served.push(`${name} ${new URL(request.url).pathname}`);
      return Promise.resolve(new Response("served"));
    },
  });
  const send = async (path: string, token?: string, method = "POST") => {
    const response = await handle(
      new Request(`http://functions.test${path}`, {
        method,
        headers: token === undefined
          ? {}
          : { Authorization: `Bearer ${token}` },
      }),
    );
    await response.body?.cancel();
    return response.status;
  };
  return { send, served, fetches: () => fetches };
}

Deno.test("the router's functions and their verify_jwt are config.toml's", async () => {
  const config = await Deno.readTextFile("supabase/config.toml");
  const declared = [
    ...config.matchAll(
      /^\[functions\.([^\]\s]+)\]\s*\nverify_jwt = (true|false)$/gm,
    ),
  ].map((m): [string, boolean] => [m[1], m[2] === "true"]);

  assert.deepEqual([...VERIFY_JWT].sort(), declared.sort());
});

Deno.test("a request goes to the function its path names, with the path kept", async () => {
  const { send, served } = router();

  assert.equal(await send("/mcp/.well-known/x"), 200);
  assert.deepEqual(served, ["mcp /mcp/.well-known/x"]);
});

Deno.test("a path naming no function is not found, the router and shared code among them", async () => {
  const { send, served } = router();
  const token = await hs256({});

  for (const path of ["/", "/nothing", "/_shared", "/main"]) {
    assert.equal(await send(path, token), 404, path);
  }
  assert.deepEqual(served, []);
});

Deno.test("a function with verify_jwt takes a token signed with the secret and in time", async () => {
  const { send, served } = router();
  const good = await hs256({ exp: NOW / 1000 + 60 });

  assert.equal(await send("/assistant", good), 200);
  assert.equal(await send("/assistant"), 401);
  assert.equal(await send("/assistant", "sb_publishable_x"), 401);
  assert.equal(await send("/assistant", "a.b.c"), 401);
  assert.equal(await send("/assistant", await hs256({}, `${SECRET}x`)), 401);
  assert.equal(
    await send("/assistant", await hs256({ exp: NOW / 1000 })),
    401,
  );
  assert.equal(
    await send("/assistant", await hs256({ nbf: NOW / 1000 + 60 })),
    401,
  );
  assert.equal(
    await send("/assistant", `${unsigned({ alg: "none" }, {})}.`),
    401,
  );
  assert.deepEqual(served, ["assistant /assistant"]);
});

Deno.test("a preflight and a function without verify_jwt need no token", async () => {
  const { send } = router();

  assert.equal(await send("/assistant", undefined, "OPTIONS"), 200);
  assert.equal(await send("/review-sign-in"), 200);
});

Deno.test("an ES256 token is verified with the published key of its id, fetched once", async () => {
  const pair = await crypto.subtle.generateKey(
    { name: "ECDSA", namedCurve: "P-256" },
    true,
    ["sign", "verify"],
  );
  const sign = async (kid: string) => {
    const data = unsigned({ alg: "ES256", kid }, {});
    const signature = await crypto.subtle.sign(
      { name: "ECDSA", hash: "SHA-256" },
      pair.privateKey,
      new TextEncoder().encode(data),
    );
    return `${data}.${base64url(new Uint8Array(signature))}`;
  };
  const jwk = await crypto.subtle.exportKey("jwk", pair.publicKey);
  const { send, fetches } = router([{ ...jwk, kid: "one" }]);

  assert.equal(await send("/assistant", await sign("one")), 200);
  assert.equal(await send("/assistant", await sign("one")), 200);
  assert.equal(await send("/assistant", await sign("two")), 401);
  assert.equal(fetches(), 1);

  const recovering = router("not a list", [{ ...jwk, kid: "one" }]);
  assert.equal(await recovering.send("/assistant", await sign("one")), 401);
  assert.equal(await recovering.send("/assistant", await sign("one")), 200);
});

/** A router that holds [atOnce] bytes, whose function answers each request when `answer` is called. */
function holding(
  atOnce: number,
  serve?: RouterDeps["serve"],
  bodyIdleMs = 1000,
  bodyMs = 5000,
) {
  const waiting: (() => void)[] = [];
  let reached = 0;
  const handle = createRouter({
    jwtSecret: SECRET,
    jwksUrl: "http://auth.test/jwks.json",
    fetch: () => Promise.resolve(Response.json({ keys: [] })),
    now: () => NOW,
    bodyBytesAtOnce: atOnce,
    bodyIdleMs,
    bodyMs,
    withBody: (request, body) => new Request(request, { body }),
    serve: serve ?? (() => {
      reached++;
      return new Promise((done) =>
        waiting.push(() => done(new Response("served")))
      );
    }),
  });
  const post = (length: number, headers: Record<string, string> = {}) => {
    const request = new Request("http://functions.test/mcp", {
      method: "POST",
      headers: { "Content-Length": String(length), ...headers },
      body: new Uint8Array(length),
    });
    return { request, response: handle(request) };
  };
  const answer = () => waiting.splice(0).forEach((done) => done());
  return { handle, post, answer, reached: () => reached };
}

Deno.test("a body past what is held at once is refused unread, until another is answered", async () => {
  const { post, answer, reached } = holding(100);
  const first = post(60);
  const second = post(60);

  const refused = await second.response;
  assert.equal(refused.status, 503);
  assert.equal(refused.headers.get("Retry-After"), "10");
  assert.equal(second.request.bodyUsed, false);
  await refused.body?.cancel();
  assert.equal(reached(), 1);

  answer();
  await (await first.response).body?.cancel();
  const third = post(60);
  answer();
  assert.equal((await third.response).status, 200);
});

Deno.test("a request with no body is served while bodies fill what is held", async () => {
  const { handle, post, answer } = holding(100);
  const full = post(100);
  const probe = handle(new Request("http://functions.test/mcp"));
  await Promise.resolve();
  await new Promise((done) => setTimeout(done, 0));
  answer();

  assert.equal((await probe).status, 200);
  await (await full.response).body?.cancel();
});

Deno.test("a function that throws gives its body's room back", async () => {
  let calls = 0;
  const { post } = holding(100, () => {
    if (calls++ === 0) return Promise.reject(new Error("the worker died"));
    return Promise.resolve(new Response("served"));
  });

  await assert.rejects(post(100).response, /the worker died/);
  assert.equal((await post(100).response).status, 200);
});

Deno.test("a body that does not say its length takes the largest one's room and is cut past it", async () => {
  const read: number[] = [];
  const { handle } = holding(MAX_BODY_BYTES, async (_name, request) => {
    read.push((await request.arrayBuffer()).byteLength);
    return new Response("served");
  });
  const send = (length: number, headers: Record<string, string>) =>
    handle(
      new Request("http://functions.test/mcp", {
        method: "POST",
        headers,
        body: new ReadableStream({
          start(controller) {
            controller.enqueue(new Uint8Array(length));
            controller.close();
          },
        }),
      }),
    );

  // A Content-Length beside a chunked body says nothing of it.
  const chunked = { "Transfer-Encoding": "chunked", "Content-Length": "1" };
  for (const headers of [{} as Record<string, string>, chunked]) {
    assert.equal((await send(5, headers)).status, 200);
    await assert.rejects(send(MAX_BODY_BYTES + 1, headers), /is past/);
  }
  assert.deepEqual(read, [5, 5]);

  const small = holding(MAX_BODY_BYTES - 1);
  assert.equal(
    (await small.handle(
      new Request("http://functions.test/mcp", {
        method: "POST",
        body: new ReadableStream({ start: (c) => c.close() }),
      }),
    )).status,
    503,
  );
});

Deno.test("a body past the largest one is too large, not to be sent again", async () => {
  const { handle, reached } = holding(MAX_BODY_BYTES * 2);
  const response = await handle(
    new Request("http://functions.test/mcp", {
      method: "POST",
      headers: { "Content-Length": String(MAX_BODY_BYTES + 1) },
      body: "x",
    }),
  );

  assert.equal(response.status, 413);
  await response.body?.cancel();
  assert.equal(reached(), 0);
});

Deno.test("a body that stops arriving is answered 408 and gives its room back", async () => {
  const { handle, post } = holding(MAX_BODY_BYTES, async (_name, request) => {
    await request.arrayBuffer();
    return new Response("served");
  }, 100);
  const send = (body: ReadableStream) =>
    handle(
      new Request("http://functions.test/mcp", { method: "POST", body }),
    );

  const silent = await send(new ReadableStream());
  assert.equal(silent.status, 408);
  await silent.body?.cancel();
  assert.equal((await post(10).response).status, 200);

  // Each part arrives within the wait, though the whole takes longer than it.
  let parts = 0;
  const slow = await send(
    new ReadableStream({
      async pull(controller) {
        await new Promise((done) => setTimeout(done, 40));
        controller.enqueue(new Uint8Array(1));
        if (++parts === 5) controller.close();
      },
    }),
  );
  assert.equal(slow.status, 200);
});

Deno.test("a body still arriving when its time is up is answered 408", async () => {
  const { handle, post } = holding(
    MAX_BODY_BYTES,
    async (_name, request) => {
      await request.arrayBuffer();
      return new Response("served");
    },
    100,
    200,
  );
  let timer: ReturnType<typeof setInterval> | undefined;
  const endless = await handle(
    new Request("http://functions.test/mcp", {
      method: "POST",
      body: new ReadableStream({
        start(controller) {
          timer = setInterval(
            () => controller.enqueue(new Uint8Array(1)),
            20,
          );
        },
        cancel: () => clearInterval(timer),
      }),
    }),
  );

  assert.equal(endless.status, 408);
  await endless.body?.cancel();
  assert.equal((await post(10).response).status, 200);
});

/** A router that holds 100 bytes, whose function streams an answer the test ends. */
function streamed() {
  const open: ReadableStreamDefaultController<Uint8Array>[] = [];
  let cancelled = 0;
  const { post } = holding(100, () =>
    Promise.resolve(
      new Response(
        new ReadableStream<Uint8Array>({
          start: (controller) => void open.push(controller),
          cancel: () => void cancelled++,
        }),
        { headers: { "Content-Type": "text/event-stream; charset=utf-8" } },
      ),
    ));
  return { post, open, cancelled: () => cancelled };
}

/** The status a full-size request gets now, its answer dropped. */
async function full(post: ReturnType<typeof holding>["post"]) {
  const response = await post(100).response;
  await response.body?.cancel();
  return response.status;
}

Deno.test("a streamed answer keeps its body's room until it ends", async () => {
  const { post, open } = streamed();
  const first = await post(100).response;

  assert.equal(await full(post), 503);
  open[0].enqueue(new TextEncoder().encode("data: 1\n\n"));
  open[0].close();
  assert.equal(await first.text(), "data: 1\n\n");
  assert.equal(await full(post), 200);
});

Deno.test("a streamed answer that is cancelled or fails gives its room back", async () => {
  const { post, open, cancelled } = streamed();

  await (await post(100).response).body?.cancel();
  assert.equal(cancelled(), 1);

  const failing = await post(100).response;
  assert.equal(failing.status, 200);
  open[1].error(new Error("the worker died"));
  await assert.rejects(failing.text(), /the worker died/);
  assert.equal(await full(post), 200);
});

Deno.test("assistant takes a body as large as its own limit, past other functions'", async () => {
  const { handle } = holding(
    96 * 1024 * 1024,
    () => Promise.resolve(new Response("served")),
  );
  const status = async (name: string, length: number) => {
    const response = await handle(
      new Request(`http://functions.test/${name}`, {
        method: "POST",
        headers: {
          "Content-Length": String(length),
          "Authorization": `Bearer ${await hs256({ exp: NOW / 1000 + 60 })}`,
        },
        body: new Uint8Array(1),
      }),
    );
    await response.body?.cancel();
    return response.status;
  };

  assert.equal(await status("assistant", MAX_REQUEST_BYTES), 200);
  assert.equal(await status("assistant", 32 * 1024 * 1024 + 1), 413);
  assert.equal(await status("mcp", MAX_REQUEST_BYTES), 413);
});
