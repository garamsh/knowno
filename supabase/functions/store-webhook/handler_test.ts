// The handler end to end, with the database and RevenueCat's REST API replaced by a recording fake
// fetch. The suite runs without write or network permission, so a write anywhere fails the run.
import assert from "node:assert/strict";
import { readConfig } from "./config.ts";
import { createHandler, type LogEntry } from "./handler.ts";

const SUPABASE_URL = "https://project.supabase.test";
const SERVICE_ROLE_KEY = "service-role-key";
const AUTHORIZATION = "Bearer webhook-value-from-vault";
const API_KEY = "sk_revenuecat_secret";
const USER = "00000000-0000-4000-8000-00000000000b";
const OTHER = "00000000-0000-4000-8000-00000000000c";
const FUTURE = "2026-12-10T12:00:00Z";
const PAST = "2026-11-01T12:00:00Z";

const ENV: Record<string, string> = {
  SUPABASE_URL,
  SUPABASE_SERVICE_ROLE_KEY: SERVICE_ROLE_KEY,
};

type Fake = {
  /** What `store_secrets` answers, or a status. */
  secrets:
    | { webhook_authorization: string | null; api_key: string | null }
    | number
    | "offline";
  /** RevenueCat's answer: the subscriber's JSON, a status, or "offline". */
  revenuecat: unknown | number | "offline";
  /** RevenueCat's answers to the reads after the first, in order, the last kept. */
  later?: unknown[];
  /** What `apply_store_entitlement` answers, or a status. */
  apply: string | number | "offline";
  /** RevenueCat's answer for another user id, by id; a user with none is not served. */
  others?: Record<string, unknown>;
  /** What `/auth/v1/user` answers for the token "session-token": a user, or a status. */
  session?: Record<string, unknown> | number;
  /** A status `record_store_payments` answers instead of taking the payments. */
  record?: number;
  /** What `store_sync_begin` answers. */
  allowed?: boolean;
  calls: { url: string; headers: Headers; body: unknown }[];
};

/** A subscriber with the entitlement `plus` as RevenueCat answers it. */
const subscriber = (
  entitlement: Record<string, unknown> | null,
  subscription: Record<string, unknown> = {
    expires_date: FUTURE,
    unsubscribe_detected_at: null,
  },
) => ({
  request_date_ms: Date.parse("2026-11-10T12:00:00Z"),
  subscriber: {
    entitlements: entitlement === null ? {} : {
      plus: { product_identifier: "plus_monthly", ...entitlement },
    },
    subscriptions: { plus_monthly: subscription },
  },
});

const fake = (overrides: Partial<Fake> = {}): Fake => ({
  secrets: { webhook_authorization: AUTHORIZATION, api_key: API_KEY },
  revenuecat: subscriber({ expires_date: FUTURE }),
  apply: "granted",
  calls: [],
  ...overrides,
});

function respond(
  state: Fake,
  input: string | URL | Request,
  init?: RequestInit,
): Response {
  const url = String(input);
  const body: unknown = JSON.parse(String(init?.body ?? "null"));
  state.calls.push({ url, headers: new Headers(init?.headers), body });
  if (url === `${SUPABASE_URL}/rest/v1/rpc/store_secrets`) {
    if (state.secrets === "offline") throw new TypeError("error sending");
    if (typeof state.secrets === "number") {
      return Response.json({}, { status: state.secrets });
    }
    return Response.json([state.secrets]);
  }
  if (url === `${SUPABASE_URL}/auth/v1/user`) {
    const token = new Headers(init?.headers).get("Authorization");
    if (token !== "Bearer session-token" || state.session === undefined) {
      return Response.json({}, { status: 401 });
    }
    if (typeof state.session === "number") {
      return Response.json({}, { status: state.session });
    }
    return Response.json(state.session);
  }
  if (url === `${SUPABASE_URL}/rest/v1/rpc/store_sync_begin`) {
    return Response.json(state.allowed ?? true);
  }
  if (url === `${SUPABASE_URL}/rest/v1/rpc/apply_store_entitlement`) {
    if (state.apply === "offline") throw new TypeError("error sending");
    if (typeof state.apply === "number") {
      return Response.json({}, { status: state.apply });
    }
    return Response.json(state.apply);
  }
  if (url === `${SUPABASE_URL}/rest/v1/rpc/record_store_payments`) {
    if (state.record !== undefined) {
      return Response.json({}, { status: state.record });
    }
    return Response.json(1);
  }
  if (url === `https://api.revenuecat.com/v1/subscribers/${USER}`) {
    const read = reads(state).filter((c) => c.url === url).length;
    if (read > 1 && state.later !== undefined) {
      return Response.json(
        state.later[Math.min(read - 2, state.later.length - 1)],
      );
    }
    if (state.revenuecat === "offline") throw new TypeError("error sending");
    if (typeof state.revenuecat === "number") {
      return Response.json({}, { status: state.revenuecat });
    }
    return Response.json(state.revenuecat);
  }
  const other = Object.entries(state.others ?? {}).find(([id]) =>
    url === `https://api.revenuecat.com/v1/subscribers/${id}`
  );
  if (other !== undefined) return Response.json(other[1]);
  throw new Error(`unexpected request ${url}`);
}

