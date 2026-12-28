// The handler end to end, with Supabase and OpenRouter replaced by a recording fake fetch.
import assert from "node:assert/strict";
import { readConfig } from "./config.ts";
import { OPENROUTER_KEY_URL } from "../_shared/openrouter.ts";
import { createHandler, KEPT_MS } from "./handler.ts";

const ENV: Record<string, string> = {
  SUPABASE_URL: "https://project.supabase.test",
  SUPABASE_ANON_KEY: "anon-key",
  SUPABASE_SERVICE_ROLE_KEY: "service-role-key",
};
const KEY = "sk-or-v1-secret";

type Fake = {
  admin: boolean;
  key: string | null;
  provider: () => Response | Promise<Response>;
  asked: number;
  time: number;
  logs: unknown[];
};

function setUp(change: Partial<Fake> = {}) {
  const fake: Fake = {
    admin: true,
    key: KEY,
    provider: () =>
      Response.json({
        data: {
          label: "sk-or-v1-sec...ret",
          limit: 20,
          limit_remaining: 12.5,
          usage: 30,
          usage_monthly: 7.5,
        },
      }),
    asked: 0,
    time: Date.parse("2026-12-27T00:00:00Z"),
    logs: [],
    ...change,
  };
  const handler = createHandler({
    config: readConfig((name) => ENV[name]),
    fetch: async (input, init) => {
      const url = String(input);
      const headers = new Headers(init?.headers);
      if (url.endsWith("/auth/v1/user")) {
        return headers.get("Authorization") === "Bearer user-token"
          ? Response.json({ id: "00000000-0000-4000-8000-00000000000a" })
          : new Response(null, { status: 401 });
      }
      if (url.endsWith("/rpc/is_admin")) {
        // Asked as the caller, never as the service role.
        assert.equal(headers.get("apikey"), "anon-key");
        assert.equal(headers.get("Authorization"), "Bearer user-token");
        return Response.json(fake.admin);
      }
      if (url.endsWith("/rpc/provider_key")) return Response.json(fake.key);
      assert.equal(url, OPENROUTER_KEY_URL);
      assert.equal(headers.get("Authorization"), `Bearer ${KEY}`);
      fake.asked += 1;
      return await fake.provider();
    },
    now: () => fake.time,
    log: (entry) => fake.logs.push(entry),
  });
  const post = async (token = "user-token") => {
    const response = await handler(
      new Request("https://fn.test/admin-status", {
        method: "POST",
        headers: { Authorization: `Bearer ${token}` },
      }),
    );
    return { status: response.status, body: await response.json() };
  };
  return { fake, handler, post };
}

Deno.test("an admin gets the figures and neither the key nor its name", async () => {
  const { fake, post } = setUp();
  const answer = await post();
  assert.deepEqual(answer, {
    status: 200,
    body: {
      checked_at: "2026-12-27T00:00:00.000Z",
      openrouter: {
        state: "ok",
        latency_ms: 0,
        remaining_usd: 12.5,
        usage_usd: 30,
        month_usage_usd: 7.5,
      },
    },
  });
  assert.doesNotMatch(JSON.stringify([answer, fake.logs]), /sk-or/);
});

Deno.test("a key without a limit has no remaining amount", async () => {
  const { post } = setUp({
    provider: () =>
      Response.json({
        data: {
          limit: null,
          limit_remaining: null,
          usage: 1,
          usage_monthly: 1,
        },
      }),
  });
  assert.equal((await post()).body.openrouter.remaining_usd, null);
});

Deno.test("another user, a bad token and a GET reach no provider", async () => {
  const user = setUp({ admin: false });
  assert.deepEqual(await user.post(), {
    status: 403,
    body: { error: "forbidden" },
  });
  assert.equal((await user.post("someone-else")).status, 401);
  const get = await user.handler(new Request("https://fn.test/admin-status"));
  assert.equal(get.status, 405);
  await get.body?.cancel();
  assert.equal(user.fake.asked, 0);
});

Deno.test("the answer is kept for a minute, for an admin alone", async () => {
  const { fake, post } = setUp();
  await Promise.all([post(), post()]);
  fake.time += KEPT_MS - 1;
  await post();
  assert.equal(fake.asked, 1);
  fake.admin = false;
  assert.equal((await post()).status, 403);
  fake.admin = true;
  fake.time += 1;
  await post();
  assert.equal(fake.asked, 2);
});

Deno.test("a provider that fails is named as it failed", async () => {
  const cases: [Partial<Fake>, unknown][] = [
    [{ key: null }, { state: "no_key" }],
    [
      { provider: () => new Response("sk-or echoed", { status: 401 }) },
      { state: "refused", status: 401 },
    ],
    [
      { provider: () => Promise.reject(new TypeError("offline")) },
      { state: "unreachable" },
    ],
    [{ provider: () => new Response("<html>") }, { state: "unreadable" }],
    [{ provider: () => Response.json({ data: {} }) }, { state: "unreadable" }],
  ];
  for (const [change, openrouter] of cases) {
    const { post } = setUp(change);
    const answer = await post();
    assert.equal(answer.status, 200);
    assert.deepEqual(answer.body.openrouter, openrouter);
  }
});
