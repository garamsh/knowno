import { strict as assert } from "node:assert";

import { createRouter, VERIFY_JWT } from "./router.ts";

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