const fakeFetch = (state: Fake): typeof fetch => (input, init) =>
  new Promise((resolve) => resolve(respond(state, input, init)));

const event = (overrides: Record<string, unknown> = {}) => ({
  api_version: "1.0",
  event: {
    type: "INITIAL_PURCHASE",
    app_user_id: USER,
    environment: "PRODUCTION",
    ...overrides,
  },
});

async function call(
  state: Fake,
  body: unknown = event(),
  options: {
    method?: string;
    path?: string;
    env?: Record<string, string>;
    authorization?: string | null;
  } = {},
): Promise<{ response: Response; text: string; logs: LogEntry[] }> {
  const logs: LogEntry[] = [];
  const handler = createHandler({
    config: readConfig((name) => (options.env ?? ENV)[name]),
    fetch: fakeFetch(state),
    log: (entry) => logs.push(entry),
  });
  const authorization = options.authorization === undefined
    ? AUTHORIZATION
    : options.authorization;
  const response = await handler(
    new Request(
      `${SUPABASE_URL}/functions/v1/store-webhook${options.path ?? ""}`,
      {
        method: options.method ?? "POST",
        headers: authorization === null ? {} : { Authorization: authorization },
        body: options.method === "GET"
          ? null
          : typeof body === "string"
          ? body
          : JSON.stringify(body),
      },
    ),
  );
  return { response, text: await response.clone().text(), logs };
}

const applies = (state: Fake) =>
  state.calls.filter((c) => c.url.endsWith("/apply_store_entitlement"));
const reads = (state: Fake) =>
  state.calls.filter((c) => c.url.startsWith("https://api.revenuecat.com/"));
const readIds = (state: Fake) => [
  ...new Set(reads(state).map((c) => c.url.split("/").pop())),
];

Deno.test("a purchase reads the user's entitlements and grants Pro until their end, renewing", async () => {
  const state = fake();
  const { response, logs } = await call(state);
  assert.equal(response.status, 200);
  assert.deepEqual(await response.json(), {
    outcome: "applied",
    result: "granted",
  });
  assert.deepEqual(logs, [{ outcome: "applied", result: "granted" }]);
  const [read] = reads(state);
  assert.equal(read?.headers.get("Authorization"), `Bearer ${API_KEY}`);
  assert.deepEqual(applies(state).map((c) => c.body), [{
    user_id: USER,
    plan: "pro",
    ends_at: FUTURE.replace("Z", ".000Z"),
    renews: true,
  }]);
});

Deno.test("the plan comes from the read, not from the event: a cancellation event whose read still shows the entitlement keeps it", async () => {
  const state = fake({ apply: "unchanged" });
  const { response } = await call(state, event({ type: "EXPIRATION" }));
  assert.deepEqual(await response.json(), {
    outcome: "applied",
    result: "unchanged",
  });
  assert.equal((applies(state)[0]?.body as { plan: string }).plan, "pro");
});

Deno.test("each outcome of the database is passed on", async () => {
  for (const result of ["granted", "changed", "ended", "unchanged"]) {
    const { response } = await call(fake({ apply: result }));
    assert.equal(response.status, 200, result);
    assert.deepEqual(await response.json(), { outcome: "applied", result });
  }
});

Deno.test("no entitlement ends the grant, whatever the event", async () => {
  for (
    const type of ["EXPIRATION", "CANCELLATION", "REFUND", "BILLING_ISSUE"]
  ) {
    const state = fake({ revenuecat: subscriber(null), apply: "ended" });
    const { response } = await call(state, event({ type }));
    assert.deepEqual(await response.json(), {
      outcome: "applied",
      result: "ended",
    }, type);
    assert.deepEqual(applies(state).map((c) => c.body), [{
      user_id: USER,
      plan: null,
      ends_at: null,
      renews: false,
    }], type);
  }
});

const applied = (state: Fake) =>
  applies(state).map((c) => {
    const { plan, ends_at, renews } = c.body as Record<string, unknown>;
    return { plan, ends_at, renews };
  });
const iso = (time: string) => time.replace("Z", ".000Z");

Deno.test("an entitlement past its end is applied with that end, renewing until the store says it will not", async () => {
  const late = fake({ revenuecat: subscriber({ expires_date: PAST }) });
  await call(late);
  assert.deepEqual(applied(late), [
    { plan: "pro", ends_at: iso(PAST), renews: true },
  ]);
  for (
    const key of [
      "unsubscribe_detected_at",
      "billing_issues_detected_at",
      "refunded_at",
      "auto_resume_date",
    ]
  ) {
    const state = fake({
      revenuecat: subscriber({ expires_date: PAST }, { [key]: PAST }),
      apply: "ended",
    });
    await call(state);
    assert.deepEqual(applied(state), [
      { plan: "pro", ends_at: iso(PAST), renews: false },
    ], key);
  }
});

/** What is applied for the entitlement of [product], given the subscriber's [subscriptions]. */
async function renewsWith(
  product: string,
  subscriptions: Record<string, unknown>,
): Promise<unknown> {
  const state = fake({
    revenuecat: {
      subscriber: {
        entitlements: {
          plus: { product_identifier: product, expires_date: FUTURE },
        },
        subscriptions,
      },
    },
  });
  await call(state);
  const [{ plan, ends_at, renews }] = applied(state);
  assert.deepEqual({ plan, ends_at }, { plan: "pro", ends_at: iso(FUTURE) });
  return renews;
}

Deno.test("an entitlement whose subscription is not answered, is granted by RevenueCat or is prepaid does not renew", async () => {
  const bought = { store: "play_store", period_type: "normal" };
  assert.equal(await renewsWith("plus", { plus: bought }), true, "control");
  assert.equal(await renewsWith("plus", {}), false, "none");
  assert.equal(await renewsWith("plus", { other: bought }), false, "another");
  assert.equal(
    await renewsWith("rc_promo_plus_monthly", {
      rc_promo_plus_monthly: { ...bought, store: "promotional" },
      plus: bought,
    }),
    false,
    "granted",
  );
  for (const period_type of ["prepaid", "PREPAID"]) {
    assert.equal(
      await renewsWith("plus", { plus: { ...bought, period_type } }),
      false,
      period_type,
    );
  }
});

Deno.test("a Google Play subscription is found by its id, whether the entitlement names its base plan or not", async () => {
  for (const product of ["plus", "plus:monthly"]) {
    const plus = { store: "play_store", product_plan_identifier: "monthly" };
    assert.equal(await renewsWith(product, { plus }), true, product);
    assert.equal(
      await renewsWith(product, { plus: { ...plus, refunded_at: PAST } }),
      false,
      `${product}, refunded`,
    );
  }
});

Deno.test("an App Store subscription is found by its product id, a month's and a year's", async () => {
  for (const product of ["app.knowno.plus.monthly", "app.knowno.plus.yearly"]) {
    const bought = { store: "app_store", period_type: "normal" };
    assert.equal(
      await renewsWith(product, { [product]: bought }),
      true,
      product,
    );
    assert.equal(
      await renewsWith(product, {
        [product]: { ...bought, unsubscribe_detected_at: PAST },
      }),
      false,
      `${product}, cancelled`,
    );
  }
});

Deno.test("a grace period moves the end to its own, not renewing there", async () => {
  for (const grace of [FUTURE, "2026-11-08T12:00:00Z"]) {
    const state = fake({
      revenuecat: subscriber({
        expires_date: PAST,
        grace_period_expires_date: grace,
      }),
    });
    await call(state);
    assert.deepEqual(applied(state), [
      { plan: "pro", ends_at: iso(grace), renews: false },
    ]);
  }
  const over = fake({
    revenuecat: subscriber({
      expires_date: FUTURE,
      grace_period_expires_date: PAST,
    }),
  });
  await call(over);
  assert.deepEqual(applied(over), [
    { plan: "pro", ends_at: iso(FUTURE), renews: true },
  ], "control: one from before the renewal changes nothing");
});

Deno.test("an entitlement with no end is Pro with no end and no renewal; an unsubscribe stops the renewal", async () => {
  const forever = fake({ revenuecat: subscriber({ expires_date: null }) });
  await call(forever);
  assert.deepEqual(applies(forever)[0]?.body, {
    user_id: USER,
    plan: "pro",
    ends_at: null,
    renews: false,
  });
  const unsubscribed = fake({
    revenuecat: subscriber({ expires_date: FUTURE }, {
      expires_date: FUTURE,
      unsubscribe_detected_at: PAST,
    }),
  });
  await call(unsubscribed);
  assert.equal(
    (applies(unsubscribed)[0]?.body as { renews: boolean }).renews,
    false,
  );
});

Deno.test("a sandbox event grants like any other", async () => {
  const state = fake();
  const { response } = await call(state, event({ environment: "SANDBOX" }));
  assert.deepEqual(await response.json(), {
    outcome: "applied",
    result: "granted",
  });
  assert.equal(applies(state).length, 1);
});

Deno.test("a call whose Authorization differs from the Vault value is refused, and nothing is read or set", async () => {
  for (
    const authorization of [
      "bearer webhook-value-from-vault",
      "Bearer other",
      "",
      null,
    ]
  ) {
    const state = fake();
    const { response, logs } = await call(state, event(), { authorization });
    assert.equal(response.status, 401, String(authorization));
    assert.deepEqual(await response.json(), { outcome: "unauthorized" });
    assert.deepEqual(logs, [{ outcome: "unauthorized" }]);
    assert.equal(reads(state).length, 0);
    assert.equal(applies(state).length, 0);
  }
  const control = fake();
  const { response } = await call(control);
  assert.equal(response.status, 200, "control: the Vault value is accepted");
  assert.equal(applies(control).length, 1);
});

Deno.test("an unset Authorization value refuses every call, an empty header included", async () => {
  for (const authorization of ["", AUTHORIZATION, null]) {
    const state = fake({
      secrets: { webhook_authorization: null, api_key: API_KEY },
    });
    const { response } = await call(state, event(), { authorization });
    assert.equal(response.status, 401);
    assert.equal(reads(state).length, 0);
  }
});

Deno.test("an unknown user is answered 200", async () => {
  const state = fake({ apply: "no_user" });
  const { response } = await call(state);
  assert.equal(response.status, 200);
  assert.deepEqual(await response.json(), { outcome: "no_user" });
});

Deno.test("an event to ignore is answered 200 and read nowhere", async () => {
  const bodies: unknown[] = [
    event({ type: "TEST" }),
    event({ app_user_id: "$RCAnonymousID:abc" }),
    event({ app_user_id: undefined }),
    event({ app_user_id: 7 }),
    { api_version: "1.0" },
    { event: "no" },
    [],
    "not json",
    "null",
  ];
  for (const body of bodies) {
    const state = fake();
    const { response, logs } = await call(state, body);
    assert.equal(response.status, 200, JSON.stringify(body));
    assert.deepEqual(await response.json(), { outcome: "ignored" });
    assert.deepEqual(logs, [{ outcome: "ignored" }]);
    assert.equal(reads(state).length, 0);
    assert.equal(applies(state).length, 0);
  }
});

Deno.test("a RevenueCat failure answers non-200, so RevenueCat retries, and sets nothing", async () => {
  const failures: unknown[] = [
    500,
    429,
    401,
    404,
    "offline",
    { subscriber: {} },
    { subscriber: { entitlements: { plus: "x" } } },
    { subscriber: { entitlements: { plus: { expires_date: "soon" } } } },
    "text",
  ];
  for (const revenuecat of failures) {
    const state = fake({ revenuecat });
    const { response, logs, text } = await call(state);
    assert.equal(response.status, 502, JSON.stringify(revenuecat));
    assert.deepEqual(logs, [{ outcome: "unavailable" }]);
    assert.equal(applies(state).length, 0);
    assert.equal(text.includes(API_KEY), false, "no secret in the answer");
  }
});

Deno.test("a database failure answers non-200, and so does an outcome the function does not know", async () => {
  for (const apply of [500, "offline", "bad_plan"]) {
    const { response } = await call(fake({ apply }));
    assert.equal(response.status, 502, String(apply));
  }
  for (const secrets of [500, "offline"] as const) {
    const state = fake({ secrets });
    const { response } = await call(state);
    assert.equal(response.status, 502);
    assert.equal(reads(state).length, 0);
  }
});

Deno.test("an unset API key answers 503 after the header is checked, so RevenueCat retries", async () => {
  const state = fake({
    secrets: { webhook_authorization: AUTHORIZATION, api_key: null },
  });
  const { response } = await call(state);
  assert.equal(response.status, 503);
  assert.deepEqual(await response.json(), { outcome: "not_configured" });
  assert.equal(reads(state).length, 0);
  const refused = await call(state, event(), { authorization: "Bearer other" });
  assert.equal(refused.response.status, 401, "a bad header is still refused");
});

Deno.test("a missing environment answers 503 and anything but POST 405, reading nothing", async () => {
  const state = fake();
  const missing = await call(state, event(), { env: {} });
  assert.equal(missing.response.status, 503);
  const get = await call(state, null, { method: "GET" });
  assert.equal(get.response.status, 405);
  assert.equal(state.calls.length, 0);
});

Deno.test("the log and the answers carry no secret and no user id", async () => {
  const state = fake();
  const { text, logs } = await call(state);
  const everything = text + JSON.stringify(logs);
  for (const secret of [AUTHORIZATION, API_KEY, SERVICE_ROLE_KEY, USER]) {
    assert.equal(everything.includes(secret), false, secret);
  }
});

const transfer = (from: unknown, to: unknown) => ({
  api_version: "1.0",
  event: { type: "TRANSFER", transferred_from: from, transferred_to: to },
});

Deno.test("a transfer reads and applies every id it names: the loser ends and the gainer is granted", async () => {
  const state = fake({
    revenuecat: subscriber(null),
    others: { [OTHER]: subscriber({ expires_date: FUTURE }) },
    apply: "ended",
  });
  const { response, logs } = await call(state, transfer([USER], [OTHER]));
  assert.equal(response.status, 200);
  assert.deepEqual(
    reads(state).map((c) => c.url.split("/").pop()),
    [USER, OTHER, USER, OTHER],
  );
  const bodies = applies(state).map((c) => c.body as Record<string, unknown>);
  assert.equal(bodies.length, 2);
  assert.equal(bodies[0].user_id, USER);
  assert.equal(bodies[0].plan, null);
  assert.equal(bodies[1].user_id, OTHER);
  assert.equal(bodies[1].plan, "pro");
  assert.deepEqual(logs, [{ outcome: "applied", result: "ended,ended" }]);
});

Deno.test("a transfer ignores an id that is not a user id and reads nothing for it, and one with none is ignored", async () => {
  const state = fake({ revenuecat: subscriber(null), apply: "ended" });
  const { response } = await call(
    state,
    transfer(["$RCAnonymousID:abc", USER, USER.toUpperCase()], [7, null]),
  );
  assert.equal(response.status, 200);
  assert.deepEqual(readIds(state), [USER]);
  assert.equal(applies(state).length, 1);
  for (const body of [transfer(["$RCAnonymousID:abc"], []), transfer(1, "x")]) {
    const none = fake();
    const { response: r } = await call(none, body);
    assert.deepEqual(await r.json(), { outcome: "ignored" });
    assert.equal(reads(none).length, 0);
  }
});

Deno.test("a transfer whose read fails for one id answers non-200 and changes no grant", async () => {
  const state = fake({ revenuecat: subscriber(null) });
  const failing = fakeFetch(state);
  const handler = createHandler({
    config: readConfig((name) => ENV[name]),
    fetch: (input, init) =>
      String(input).endsWith(OTHER)
        ? Promise.resolve(Response.json({}, { status: 500 }))
        : failing(input, init),
    log: () => {},
  });
  const response = await handler(
    new Request(`${SUPABASE_URL}/functions/v1/store-webhook`, {
      method: "POST",
      headers: { Authorization: AUTHORIZATION },
      body: JSON.stringify(transfer([USER], [OTHER])),
    }),
  );
  assert.equal(response.status, 502);
  assert.equal(applies(state).length, 0);
});

Deno.test("a transfer whose loser cannot be read again still grants the gainer, and answers non-200", async () => {
  const state = fake({
    revenuecat: subscriber(null),
    later: [{}],
    others: { [OTHER]: subscriber({ expires_date: FUTURE }) },
  });
  const { response } = await call(state, transfer([USER], [OTHER]));
  assert.equal(response.status, 502);
  assert.deepEqual(applied(state).map((a) => a.plan), [null, "pro"]);
});

Deno.test("a transfer applies again only the user whose read changed", async () => {
  const state = fake({
    revenuecat: subscriber({ expires_date: FUTURE }),
    later: [subscriber(null)],
    others: { [OTHER]: subscriber({ expires_date: FUTURE }) },
  });
  const { response } = await call(state, transfer([USER], [OTHER]));
  assert.equal(response.status, 200);
  assert.deepEqual(
    applies(state).map((c) => (c.body as Record<string, unknown>).user_id),
    [USER, OTHER, USER],
  );
});

Deno.test("a purchase made under an anonymous id moves to the user it is transferred to", async () => {
  const state = fake();
  const { response } = await call(
    state,
    transfer(["$RCAnonymousID:abc"], [USER]),
  );
  assert.deepEqual(await response.json(), {
    outcome: "applied",
    result: "granted",
  });
  assert.deepEqual(readIds(state), [USER]);
  assert.deepEqual(applied(state), [
    { plan: "pro", ends_at: iso(FUTURE), renews: true },
  ]);
});

Deno.test("an event of an anonymous id is applied to the user among its aliases", async () => {
  const anonymous = "$RCAnonymousID:abc";
  const state = fake();
  await call(
    state,
    event({ app_user_id: anonymous, aliases: [anonymous, USER, 7] }),
  );
  assert.deepEqual(readIds(state), [USER]);
  assert.equal(applies(state).length, 1);
  const original = fake();
  await call(
    original,
    event({ app_user_id: anonymous, original_app_user_id: USER }),
  );
  assert.deepEqual(readIds(original), [USER], "or its original id");
  const none = fake();
  const { response } = await call(
    none,
    event({ app_user_id: anonymous, aliases: [anonymous] }),
  );
  assert.deepEqual(await response.json(), { outcome: "ignored" });
  assert.equal(reads(none).length, 0);
});

Deno.test("two events at once leave what RevenueCat says last: the one that applied an older read reads again", async () => {
  const state = fake({ later: [subscriber(null)] });
  const { response } = await call(state);
  assert.equal(response.status, 200);
  assert.deepEqual(applied(state), [
    { plan: "pro", ends_at: iso(FUTURE), renews: true },
    { plan: null, ends_at: null, renews: false },
  ]);
  assert.equal(reads(state).length, 3);
  const settled = fake();
  await call(settled);
  assert.equal(applies(settled).length, 1, "control: a read that agrees ends");
  assert.equal(reads(settled).length, 2);
});

Deno.test("an answer that keeps changing, or fails after the first apply, answers non-200, so RevenueCat retries", async () => {
  const changing = fake({
    later: [
      subscriber(null),
      subscriber({ expires_date: FUTURE }),
      subscriber(null),
    ],
  });
  assert.equal((await call(changing)).response.status, 502);
  assert.equal(applies(changing).length, 3);
  const failing = fake({ later: [{}] });
  assert.equal((await call(failing)).response.status, 502);
});

const sync = (
  state: Fake,
  authorization: string | null = "Bearer session-token",
  body: unknown = {},
) => call(state, body, { path: "/sync", authorization });

Deno.test("the sync route reads and applies the caller's own entitlements, as a webhook for them would", async () => {
  const state = fake({ session: { id: USER }, apply: "granted" });
  const { response, logs } = await sync(state);
  assert.equal(response.status, 200);
  assert.deepEqual(await response.json(), {
    outcome: "applied",
    result: "granted",
  });
  assert.deepEqual(logs, [{ outcome: "applied", result: "granted" }]);
  assert.deepEqual(readIds(state), [USER]);
  const body = applies(state)[0].body as Record<string, unknown>;
  assert.equal(body.user_id, USER);
  assert.equal(body.plan, "pro");
  assert.equal(body.renews, true);
});

Deno.test("the sync route acts on the caller alone: an id or event in the body changes nothing", async () => {
  const state = fake({
    session: { id: USER },
    others: { [OTHER]: subscriber({ expires_date: FUTURE }) },
  });
  const { response } = await sync(state, "Bearer session-token", {
    app_user_id: OTHER,
    user_id: OTHER,
    event: { type: "TRANSFER", transferred_to: [OTHER], app_user_id: OTHER },
  });
  assert.equal(response.status, 200);
  assert.deepEqual(readIds(state), [USER]);
  assert.deepEqual(
    applies(state).map((c) => (c.body as Record<string, unknown>).user_id),
    [USER],
  );
});

Deno.test("the sync route refuses a call with no valid session, and reads and sets nothing", async () => {
  const sessions: (string | null)[] = [
    null,
    "",
    "session-token",
    "Bearer wrong-token",
    AUTHORIZATION,
  ];
  for (const authorization of sessions) {
    const state = fake({ session: { id: USER } });
    const { response, logs } = await sync(state, authorization);
    assert.equal(response.status, 401, String(authorization));
    assert.deepEqual(logs, [{ outcome: "unauthorized" }]);
    assert.equal(reads(state).length, 0);
    assert.equal(applies(state).length, 0);
  }
  const anonymous = fake({ session: { id: USER, is_anonymous: true } });
  assert.equal((await sync(anonymous)).response.status, 401);
  assert.equal(applies(anonymous).length, 0);
});

Deno.test("the sync route is limited per user, answering 429 with Retry-After before any read", async () => {
  const state = fake({ session: { id: USER }, allowed: false });
  const { response, logs } = await sync(state);
  assert.equal(response.status, 429);
  assert.equal(response.headers.get("Retry-After"), "600");
  assert.deepEqual(logs, [{ outcome: "rate_limited" }]);
  assert.equal(reads(state).length, 0);
  assert.equal(applies(state).length, 0);
  const begun = state.calls.find((c) => c.url.endsWith("/store_sync_begin"));
  assert.deepEqual(begun?.body, { user_id: USER });
});

Deno.test("the sync route answers 502 on a RevenueCat failure and 503 while the API key is unset", async () => {
  const down = fake({ session: { id: USER }, revenuecat: 500 });
  assert.equal((await sync(down)).response.status, 502);
  assert.equal(applies(down).length, 0);
  const unset = fake({
    session: { id: USER },
    secrets: { webhook_authorization: null, api_key: null },
  });
  assert.equal((await sync(unset)).response.status, 503);
  assert.equal(applies(unset).length, 0);
});

Deno.test("control: the webhook route is unchanged, taking the Vault value and no session", async () => {
  const state = fake({ session: { id: OTHER } });
  const { response } = await call(state);
  assert.equal(response.status, 200);
  assert.equal(
    state.calls.some((c) => c.url.endsWith("/auth/v1/user")),
    false,
  );
  assert.equal(
    state.calls.some((c) => c.url.endsWith("/store_sync_begin")),
    false,
  );
  assert.deepEqual(readIds(state), [USER]);
  const refused = await call(fake({ session: { id: USER } }), event(), {
    authorization: "Bearer session-token",
  });
  assert.equal(refused.response.status, 401, "a session is no webhook value");
});

const BOUGHT = "2026-11-10T12:00:00Z";

/** A subscriber whose App Store subscription was paid for, with what [overrides] says of it. */
const bought = (overrides: Record<string, unknown> = {}) =>
  subscriber({ expires_date: FUTURE }, {
    expires_date: FUTURE,
    purchase_date: BOUGHT,
    store: "app_store",
    store_transaction_id: "1001",
    is_sandbox: false,
    ...overrides,
  });

const records = (state: Fake) =>
  state.calls.filter((c) => c.url.endsWith("/record_store_payments"));

const payment = {
  order_number: "1001",
  store: "app_store",
  product: "plus_monthly",
  plan: "pro",
  paid_at: iso(BOUGHT),
  expires_at: iso(FUTURE),
  sandbox: false,
};

Deno.test("a payment the read tells of is recorded after the plan is applied, with no amount", async () => {
  const state = fake({ revenuecat: bought() });
  const { response, logs } = await call(state);
  assert.equal(response.status, 200);
  assert.deepEqual(logs, [{
    outcome: "applied",
    result: "granted",
    record: "saved",
  }]);
  // One read and the read after the apply: the database makes the two one row.
  assert.deepEqual(records(state).map((c) => c.body), [{
    user_id: USER,
    payments: [payment, payment],
  }]);
  assert.ok(
    state.calls.indexOf(records(state)[0]!) >
      state.calls.indexOf(applies(state)[0]!),
  );
});

Deno.test("an event's amount, and a refund's, are recorded beside the read and never set the plan", async () => {
  const taken = {
    type: "RENEWAL",
    transaction_id: "1001",
    store: "APP_STORE",
    product_id: "plus_monthly",
    purchased_at_ms: Date.parse(BOUGHT),
    expiration_at_ms: Date.parse(FUTURE),
    price_in_purchased_currency: 4900,
    currency: "KRW",
  };
  const paidState = fake({ revenuecat: bought() });
  await call(paidState, event(taken));
  const sent = (state: Fake) =>
    (records(state)[0]!.body as { payments: unknown[] }).payments.at(-1);
  assert.deepEqual(sent(paidState), {
    ...payment,
    amount: 4900,
    currency: "KRW",
  });

  const at = Date.parse("2026-11-12T12:00:00Z");
  const refundState = fake({
    revenuecat: bought({ refunded_at: "2026-11-11T12:00:00Z" }),
  });
  await call(
    refundState,
    event({
      ...taken,
      type: "CANCELLATION",
      price_in_purchased_currency: -4900,
      event_timestamp_ms: at,
    }),
  );
  assert.deepEqual(sent(refundState), {
    ...payment,
    currency: "KRW",
    refund_seen_at: iso("2026-11-12T12:00:00Z"),
    refund_amount: 4900,
  });
  assert.equal(
    (records(refundState)[0]!.body as { payments: { refunded_at?: string }[] })
      .payments[0]!.refunded_at,
    iso("2026-11-11T12:00:00Z"),
  );
  assert.deepEqual(applies(paidState).map((c) => c.body), [{
    user_id: USER,
    plan: "pro",
    ends_at: iso(FUTURE),
    renews: true,
  }]);
});

Deno.test("a granted, a trial and a family's purchase are no payment; a test purchase says it is one", async () => {
  for (
    const none of [
      { store: "promotional" },
      { period_type: "trial" },
      { ownership_type: "FAMILY_SHARED" },
    ]
  ) {
    const state = fake({ revenuecat: bought(none) });
    await call(state);
    assert.equal(records(state).length, 0);
  }
  const state = fake({ revenuecat: bought({ is_sandbox: true }) });
  await call(state);
  const [first] = records(state);
  assert.equal(
    (first!.body as { payments: { sandbox: boolean }[] }).payments[0]!.sandbox,
    true,
  );
});

Deno.test("a record that fails leaves the plan on, and answers non-200 so the event is sent again", async () => {
  const state = fake({ revenuecat: bought(), record: 500 });
  const { response, logs } = await call(state);
  assert.equal(response.status, 502);
  assert.equal(applies(state).length, 1);
  assert.deepEqual(logs, [{
    outcome: "unavailable",
    result: "granted",
    record: "failed",
  }]);
});

Deno.test("the sync route answers the applied plan when the record fails, and writes it the next time", async () => {
  const session = { id: USER, aud: "authenticated", role: "authenticated" };
  const failing = fake({ revenuecat: bought(), record: 500, session });
  const options = { path: "/sync", authorization: "Bearer session-token" };
  const first = await call(failing, {}, options);
  assert.equal(first.response.status, 200);
  assert.deepEqual(first.logs, [{
    outcome: "applied",
    result: "granted",
    record: "failed",
  }]);
  const state = fake({ revenuecat: bought(), session, apply: "unchanged" });
  const next = await call(state, {}, options);
  assert.equal(next.logs[0]!.record, "saved");
});

Deno.test("a purchase with no date of payment is passed over and said so, and the plan is applied", async () => {
  const state = fake({ revenuecat: bought({ purchase_date: null }) });
  const { response, logs } = await call(state);
  assert.equal(response.status, 200);
  assert.equal(records(state).length, 0);
  assert.equal(logs[0]!.record, "unreadable");
});

Deno.test("an event of a family's, a granted or a trial purchase records no payment", async () => {
  for (
    const none of [
      { is_family_share: true },
      { store: "PROMOTIONAL" },
      { period_type: "PROMOTIONAL" },
      { period_type: "TRIAL" },
    ]
  ) {
    const state = fake();
    await call(
      state,
      event({
        type: "NON_RENEWING_PURCHASE",
        transaction_id: "1001",
        purchased_at_ms: Date.parse(BOUGHT),
        price_in_purchased_currency: 0,
        ...none,
      }),
    );
    assert.equal(records(state).length, 0, JSON.stringify(none));
  }
});
