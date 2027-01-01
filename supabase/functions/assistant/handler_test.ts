// The assistant end to end, with Supabase Auth, PostgREST, its functions, Storage, Vault and the
// providers replaced by an in-memory fake that applies row-level security's owner rule. No network.
import assert from "node:assert/strict";
import { cardFormSkills, FORMS } from "../_shared/card_forms.ts";
import { SEED } from "../_shared/card_forms_seed.ts";
import { type LogEntry, MAX_BODY_BYTES } from "./answer.ts";
import {
  MAX_MODEL_CALLS,
  PARAGRAPH_BREAK,
  REPLY_RULES,
  TURN_LIMIT_MS,
} from "./converse.ts";
import { createHandler } from "./handler.ts";
import { MAX_DESCRIBED, MAX_TURN_TEXT, MAX_TURNS } from "./history.ts";
import { MAX_REPLY_TEXT, MAX_REQUEST_BYTES } from "./message.ts";
import { STALE_MS } from "./poll.ts";
import { LATER_PAGE, READ_PAGE } from "./photo_tools.ts";
import {
  ASSISTANT_PHOTO_ESTIMATE_TOKENS,
  MIN_READ_MS,
  READING_PROMPT,
  retryAfterSeconds,
  STEP_LIMIT_MS,
  WORK_LIMIT_MS,
} from "./worker.ts";
import { LYING_RULE, turned } from "./upright.ts";
import { pixelsOnly } from "../_shared/pixels.ts";
import { type Config, readConfig } from "./config.ts";
import {
  ADAPTERS,
  ANTHROPIC_URL,
  BYTES_PER_TOKEN,
  MAX_OUTPUT_TOKENS,
  OPENROUTER_URL,
} from "./providers.ts";
import type { Proposal } from "./tools.ts";

const SUPABASE_URL = "http://kong:8000";
const ADA = "00000000-0000-4000-8000-00000000000a";
const GRACE = "00000000-0000-4000-8000-00000000000b";
const ADA_DECK = "00000000-0000-7000-8000-0000000000d1";
const GRACE_DECK = "00000000-0000-7000-8000-0000000000e1";
const TOKENS: Record<string, string> = {
  "ada-token": ADA,
  "grace-token": GRACE,
};

type Row = Record<string, unknown>;

type Fake = {
  decks: Row[];
  cards: Row[];
  /** How many reads of a note by its id still answer that it is not there (a note gone meanwhile). */
  unreadDecks: number;
  suspended: Set<string>;
  /**
   * What `begin_assistant_message` answers beyond the configuration: the day's budget, the tokens
   * charged, whether a message is running, and the messages it recorded.
   */
  budget: number | null;
  charged: number;
  running: boolean;
  /** Whether the month's cost is spent. */
  monthSpent: boolean;
  begun: number;
  keyed: boolean;
  configuration: Row;
  finished: Row[];
  /** How long `finish_assistant_message` takes to answer, in milliseconds. */
  finishMs: number;
  /** The users `admin_ai_session` answers as admins, and the drafts saved. */
  admins: Set<string>;
  saved: Row[];
  /** The provider's replies in order, each given the request's body. */
  replies: ((body: Row, signal: AbortSignal) => Response)[];
  requests: Row[];
  writes: { method: string; table: string; body: unknown }[];
  /** What `card_form_skills` answers the caller: one served version of each form. */
  skills: Row[];
  /** Whether `card_form_skills` answers 500. */
  skillsDown: boolean;
  /** What `assistant_study_record` reads, each row a user's; the bodies it was called with. */
  studyDecks: Row[];
  studyMissed: Row[];
  studyCalls: Row[];
  /** The zones `assistant_study_record` refuses as Postgres does when its tz data lacks them. */
  unknownZones: Set<string>;
  /** The zones it answers a database error that is not that one, 400 as the same SQLSTATE would be. */
  brokenZones: Set<string>;
  /** The photo jobs, the photos uploaded as `{user}/{photo}`, the queue and the steps. */
  jobs: Map<string, FakeJob>;
  uploaded: Set<string>;
  /** The uploaded photos older than 24 hours. */
  aged: Set<string>;
  queue: { job: string; position: number; visible: boolean }[];
  steps: Row[];
  /** The uploads Storage deleted, and the times the worker was asked for. */
  deleted: string[];
  /** Storage refuses to delete photos, and the queue's function fails, while set. */
  storageDown: boolean;
  queueDown: boolean;
  /** Storage fails to sign a photo's address while set. */
  signDown: boolean;
  /** The bodies Storage was asked to sign addresses with, and the waits the worker asked for. */
  signed: Row[];
  /** The bytes of every uploaded photo, null for a Storage that does not give them. */
  photo: Uint8Array | null;
  /** Answers a call to Storage in place of it, or null to leave it to it. */
  storage: (
    method: string,
    path: string,
    signal: AbortSignal,
    body: Row,
  ) => Promise<Response> | null;
  /** The objects the function stored, by name, and how many it stored in all. */
  copies: Map<string, Uint8Array>;
  copied: number;
  /** Storage refuses to store one, or stores it and answers that it failed, while set. */
  copyDown: "refused" | "stored" | null;
  waited: number[];
  /** `begin_assistant_message` answers no row, as for a plan with no configuration, while set. */
  unconfigured: boolean;
  kicks: number;
  /** The background tasks the handler started. */
  tasks: Promise<void>[];
};

type FakeJob = {
  user: string;
  status: "running" | "done" | "cancelled";
  instructions: string;
  createdAt: string;
  lastStepAt: string | null;
  cleared: boolean;
  photos: {
    position: number;
    photo_id: string;
    status: string;
    attempts: number;
    cut: boolean | null;
    reading: string | null;
  }[];
};

/** The parts of a JPEG that holds pixels alone: a JFIF segment, a scan and the end marker. */
// deno-fmt-ignore
const JPEG = Uint8Array.of(
  0xff, 0xd8,
  0xff, 0xe0, 0, 16, 0x4a, 0x46, 0x49, 0x46, 0, 1, 1, 0, 0, 1, 0, 1, 0, 0,
  0xff, 0xda, 0, 2, 1, 2,
  0xff, 0xd9,
);

/**
 * What the app's `downscalePhoto` made of a 24 by 16 camera photo of orientation 6: 16 by 24, the
 * camera's Exif kept after the JFIF segment, less its orientation.
 */
const APP_JPEG = Uint8Array.from(
  atob(
    `/9j/4AAQSkZJRgABAQAAAQABAAD/4QBjRXhpZgAATU0AKgAAAAgAAwEPAAIAAAAHAAAAMgEQAAIAAAAET25lAIdpAAQA
AAABAAAAOQAAAABDYW1lcmEAAAGQAwACAAAAFAAAAEcyMDI2OjEyOjI3IDEwOjAwOjAwAP/bAIQABQMEBAQDBQQEBAUF
BQYHDAgHBwcHDwsLCQwRDxISEQ8RERMWHBcTFBoVEREYIRgaHR0fHx8TFyIkIh4kHB4fHgEFBQUHBgcOCAgOHhQRFB4e
Hh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4e/8AAEQgAGAAQAwERAAIRAQMRAf/E
AaIAAAEFAQEBAQEBAAAAAAAAAAABAgMEBQYHCAkKCxAAAgEDAwIEAwUFBAQAAAF9AQIDAAQRBRIhMUEGE1FhByJxFDKB
kaEII0KxwRVS0fAkM2JyggkKFhcYGRolJicoKSo0NTY3ODk6Q0RFRkdISUpTVFVWV1hZWmNkZWZnaGlqc3R1dnd4eXqD
hIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uHi4+Tl5ufo6erx8vP09fb3
+Pn6AQADAQEBAQEBAQEBAAAAAAAAAQIDBAUGBwgJCgsRAAIBAgQEAwQHBQQEAAECdwABAgMRBAUhMQYSQVEHYXETIjKB
CBRCkaGxwQkjM1LwFWJy0QoWJDThJfEXGBkaJicoKSo1Njc4OTpDREVGR0hJSlNUVVZXWFlaY2RlZmdoaWpzdHV2d3h5
eoKDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uLj5OXm5+jp6vLz9PX2
9/j5+v/aAAwDAQACEQMRAD8A9+rtOcKACgAoAKACgD//2Q==`,
  ),
  (char) => char.charCodeAt(0),
);

function seed(): Fake {
  return {
    decks: [
      {
        id: ADA_DECK,
        user_id: ADA,
        name: "영단어",
        deleted_at: null,
        created_at: "2026-10-01",
      },
      {
        id: GRACE_DECK,
        user_id: GRACE,
        name: "Grace's",
        deleted_at: null,
        created_at: "2026-10-01",
      },
    ],
    cards: [{
      id: "00000000-0000-7000-8000-000000000c01",
      deck_id: ADA_DECK,
      user_id: ADA,
      front: [{
        type: "text",
        v: 2,
        id: "00000000-0000-7000-8000-0000000000b1",
        payload: { front: "apple", back: "사과" },
      }],
      back: [],
      template: "free",
      template_version: 2,
      card_key: "apple",
      deleted_at: null,
      created_at: "2026-10-01",
    }],
    suspended: new Set(),
    budget: 200_000,
    charged: 0,
    running: false,
    begun: 0,
    keyed: true,
    configuration: {
      configuration_id: 7,
      provider: "openrouter",
      model: "anthropic/claude-haiku-5.5",
      prompt_version_id: 9,
      prompt: "You are 말랑이.",
      web_search: false,
      max_searches: 3,
      reasoning_effort: "none",
    },
    finished: [],
    finishMs: 0,
    admins: new Set([ADA]),
    saved: [],
    replies: [],
    requests: [],
    writes: [],
    skills: FORMS.map((form, index) => ({
      form,
      version_id: index + 1,
      summary: SEED[form].summary,
      text: SEED[form].text,
    })),
    skillsDown: false,
    unreadDecks: 0,
    studyDecks: [],
    studyMissed: [],
    studyCalls: [],
    unknownZones: new Set(),
    brokenZones: new Set(),
    jobs: new Map(),
    uploaded: new Set(),
    aged: new Set(),
    queue: [],
    steps: [],
    deleted: [],
    storageDown: false,
    queueDown: false,
    signDown: false,
    signed: [],
    photo: JPEG,
    storage: () => null,
    copies: new Map(),
    copied: 0,
    copyDown: null,
    waited: [],
    unconfigured: false,
    monthSpent: false,
    kicks: 0,
    tasks: [],
  };
}

/** Ends [job] as done once none of its photos is queued, as the database does. */
function endIfRead(job: FakeJob) {
  if (
    job.status === "running" &&
    job.photos.every((photo) => photo.status !== "queued")
  ) job.status = "done";
}

/** The photo-job functions, as the database answers them for the worker and the tools. */
function jobRpc(fake: Fake, rpc: string, body: Row): Response | null {
  switch (rpc) {
    case "start_assistant_job": {
      const user = String(body.user_id);
      const photos = body.photo_ids as string[];
      const outcome = !fake.keyed
        ? "unavailable"
        : fake.budget !== null && fake.charged >= fake.budget
        ? "rate_limited"
        : [...fake.jobs.values()].some((job) =>
            job.user === user && job.status === "running"
          )
        ? "busy"
        : photos.some((photo) => !fake.uploaded.has(`${user}/${photo}`))
        ? "missing_photos"
        : "started";
      if (outcome === "started") {
        const id = String(body.job_id);
        fake.jobs.set(id, {
          user,
          status: "running",
          instructions: String(body.instructions),
          createdAt: new Date(clock).toISOString(),
          lastStepAt: null,
          cleared: false,
          photos: photos.map((photo_id, index) => ({
            position: index + 1,
            photo_id,
            status: "queued",
            attempts: 0,
            cut: null,
            reading: null,
          })),
        });
        fake.queue.push(
          ...photos.map((_, index) => ({
            job: id,
            position: index + 1,
            visible: true,
          })),
        );
      }
      return Response.json([{
        outcome,
        plan: "free",
        token_budget: fake.budget,
        tokens_used: fake.charged,
      }]);
    }
    case "next_assistant_job_step": {
      if (fake.queueDown) return Response.json({}, { status: 500 });
      const message = fake.queue.find((one) => one.visible);
      if (message === undefined) {
        return Response.json([{
          outcome: "empty",
          pending: fake.queue.length,
        }]);
      }
      message.visible = false;
      const job = fake.jobs.get(message.job)!;
      const photo = job.photos[message.position - 1]!;
      photo.attempts++;
      job.lastStepAt = new Date(clock).toISOString();
      fake.steps.push({
        id: fake.steps.length + 1,
        job_id: message.job,
        position: message.position,
        outcome: null,
      });
      return Response.json([{
        outcome: "step",
        pending: null,
        step_id: fake.steps.length,
        job_id: message.job,
        user_id: job.user,
        photo_id: photo.photo_id,
        photo_position: photo.position,
        attempt: photo.attempts,
        plan: "free",
        ...fake.configuration,
        instructions: job.instructions,
      }]);
    }
    case "finish_assistant_job_step": {
      const step = fake.steps[Number(body.step_id) - 1]!;
      Object.assign(step, body);
      fake.charged += Number(body.input_tokens) + Number(body.output_tokens);
      const job = fake.jobs.get(String(step.job_id))!;
      const photo = job.photos[Number(step.position) - 1]!;
      const at = fake.queue.findIndex((one) =>
        one.job === step.job_id && one.position === step.position
      );
      if (photo.status === "queued") {
        if (body.outcome === "ok" || body.outcome === "cut") {
          photo.status = "read";
          photo.reading = String(body.reading);
          photo.cut = body.outcome === "cut";
          fake.queue.splice(at, 1);
        } else if (body.outcome === "not_sent") {
          // Given back, and hidden for its delay, which this fake does not run out.
          photo.attempts--;
        } else if (body.outcome === "unreadable" || photo.attempts >= 3) {
          photo.status = "failed";
          fake.queue.splice(at, 1);
        } else fake.queue[at]!.visible = true;
        endIfRead(job);
      }
      return Response.json([{
        photo_status: photo.status,
        job_status: job.status,
      }]);
    }
    case "cancel_assistant_job": {
      const job = fake.jobs.get(String(body.job_id));
      if (job === undefined || job.user !== body.user_id) {
        return Response.json(null);
      }
      if (job.status !== "running") return Response.json(job.status);
      for (const photo of job.photos) {
        if (photo.status === "queued") photo.status = "cancelled";
      }
      fake.queue = fake.queue.filter((one) => one.job !== body.job_id);
      job.status = "cancelled";
      return Response.json("cancelled");
    }
    case "assistant_jobs_to_clear":
      return Response.json(
        [...fake.jobs.entries()].filter(([, job]) =>
          job.status !== "running" && !job.cleared
        ).map(([job_id, job]) => ({ user_id: job.user, job_id })),
      );
    case "assistant_unread_photos": {
      const named = new Set(
        [...fake.jobs.values()].flatMap((job) =>
          job.photos.map((photo) => `${job.user}/${photo.photo_id}`)
        ),
      );
      return Response.json(
        [...fake.uploaded].filter((name) =>
          fake.aged.has(name) && !named.has(name)
        ).slice(0, 100).map((name) => ({ name })),
      );
    }
    case "mark_assistant_job_cleared": {
      const job = fake.jobs.get(String(body.job_id));
      if (job !== undefined && job.status !== "running") job.cleared = true;
      return new Response(null, { status: 204 });
    }
    case "assistant_job": {
      const job = fake.jobs.get(String(body.job_id));
      if (job === undefined || job.user !== body.user_id) {
        return Response.json([]);
      }
      return Response.json([{
        status: job.status,
        created_at: job.createdAt,
        finished_at: job.status === "running" ? null : job.createdAt,
        last_step_at: job.lastStepAt,
        photos: job.photos,
      }]);
    }
  }
  return null;
}

/** Storage's keeping, signing and deleting of the chat's photos, and the function's worker route. */
function photoStorage(
  fake: Fake,
  url: URL,
  method: string,
  body: Row,
  bytes: Uint8Array | null,
) {
  const stored = url.pathname.match(
    /^\/storage\/v1\/object\/assistant-photos\/(.+)$/,
  )?.[1];
  if (stored !== undefined && method === "POST") {
    assert.ok(!fake.uploaded.has(stored), "an upload is never written over");
    if (fake.copyDown !== "refused") {
      fake.copies.set(stored, bytes!.slice());
      fake.copied++;
    }
    return Response.json({}, { status: fake.copyDown === null ? 200 : 500 });
  }
  const signed = url.pathname.match(
    /^\/storage\/v1\/object\/sign\/assistant-photos\/(.+)$/,
  )?.[1];
  if (signed !== undefined && method === "POST") {
    if (fake.signDown) return Response.json({}, { status: 500 });
    fake.signed.push(body);
    return fake.uploaded.has(signed) || fake.copies.has(signed)
      ? Response.json({
        signedURL: `/object/sign/assistant-photos/${signed}?token=t`,
      })
      : Response.json({ error: "not_found" }, { status: 400 });
  }
  if (signed !== undefined) {
    const photo = fake.copies.get(signed) ?? fake.photo;
    return photo === null
      ? Response.json({}, { status: 500 })
      : new Response(photo.slice());
  }
  if (
    url.pathname === "/storage/v1/object/assistant-photos" &&
    method === "DELETE"
  ) {
    if (fake.storageDown) return Response.json({}, { status: 500 });
    for (const name of body.prefixes as string[]) {
      if (fake.uploaded.delete(name)) fake.deleted.push(name);
      fake.copies.delete(name);
    }
    return Response.json([]);
  }
  if (url.pathname === "/functions/v1/assistant/jobs/work") {
    fake.kicks++;
    return Response.json({ working: true }, { status: 202 });
  }
  return null;
}

function matches(row: Row, params: URLSearchParams): boolean {
  for (const [key, value] of params) {
    if (
      ["select", "order", "limit", "offset"].includes(key) || key.includes(".")
    ) continue;
    if (value === "is.null" && row[key] !== null) return false;
    if (value.startsWith("eq.") && String(row[key]) !== value.slice(3)) {
      return false;
    }
    if (
      value.startsWith("in.(") &&
      !value.slice(4, -1).split(",").includes(String(row[key]))
    ) {
      return false;
    }
  }
  return true;
}

function rest(
  fake: Fake,
  url: URL,
  method: string,
  user: string | null,
  body: unknown,
) {
  if (user === null) {
    return Response.json({ code: "PGRST301" }, { status: 401 });
  }
  const table = url.pathname.split("/").at(-1)!;
  const rows = table === "decks"
    ? fake.decks
    : table === "cards"
    ? fake.cards
    : null;
  if (rows === null) return Response.json({}, { status: 404 });
  if (method === "POST") {
    for (const row of body as Row[]) {
      if (row.user_id !== user) {
        return Response.json({ code: "42501" }, { status: 403 });
      }
    }
    fake.writes.push({ method, table, body });
    rows.push(...(body as Row[]).map((row) => ({ deleted_at: null, ...row })));
    return new Response(null, { status: 201 });
  }
  if (method === "PATCH") {
    const hit: Row[] = [];
    fake.writes.push({ method, table, body });
    for (const row of rows) {
      if (row.user_id === user && matches(row, url.searchParams)) {
        Object.assign(row, body);
        hit.push({ id: row.id });
      }
    }
    return Response.json(hit);
  }
  if (method !== "GET") {
    fake.writes.push({ method, table, body });
    return Response.json([]);
  }
  if (
    table === "decks" && fake.unreadDecks > 0 && url.searchParams.has("id")
  ) {
    fake.unreadDecks--;
    return Response.json([]);
  }
  const select = url.searchParams.get("select") ?? "";
  const found = rows.filter((row) =>
    row.user_id === user && matches(row, url.searchParams)
  );
  return Response.json(found.map((row) => {
    const out: Row = {};
    for (const column of select.split(",")) {
      if (column === "cards(count)") {
        out.cards = [{
          count: fake.cards.filter((c) =>
            c.deck_id === row.id && c.deleted_at === null
          ).length,
        }];
      } else out[column] = row[column];
    }
    return out;
  }));
}

function fakeFetch(fake: Fake): typeof fetch {
  return async (input, init) => {
    const url = new URL(String(input));
    const method = init?.method ?? "GET";
    const headers = new Headers(init?.headers);
    const body = typeof init?.body === "string"
      ? JSON.parse(init.body)
      : undefined;
    const bearer = headers.get("Authorization")?.slice(7) ?? "";
    if (url.href === OPENROUTER_URL || url.href === ANTHROPIC_URL) {
      fake.requests.push(body);
      const reply = fake.replies.shift();
      if (reply === undefined) {
        throw new Error("the provider was called once too often");
      }
      return reply(body, init?.signal ?? new AbortController().signal);
    }
    if (url.href === `${SUPABASE_URL}/auth/v1/user`) {
      const user = TOKENS[bearer];
      return user === undefined
        ? Response.json({ error_code: "bad_jwt" }, { status: 403 })
        : Response.json({ id: user });
    }
    const bytes = init?.body instanceof Uint8Array ? init.body : null;
    const instead = fake.storage(
      method,
      url.pathname,
      init?.signal ?? new AbortController().signal,
      body,
    );
    if (instead !== null) return await instead;
    const stored = photoStorage(fake, url, method, body, bytes);
    if (stored !== null) {
      // A signed address holds its own right to the photo.
      if (method !== "GET") assert.equal(bearer, "service-role-key");
      return stored;
    }
    const rpc = url.pathname.match(/^\/rest\/v1\/rpc\/(.+)$/)?.[1];
    if (rpc === "admin_ai_session") {
      // Called as the user, refused to one who is not an admin.
      const user = TOKENS[bearer];
      return user !== undefined && fake.admins.has(user)
        ? Response.json(true)
        : Response.json({ code: "42501" }, { status: 403 });
    }
    if (rpc === "card_form_skills") {
      // Called as the user, as the tools read.
      assert.equal(headers.get("apikey"), "anon-key");
      if (TOKENS[bearer] === undefined) {
        return Response.json({ code: "PGRST301" }, { status: 401 });
      }
      return fake.skillsDown
        ? Response.json({ code: "XX000" }, { status: 500 })
        : Response.json(fake.skills);
    }
    if (rpc === "assistant_study_record") {
      // Called as the user: the rows of that user alone, as row-level security leaves them.
      assert.equal(headers.get("apikey"), "anon-key");
      const user = TOKENS[bearer];
      if (user === undefined) {
        return Response.json({ code: "PGRST301" }, { status: 401 });
      }
      fake.studyCalls.push(body);
      if (fake.brokenZones.has(body.time_zone)) {
        return Response.json({
          code: "22023",
          message: "period_days must not be negative",
        }, { status: 400 });
      }
      if (fake.unknownZones.has(body.time_zone)) {
        return Response.json({
          code: "22023",
          message: `time zone "${body.time_zone}" not recognized`,
        }, { status: 400 });
      }
      const mine = (rows: Row[]) =>
        rows.filter((row) =>
          row.user_id === user &&
          (body.deck_id === null || row.deck_id === body.deck_id)
        ).map(({ user_id: _owner, ...row }) => row);
      return Response.json({
        decks: mine(fake.studyDecks).map(({ deck_id: _deck, ...row }) => row),
        missed: mine(fake.studyMissed),
      });
    }
    if (rpc !== undefined) {
      assert.equal(bearer, "service-role-key");
      const job = jobRpc(fake, rpc, body);
      if (job !== null) return job;
      switch (rpc) {
        case "save_assistant_configuration":
          fake.saved.push(body);
          return Response.json(99);
        case "assistant_effort_fits":
          // As the table has it for Claude Opus 5.5, whose thinking is always on.
          return Response.json(
            !(body.model === "claude-opus-5-5" && body.effort === "none"),
          );
        case "user_suspended":
          return Response.json(fake.suspended.has(body.user_id));
        case "provider_key":
          return Response.json(fake.keyed ? "sk-test" : null);
        case "begin_assistant_message": {
          if (fake.unconfigured) return Response.json([]);
          const busy = fake.running;
          const allowed = fake.keyed && !busy && !fake.monthSpent &&
            (fake.budget === null || fake.charged < fake.budget);
          if (allowed) {
            fake.running = true;
            fake.begun++;
          }
          return Response.json([{
            plan: "free",
            ...fake.configuration,
            available: fake.keyed,
            token_budget: fake.budget,
            tokens_used: fake.charged,
            busy,
            month_spent: fake.monthSpent,
            allowed,
            message_id: allowed ? 41 : null,
          }]);
        }
        case "finish_assistant_message":
          if (fake.finishMs > 0) {
            await new Promise((resolve) => setTimeout(resolve, fake.finishMs));
          }
          fake.finished.push(body);
          fake.charged += body.input_tokens + body.output_tokens;
          fake.running = false;
          return new Response(null, { status: 204 });
      }
    }
    if (url.pathname.startsWith("/rest/v1/")) {
      assert.equal(headers.get("apikey"), "anon-key");
      return await rest(fake, url, method, TOKENS[bearer] ?? null, body);
    }
    throw new Error(`unexpected request to ${url.href}`);
  };
}

/** An OpenRouter responses stream of [events], each sent under its type. */
function responsesStream(events: Row[]): Response {
  const text =
    events.map((event) =>
      `event: ${event.type}\ndata: ${JSON.stringify(event)}\n\n`
    ).join("") + "data: [DONE]\n\n";
  return new Response(text, {
    headers: { "Content-Type": "text/event-stream" },
  });
}

const usage = { input_tokens: 100, output_tokens: 20 };

/** The event ending a response of [output] items. */
const completed = (output: unknown[], used: Row = usage): Row => ({
  type: "response.completed",
  response: { status: "completed", output, usage: used },
});

const message = (text: string) => ({
  type: "message",
  role: "assistant",
  status: "completed",
  content: [{ type: "output_text", text, annotations: [] }],
});

/** A reply of [parts] of text, ending its turn. */
function says(...parts: string[]) {
  return () =>
    responsesStream([
      ...parts.map((delta) => ({ type: "response.output_text.delta", delta })),
      completed([message(parts.join(""))]),
    ]);
}

let calls = 0;
/** A function call of the tool [name] with [args], as a response's output item. */
function functionCall(name: string, args: unknown) {
  const n = ++calls;
  return {
    type: "function_call",
    id: `fc_${n}`,
    call_id: `call_${n}`,
    name,
    arguments: JSON.stringify(args),
  };
}

/** A reply calling the tool [name] with [args], its arguments streamed in two pieces. */
function calls_(name: string, args: unknown) {
  return () => {
    const call = functionCall(name, args);
    return responsesStream([
      { type: "response.output_item.added", item: { ...call, arguments: "" } },
      {
        type: "response.function_call_arguments.delta",
        delta: call.arguments.slice(0, 5),
      },
      {
        type: "response.function_call_arguments.delta",
        delta: call.arguments.slice(5),
      },
      completed([call]),
    ]);
  };
}

/** A reply of [text] and then a call of the tool [name] with [args], as one model call. */
function saysThenCalls(text: string, name: string, args: unknown) {
  return () => {
    const call = functionCall(name, args);
    return responsesStream([
      { type: "response.output_text.delta", delta: text },
      { type: "response.output_item.added", item: { ...call, arguments: "" } },
      { type: "response.function_call_arguments.delta", delta: call.arguments },
      completed([message(text), call]),
    ]);
  };
}

/** The input items of [request], the conversation the provider was sent. */
const input = (request: Row) => request.input as Row[];

/** What the last tool call of [request] answered the model. */
const answered = (request: Row) => String(input(request).at(-1)!.output);

type Event = { event: string; data: Record<string, unknown> };

function parseEvents(text: string): Event[] {
  return text.split("\n\n").filter((block) => block.trim() !== "").map(
    (block) => {
      const event = block.match(/^event: (.+)$/m)?.[1] ?? "";
      const data = block.match(/^data: (.+)$/m)?.[1] ?? "null";
      return { event, data: JSON.parse(data) };
    },
  );
}

let clock = Date.UTC(2026, 10, 4);

/**
 * The handler over [fake], logging into [logs]; [now] and [timeout] replace the clock's. Waiting
 * moves the clock on, and background tasks are kept in the fake.
 */
function handlerOf(
  fake: Fake,
  logs: LogEntry[],
  clocks: {
    now?: () => number;
    timeout?: (ms: number) => AbortSignal;
    config?: Config;
    fetch?: typeof fetch;
    keepAliveMs?: number;
  } = {},
) {
  return createHandler({
    config: clocks.config ?? readConfig((name) =>
      ({
        SUPABASE_URL,
        SUPABASE_ANON_KEY: "anon-key",
        SUPABASE_SERVICE_ROLE_KEY: "service-role-key",
      })[name]
    ),
    fetch: clocks.fetch ?? fakeFetch(fake),
    log: (entry) => logs.push(entry),
    keys: {
      get: () => Promise.resolve(fake.keyed ? "sk-test" : null),
      forget: () => {},
    },
    now: clocks.now ?? (() => clock++),
    random: (bytes) => new Uint8Array(bytes).fill(7),
    resolve: () => Promise.resolve(["93.184.216.34"]),
    timeout: clocks.timeout ?? (() => new AbortController().signal),
    skills: cardFormSkills(() => clock),
    background: (task) => fake.tasks.push(task),
    wait: async (ms) => {
      fake.waited.push(ms);
      // What runs beside the wait goes on first: a lane with nothing to read takes no other's time.
      await new Promise((done) => setTimeout(done));
      clock += ms;
    },
    keepAliveMs: clocks.keepAliveMs ?? 60_000,
  });
}

async function send(
  fake: Fake,
  options: {
    path?: string;
    token?: string | null;
    body?: unknown;
    method?: string;
    now?: () => number;
    timeout?: (ms: number) => AbortSignal;
    config?: Config;
  } = {},
) {
  const logs: LogEntry[] = [];
  const handler = handlerOf(fake, logs, options);
  const token = options.token === undefined ? "ada-token" : options.token;
  const response = await handler(
    new Request(`http://localhost${options.path ?? "/assistant"}`, {
      method: options.method ?? "POST",
      headers: token === null ? {} : { Authorization: `Bearer ${token}` },
      body: options.method === "GET" ? undefined : JSON.stringify(
        options.body ?? {
          messages: [{ role: "user", text: "영단어 노트 만들어 줘" }],
        },
      ),
    }),
  );
  const text = await response.text();
  const events =
    response.headers.get("Content-Type")?.startsWith("text/event-stream")
      ? parseEvents(text)
      : [];
  return {
    status: response.status,
    contentType: response.headers.get("Content-Type"),
    json: events.length === 0 && text !== "" ? JSON.parse(text) : null,
    events,
    logs,
  };
}

const ask = (text: string) => ({ messages: [{ role: "user", text }] });

const card = (front: string, back: string) => ({ front, back });

const JOB_ID = "0123abcd-0123-4abc-8abc-0123456789ab";

Deno.test("each route answers only its method and logs its name, a path that is none a 404", async () => {
  const routes = [
    ["/assistant", "POST", "message"],
    ["/assistant/commit", "POST", "commit"],
    ["/assistant/refine", "POST", "refine"],
    ["/assistant/settings/configuration", "POST", "settings"],
    ["/assistant/jobs/work", "POST", "work"],
    [`/assistant/jobs/${JOB_ID}`, "GET", "job"],
    [`/assistant/jobs/${JOB_ID}/cancel`, "POST", "cancel"],
    // The id in either case, and the path with a trailing slash.
    [`/assistant/jobs/${JOB_ID.toUpperCase()}`, "GET", "job"],
    ["/assistant/commit/", "POST", "commit"],
  ] as const;
  for (const [path, method, route] of routes) {
    const other = method === "GET" ? "POST" : "GET";
    const wrong = await send(seed(), { path, method: other, token: null });
    assert.equal(wrong.status, 405, `${other} ${path}`);
    assert.deepEqual(wrong.logs.map((log) => [log.route, log.outcome]), [[
      route,
      "method_not_allowed",
    ]]);
    // The control: the right method reaches the route, which refuses a caller with no token.
    const right = await send(seed(), { path, method, token: null });
    assert.equal(right.status, 401, `${method} ${path}`);
    assert.equal(right.logs[0]?.route, route);
  }
  for (
    const path of [
      "/assistant/other",
      "/assistant/commit/other",
      "/assistant/jobs/not-an-id",
      `/assistant/jobs/${JOB_ID}/other`,
      "/assistant/jobs",
    ]
  ) {
    const none = await send(seed(), { path, token: null });
    assert.equal(none.status, 404, path);
    assert.deepEqual(none.logs.map((log) => [log.route, log.outcome]), [[
      null,
      "not_found",
    ]]);
  }
});

Deno.test("a silent stretch of a message's stream is filled with comment lines, which end with it", async () => {
  const fake = seed();
  fake.replies.push(says("안녕"));
  const answered = fakeFetch(fake);
  // The model answers only after several keep-alive periods.
  const slow: typeof fetch = async (input, init) => {
    if (!new Request(input, init).url.startsWith(SUPABASE_URL)) {
      await new Promise((resolve) => setTimeout(resolve, 60));
    }
    return await answered(input, init);
  };
  const handler = handlerOf(fake, [], { fetch: slow, keepAliveMs: 5 });
  const response = await handler(
    new Request("http://localhost/assistant", {
      method: "POST",
      headers: { Authorization: "Bearer ada-token" },
      body: JSON.stringify(ask("안녕")),
    }),
  );
  const blocks = (await response.text()).split("\n\n").filter(Boolean);
  const comments = blocks.filter((block) => block === ": keep-alive");
  assert.ok(comments.length >= 2, `${comments.length} comment lines`);
  assert.equal(blocks[0], ": keep-alive");
  assert.ok(blocks.at(-1)!.startsWith("event: usage\n"));
  // A timer left running would fail this test as a leak.
});

Deno.test("a message records the cache tokens its calls read and wrote, charged as input they are part of", async () => {
  const fake = seed();
  fake.replies.push(() =>
    responsesStream([
      { type: "response.output_text.delta", delta: "안녕" },
      completed([message("안녕")], {
        ...usage,
        input_tokens_details: { cached_tokens: 70, cache_write_tokens: 25 },
      }),
    ])
  );
  const run = await send(fake);
  assert.equal(run.status, 200);
  assert.equal(fake.finished[0]!.cache_read_tokens, 70);
  assert.equal(fake.finished[0]!.cache_write_tokens, 25);
  // The client's usage event and the day's charge are as they were.
  assert.deepEqual(run.events.at(-1)!.data, {
    outcome: "ok",
    model_calls: 1,
    input_tokens: 100,
    output_tokens: 20,
    reasoning_tokens: 0,
    web_search_requests: 0,
    token_budget: 200_000,
    tokens_used: 120,
  });
});

Deno.test("a message streams its text, then one usage event last, and is recorded", async () => {
  const fake = seed();
  fake.replies.push(says("안녕", "하세요!"));
  const run = await send(fake);
  assert.equal(run.status, 200);
  assert.equal(run.contentType, "text/event-stream; charset=utf-8");
  assert.deepEqual(run.events.map((e) => e.event), ["text", "text", "usage"]);
  assert.deepEqual(run.events.slice(0, 2).map((e) => e.data.delta), [
    "안녕",
    "하세요!",
  ]);
  assert.deepEqual(run.events.at(-1)!.data, {
    outcome: "ok",
    model_calls: 1,
    input_tokens: 100,
    output_tokens: 20,
    reasoning_tokens: 0,
    web_search_requests: 0,
    token_budget: 200_000,
    tokens_used: 120,
  });
  assert.equal(fake.finished.length, 1);
  assert.equal(fake.finished[0]!.outcome, "ok");
  assert.equal(fake.finished[0]!.message_id, 41);
  // The provider is sent the configuration's model, prompt and the conversation.
  const request = fake.requests[0]!;
  assert.equal(request.model, "anthropic/claude-haiku-5.5");
  assert.match(
    String(request.instructions),
    /^You are 말랑이\.\n\n# Card forms\n/,
  );
  assert.deepEqual(input(request), [{
    role: "user",
    content: "영단어 노트 만들어 줘",
  }]);
  assert.equal(run.logs.length, 1);
  assert.equal(run.logs[0]!.outcome, "ok");
  assert.equal(run.logs[0]!.outcome_recorded, true);
  assert.ok(
    !JSON.stringify(run.logs).includes("영단어"),
    "the log holds no message text",
  );
});

Deno.test("the tool loop stops at its call limit, against a loop the model ends itself", async () => {
  const looping = seed();
  for (let i = 0; i < MAX_MODEL_CALLS + 1; i++) {
    looping.replies.push(calls_("list_decks", {}));
  }
  const run = await send(looping);
  assert.equal(looping.requests.length, MAX_MODEL_CALLS);
  assert.equal(run.events.at(-1)!.data.outcome, "depth_limit");
  assert.equal(run.events.at(-1)!.data.model_calls, MAX_MODEL_CALLS);
  assert.equal(looping.finished[0]!.outcome, "depth_limit");

  const ending = seed();
  ending.replies.push(calls_("list_decks", {}), says("노트가 하나 있어요."));
  const control = await send(ending);
  assert.equal(ending.requests.length, 2);
  assert.equal(control.events.at(-1)!.data.outcome, "ok");
  // The read tool's answer reached the model as the tool's result.
  const result = input(ending.requests[1]!).at(-1)!;
  assert.equal(result.type, "function_call_output");
  assert.deepEqual(JSON.parse(String(result.output)).decks, [{
    id: ADA_DECK,
    name: "영단어",
    card_count: 1,
  }]);
});

Deno.test("a proposal of refused cards shows nothing and tells the model why, against one shown", async () => {
  const refused = seed();
  refused.replies.push(
    calls_("propose_cards", {
      deck_id: ADA_DECK,
      groups: [{
        title: "1단원",
        format: "text",
        cards: [{ front: "" }, { blocks: [] }],
      }],
    }),
    says("다시 만들어 볼게요."),
  );
  const run = await send(refused);
  assert.deepEqual(run.events.map((e) => e.event), ["text", "usage"]);
  assert.match(answered(refused.requests[1]!), /No card could be shown/);
  assert.deepEqual(refused.writes, []);

  const shown = seed();
  shown.replies.push(
    calls_("propose_cards", {
      deck_id: ADA_DECK,
      groups: [{
        title: "1단원",
        format: "text",
        cards: [card("banana", "바나나"), card("Apple", "사과")],
      }],
    }),
    says("만들었어요."),
  );
  const control = await send(shown);
  const proposal = control.events.find((e) => e.event === "proposal")!
    .data as unknown as Proposal;
  assert.equal(proposal.kind, "cards");
  assert.deepEqual(proposal.deck, { id: ADA_DECK, name: "영단어" });
  // "Apple" matches the note's "apple" and is left out as a duplicate, as add_cards skips it.
  assert.deepEqual(proposal.groups[0]!.cards.map((c) => c.card), [
    card("banana", "바나나"),
  ]);
  assert.deepEqual(shown.writes, [], "a proposal writes nothing");
});

Deno.test("cards refused beside others shown are the model's to propose anew unsaid, against none refused", async () => {
  const answerTo = async (cards: Record<string, unknown>[]) => {
    const db = seed();
    db.replies.push(
      calls_("propose_cards", {
        deck_id: ADA_DECK,
        groups: [{ title: "1단원", format: "text", cards }],
      }),
      says("만들었어요."),
    );
    const { events } = await send(db);
    assert.equal(events.filter((e) => e.event === "proposal").length, 1);
    return answered(db.requests[1]!);
  };
  const unsaid = /user knows nothing of them/;
  assert.match(
    await answerTo([card("banana", "바나나"), { front: "" }]),
    unsaid,
  );
  assert.doesNotMatch(await answerTo([card("banana", "바나나")]), unsaid);
});

Deno.test("a proposal over 100 cards is refused whole, against 100", async () => {
  const many = (n: number) =>
    Array.from({ length: n }, (_, i) => card(`word ${i}`, `뜻 ${i}`));
  const over = seed();
  over.replies.push(
    calls_("propose_deck", {
      name: "큰 노트",
      groups: [{ title: "전부", format: "text", cards: many(101) }],
    }),
    says("나눠서 만들게요."),
  );
  const run = await send(over);
  assert.equal(run.events.filter((e) => e.event === "proposal").length, 0);
  assert.match(answered(over.requests[1]!), /at most 100 cards/);

  const full = seed();
  full.replies.push(
    calls_("propose_deck", {
      name: "큰 노트",
      groups: [{ title: "전부", format: "text", cards: many(100) }],
    }),
    says("만들었어요."),
  );
  const control = await send(full);
  const proposal = control.events.find((e) => e.event === "proposal")!
    .data as unknown as Proposal;
  assert.equal(proposal.groups[0]!.cards.length, 100);
  assert.deepEqual(proposal.deck, { id: null, name: "큰 노트" });
});

Deno.test("a choice is sent and ends the turn", async () => {
  const fake = seed();
  fake.replies.push(
    calls_("ask_choice", {
      prompt: "어떤 형식으로 만들까요?",
      options: ["단어", "빈칸 문장", "표", "알아서 섞어서"],
    }),
  );
  const run = await send(fake);
  assert.deepEqual(run.events.map((e) => e.event), ["choice", "usage"]);
  assert.deepEqual(run.events[0]!.data, {
    prompt: "어떤 형식으로 만들까요?",
    options: ["단어", "빈칸 문장", "표", "알아서 섞어서"],
  });
  assert.equal(fake.requests.length, 1, "no call follows the question");
  assert.equal(run.events.at(-1)!.data.outcome, "choice");
});

Deno.test("the text before a tool call is marked interim and the next text follows a paragraph break, against a turn of one call", async () => {
  const fake = seed();
  fake.replies.push(
    saysThenCalls("사진을 먼저 볼게요.", "list_decks", {}),
    saysThenCalls("덱을 찾았어요.", "list_decks", {}),
    says("다 됐어요."),
  );
  const run = await send(fake);
  assert.deepEqual(run.events.map((e) => [e.event, e.data.delta ?? null]), [
    ["text", "사진을 먼저 볼게요."],
    ["interim", null],
    ["text", PARAGRAPH_BREAK],
    ["text", "덱을 찾았어요."],
    ["interim", null],
    ["text", PARAGRAPH_BREAK],
    ["text", "다 됐어요."],
    ["usage", null],
  ]);
  assert.deepEqual(run.events[1]!.data, {});

  const single = seed();
  single.replies.push(says("안녕하세요!"));
  const control = await send(single);
  assert.deepEqual(control.events.map((e) => e.event), ["text", "usage"]);
});

Deno.test("a call with no text marks nothing, and the break follows only text that was marked", async () => {
  const fake = seed();
  fake.replies.push(
    calls_("list_decks", {}),
    saysThenCalls("찾았어요.", "list_decks", {}),
    calls_("list_decks", {}),
    says("끝."),
  );
  const run = await send(fake);
  assert.deepEqual(run.events.map((e) => e.event), [
    "text",
    "interim",
    "text",
    "text",
    "usage",
  ]);
  assert.deepEqual(run.events.slice(2, 4).map((e) => e.data.delta), [
    PARAGRAPH_BREAK,
    "끝.",
  ]);
});

Deno.test("the text before ask_choice in the ending call is the reply, not interim, against the same text before another tool", async () => {
  const fake = seed();
  fake.replies.push(saysThenCalls("형식을 골라 주세요.", "ask_choice", {
    prompt: "어떤 형식으로 만들까요?",
    options: ["단어", "표"],
  }));
  const run = await send(fake);
  assert.deepEqual(run.events.map((e) => e.event), [
    "text",
    "choice",
    "usage",
  ]);
  assert.equal(run.events.at(-1)!.data.outcome, "choice");

  // A question the tool refuses does not end the turn: its text is interim.
  const refused = seed();
  refused.replies.push(
    saysThenCalls("고르세요.", "ask_choice", {
      prompt: "?",
      options: ["하나"],
    }),
    says("알겠어요."),
  );
  const control = await send(refused);
  assert.deepEqual(control.events.map((e) => e.event), [
    "text",
    "interim",
    "text",
    "text",
    "usage",
  ]);
});

const PROPOSAL: Proposal = {
  id: "00000000-0000-7000-8000-0000000000f1",
  kind: "cards",
  deck: { id: ADA_DECK, name: "영단어" },
  groups: [
    {
      id: "00000000-0000-7000-8000-0000000000a1",
      title: "동물",
      format: "text",
      cards: [
        { id: "00000000-0000-7000-8000-0000000000c1", card: card("dog", "개") },
        {
          id: "00000000-0000-7000-8000-0000000000c2",
          card: card("cat", "고양이"),
        },
      ],
    },
    {
      id: "00000000-0000-7000-8000-0000000000a2",
      title: "문장",
      format: "text",
      cards: [{
        id: "00000000-0000-7000-8000-0000000000c3",
        card: card("I run", "나는 달린다"),
      }],
    },
  ],
};

Deno.test("regenerating a group remakes it alone, the other group kept as it was", async () => {
  const fake = seed();
  fake.replies.push(
    calls_("regenerate_group", {
      proposal_id: PROPOSAL.id,
      group_id: PROPOSAL.groups[1]!.id,
      format: "cloze",
      cards: [{
        blocks: [{ type: "cloze", text: "I {{c1::run}} every day" }],
      }],
    }),
    says("빈칸으로 바꿨어요."),
  );
  const run = await send(fake, {
    body: {
      messages: [
        { role: "user", text: "영단어 카드 만들어 줘" },
        { role: "assistant", text: "만들었어요.", proposals: [PROPOSAL] },
        { role: "user", text: "이 부분은 빈칸으로" },
      ],
    },
  });
  // The model read the earlier proposal's ids in the app's notes.
  assert.match(
    String(input(fake.requests[0]!)[2]!.content),
    new RegExp(PROPOSAL.groups[1]!.id),
  );
  const remade = run.events.find((e) => e.event === "proposal")!
    .data as unknown as Proposal;
  assert.equal(remade.id, PROPOSAL.id);
  assert.deepEqual(remade.groups[0], PROPOSAL.groups[0]);
  assert.equal(remade.groups[1]!.id, PROPOSAL.groups[1]!.id);
  assert.equal(remade.groups[1]!.format, "cloze");
  assert.deepEqual(remade.groups[1]!.cards.map((c) => c.card), [
    { blocks: [{ type: "cloze", text: "I {{c1::run}} every day" }] },
  ]);
});

const SENSES_CARD = {
  blocks: [{
    type: "senses",
    term: "pear",
    ask: "term",
    senses: [{ labels: [], meaning: "배", examples: [] }],
  }],
};
const CLOZE_CARD = {
  blocks: [{ type: "cloze", text: "A {{c1::plum}} is a fruit." }],
};

Deno.test("the system prompt is the configuration's prompt, then the card forms index with every form's summary", async () => {
  const fake = seed();
  fake.replies.push(says("안녕하세요!"));
  await send(fake);
  const system = String(fake.requests[0]!.instructions);
  assert.ok(system.startsWith("You are 말랑이.\n\n# Card forms\n"));
  for (const form of FORMS) {
    assert.ok(system.includes(`- **${form}** — ${SEED[form].summary}\n`), form);
  }
  assert.match(
    system,
    /Every card of a proposal group takes the group's form\.\n\n# Replies\n/,
  );
  assert.ok(system.endsWith(REPLY_RULES));
  assert.match(REPLY_RULES, /one reply a turn/);
  assert.match(REPLY_RULES, /in Markdown/);
  assert.match(REPLY_RULES, /Never name a tool, a field or an error's text/);
  // Neither the guides nor an instruction to read one: that is prompt v2's, an admin's to apply.
  assert.ok(!system.includes(SEED.table.text));
  assert.ok(!system.includes("read_card_form"));
});

Deno.test("the reply rules tell the model to answer in the language of the user's latest message, on a chat turn and on the turn after a photo job, English as the control", async () => {
  const job = "f0000000-0000-7000-8000-000000000011";
  const turns: [string, unknown[]][] = [
    ["Korean chat", [{ role: "user", text: "영단어 카드 만들어 줘" }]],
    ["English chat", [{ role: "user", text: "Make me vocabulary cards" }]],
    ["Korean photo job", [
      { role: "user", text: "읽어 줘", photos: [photoOf(1)] },
      { role: "assistant", text: "읽고 있어요.", job: { id: job, photos: 1 } },
      { role: "user", text: "다 됐어?" },
    ]],
    ["English photo job", [
      { role: "user", text: "Read these", photos: [photoOf(1)] },
      { role: "assistant", text: "Reading.", job: { id: job, photos: 1 } },
      { role: "user", text: "Done yet?" },
    ]],
  ];
  for (const [name, messages] of turns) {
    const fake = seed();
    fake.replies.push(says("ok"));
    await send(fake, { body: { messages } });
    const system = String(fake.requests[0]!.instructions);
    assert.ok(system.endsWith(REPLY_RULES), name);
    assert.match(
      system,
      /in the language of the user's latest message with words in it: Korean for a Korean message, English for an English one/,
      name,
    );
    // The control: the rule names no one language to answer in, so an English message is not forced into Korean.
    assert.ok(!/always (in )?Korean/i.test(system), name);
  }
});

Deno.test("read_card_form answers the form's served guide, the text MCP serves, and refuses a form that is none", async () => {
  const fake = seed();
  fake.skills = fake.skills.map((row) =>
    row.form === "table" ? { ...row, text: "Edited table guide." } : row
  );
  fake.replies.push(
    calls_("read_card_form", { form: "table" }),
    calls_("read_card_form", { form: "flip" }),
    says("알겠어요."),
  );
  await send(fake);
  const read = input(fake.requests[1]!).at(-1)!;
  assert.equal(read.output, "Edited table guide.");
  const refused = answered(fake.requests[2]!);
  assert.match(
    refused,
    /^form must be one of text, senses, cloze, table, image, mixed\./,
  );
  // Control: the tool knows every form the index names, each answered its own guide.
  for (const form of FORMS) {
    const each = seed();
    each.replies.push(calls_("read_card_form", { form }), says("네."));
    await send(each);
    assert.equal(answered(each.requests[1]!), SEED[form].text, form);
  }
});

Deno.test("a proposal whose group mixes forms shows nothing and names each card out of its form, against a group a form", async () => {
  const fake = seed();
  fake.replies.push(
    calls_("propose_cards", {
      deck_id: ADA_DECK,
      groups: [{
        title: "과일",
        format: "senses",
        cards: [SENSES_CARD, CLOZE_CARD],
      }],
    }),
    says("고칠게요."),
  );
  const run = await send(fake);
  assert.ok(!run.events.some((e) => e.event === "proposal"));
  const refused = input(fake.requests[1]!).at(-1)!;
  assert.match(
    String(refused.output),
    /^Nothing was shown: a group holds cards of one form, and card 1 of group 0 \(과일, senses\) is a cloze card\. Move each into a group of its form/,
  );
  assert.deepEqual(fake.writes, []);
  // Control: the same cards in a group of each form are shown.
  const split = seed();
  split.replies.push(
    calls_("propose_cards", {
      deck_id: ADA_DECK,
      groups: [
        { title: "단어", format: "senses", cards: [SENSES_CARD] },
        { title: "문장", format: "cloze", cards: [CLOZE_CARD] },
      ],
    }),
    says("만들었어요."),
  );
  const shown = (await send(split)).events.find((e) => e.event === "proposal")!
    .data as unknown as Proposal;
  assert.deepEqual(shown.groups.map((g) => [g.title, g.format]), [
    ["단어", "senses"],
    ["문장", "cloze"],
  ]);
});

Deno.test("a mixed group holds only cards that combine forms, and a text block beside one form is that form", async () => {
  const combined = {
    blocks: [
      ...SENSES_CARD.blocks,
      { type: "cloze", text: "I ate a {{c1::pear}}." },
    ],
  };
  const named = {
    blocks: [{ type: "text", front: "과일" }, ...CLOZE_CARD.blocks],
  };
  const fake = seed();
  fake.replies.push(
    calls_("propose_deck", {
      name: "과일",
      groups: [
        { title: "섞어서", format: "mixed", cards: [combined] },
        { title: "빈칸", format: "cloze", cards: [named] },
      ],
    }),
    says("만들었어요."),
  );
  const shown = (await send(fake)).events.find((e) => e.event === "proposal")!
    .data as unknown as Proposal;
  assert.deepEqual(shown.groups.map((g) => g.cards.length), [1, 1]);
  // Control: a card of one form in a mixed group is refused as mixing forms.
  const wrong = seed();
  wrong.replies.push(
    calls_("propose_deck", {
      name: "과일",
      groups: [{ title: "섞어서", format: "mixed", cards: [combined, named] }],
    }),
    says("고칠게요."),
  );
  await send(wrong);
  assert.match(
    answered(wrong.requests[1]!),
    /card 1 of group 0 \(섞어서, mixed\) is a cloze card/,
  );
});

Deno.test("propose_changes groups changes by form and refuses a group that mixes them, against the card in its form's group", async () => {
  const change = (format: string) => ({
    deck_id: ADA_DECK,
    groups: [{
      title: "고치기",
      format,
      cards: [{
        id: "00000000-0000-7000-8000-000000000c01",
        blocks: [{ type: "text", front: "apple", back: "사과 (과일)" }],
      }],
    }],
  });
  const fake = seed();
  fake.replies.push(calls_("propose_changes", change("cloze")), says("네."));
  const refused = await send(fake);
  assert.ok(!refused.events.some((e) => e.event === "proposal"));
  assert.match(
    answered(fake.requests[1]!),
    /card 0 of group 0 \(고치기, cloze\) is a text card/,
  );
  const control = seed();
  control.replies.push(calls_("propose_changes", change("text")), says("네."));
  const shown = (await send(control)).events.find((e) =>
    e.event === "proposal"
  )!.data as unknown as Proposal;
  assert.equal(shown.kind, "changes");
  assert.deepEqual(shown.groups.map((g) => [g.title, g.format]), [
    ["고치기", "text"],
  ]);
  assert.equal(
    shown.groups[0]!.cards[0]!.id,
    "00000000-0000-7000-8000-000000000c01",
  );
});

Deno.test("regenerating a group in a form its cards do not take is refused, and the proposal stays as it was", async () => {
  const fake = seed();
  fake.replies.push(
    calls_("regenerate_group", {
      proposal_id: PROPOSAL.id,
      group_id: PROPOSAL.groups[1]!.id,
      format: "senses",
      cards: [CLOZE_CARD],
    }),
    says("고칠게요."),
  );
  const run = await send(fake, {
    body: {
      messages: [
        { role: "user", text: "영단어 카드 만들어 줘" },
        { role: "assistant", text: "만들었어요.", proposals: [PROPOSAL] },
        { role: "user", text: "이 부분은 단어로" },
      ],
    },
  });
  assert.ok(!run.events.some((e) => e.event === "proposal"));
  assert.match(
    answered(fake.requests[1]!),
    /card 0 of group 0 \(문장, senses\) is a cloze card/,
  );
});

/** The proposal that a call of revise_cards with [args] over [proposal] shows, or its refusal. */
async function revised(
  fake: Fake,
  proposal: Proposal,
  args: Row,
): Promise<Proposal | string> {
  fake.replies.push(
    calls_("revise_cards", { proposal_id: proposal.id, ...args }),
    says("바꿨어요."),
  );
  const run = await send(fake, {
    body: {
      messages: [
        { role: "user", text: "영단어 카드 만들어 줘" },
        { role: "assistant", text: "만들었어요.", proposals: [proposal] },
        { role: "user", text: "2번 바꾸고 3번은 빼 줘" },
      ],
    },
  });
  const shown = run.events.find((e) => e.event === "proposal");
  return shown === undefined
    ? answered(fake.requests.at(-1)!)
    : shown.data as unknown as Proposal;
}

Deno.test("revise_cards changes and takes out the cards named by number, every other card and the draft's id as they were", async () => {
  const both = await revised(seed(), PROPOSAL, {
    cards: [{ number: 2, card: card("cow", "소") }],
    remove: [3],
  });
  assert.ok(typeof both !== "string");
  assert.equal(both.id, PROPOSAL.id);
  assert.equal(both.groups.length, 1, "the group left with no card is dropped");
  assert.equal(both.groups[0]!.id, PROPOSAL.groups[0]!.id);
  assert.deepEqual(both.groups[0]!.cards[0], PROPOSAL.groups[0]!.cards[0]);
  assert.deepEqual(both.groups[0]!.cards[1]!.card, card("cow", "소"));
  // A card changed in all but its front repeats no other.
  const back = await revised(seed(), PROPOSAL, {
    cards: [{ number: 1, card: card("dog", "강아지") }],
  });
  assert.ok(typeof back !== "string");
  assert.deepEqual(back.groups[0]!.cards[0]!.card, card("dog", "강아지"));
  assert.deepEqual(back.groups[1], PROPOSAL.groups[1]);
});

Deno.test("revise_cards changes nothing when a number, a card, its form or its front does not fit, and says which", async () => {
  const cases: [Row, RegExp][] = [
    [{}, /from 1 to 3/],
    [{ remove: [4] }, /from 1 to 3/],
    [{ remove: [1, 1] }, /named once/],
    [{ cards: [{ number: 2, card: null }] }, /and remove as a list/],
    [{ cards: [{ number: 1, card: { front: "" } }] }, /card 1:/],
    [{ cards: [{ number: 1, card: CLOZE_CARD }] }, /card 1 is now a cloze/],
    [{ cards: [{ number: 1, card: card("cat", "x") }] }, /card 1 repeats/],
    [{ cards: [{ number: 1, card: card("apple", "x") }] }, /card 1 repeats/],
    [{ remove: [1, 2, 3] }, /takes every card out/],
    [{ proposal_id: ADA_DECK, remove: [1] }, /No proposal/],
  ];
  for (const [args, reason] of cases) {
    const answer = await revised(seed(), PROPOSAL, args);
    assert.ok(typeof answer === "string", JSON.stringify(args));
    assert.match(answer, reason);
  }
});

Deno.test("revise_cards keeps a changed card's own id in a draft of changes, and refuses one gone from the note", async () => {
  const stored = "00000000-0000-7000-8000-000000000c01";
  const changes: Proposal = {
    id: PROPOSAL.id,
    kind: "changes",
    deck: { id: ADA_DECK, name: "영단어" },
    groups: [{
      id: PROPOSAL.groups[0]!.id,
      title: "과일",
      format: "text",
      cards: [{ id: stored, card: { id: stored, ...card("apple", "사과 ") } }],
    }],
  };
  const args = { cards: [{ number: 1, card: card("apple", "능금") }] };
  const kept = await revised(seed(), changes, args);
  assert.ok(typeof kept !== "string");
  assert.deepEqual(kept.groups[0]!.cards, [
    { id: stored, card: { ...card("apple", "능금"), id: stored } },
  ]);
  const gone = seed();
  gone.cards[0]!.deleted_at = "2026-11-01";
  assert.match(
    String(await revised(gone, changes, args)),
    /card 1 is no longer in the note/,
  );
});

/** Adds the first group of a draft for a new note, then sends "3번만 고쳐 줘" with the draft as it was. */
async function askedOnceAdded(
  change: (fake: Fake) => void,
  tool: [string, Row] = ["revise_cards", { remove: [1] }],
) {
  const fake = seed();
  const draft = { ...PROPOSAL, deck: { id: null, name: "영단어" } };
  await send(fake, {
    path: "/assistant/commit",
    body: {
      proposal: draft,
      checked: {
        [draft.groups[0]!.id]: draft.groups[0]!.cards.map((c) => c.id),
      },
    },
  });
  change(fake);
  fake.replies.push(
    calls_(tool[0], { proposal_id: draft.id, ...tool[1] }),
    says("네"),
  );
  const run = await send(fake, {
    body: {
      messages: [
        { role: "user", text: "영단어 카드 만들어 줘" },
        { role: "assistant", text: "만들었어요.", proposals: [draft] },
        { role: "user", text: "3번만 고쳐 줘" },
      ],
    },
  });
  return {
    note: String(input(fake.requests[0]!).at(-1)!.content),
    answer: answered(fake.requests.at(-1)!),
    shown: run.events.some((e) => e.event === "proposal"),
    deck: fake.decks.at(-1)!,
  };
}

Deno.test("a draft the user added is told as its cards are in the note now, and is not shown again to be added twice", async () => {
  const [dog, cat] = PROPOSAL.groups[0]!.cards;
  const added = await askedOnceAdded((fake) => {
    const stored = fake.cards.find((one) => one.id === dog!.id)!;
    const [block] = stored.front as Row[];
    stored.front = [{ ...block, payload: { front: "puppy", back: "강아지" } }];
  });
  assert.ok(
    added.note.includes(
      `2 of its 3 cards are in their note "영단어" (deck_id ${added.deck.id})`,
    ),
    "the note made, not the other of its name",
  );
  assert.match(
    added.note,
    new RegExp(`1\\. \\(card_id ${dog!.id}\\) .*"puppy".*"강아지"`),
  );
  assert.ok(!added.note.includes("dog"), "not as the draft had it");
  assert.match(added.note, new RegExp(`2\\. \\(card_id ${cat!.id}\\) `));
  assert.match(added.note, /\n3\. \{"front":"I run"/);
  assert.match(added.answer, /has added that draft .* propose_changes/);
  assert.ok(!added.shown);
  const remade = await askedOnceAdded(() => {}, ["regenerate_group", {
    group_id: PROPOSAL.groups[0]!.id,
    format: "text",
    cards: [card("cow", "소")],
  }]);
  assert.match(remade.answer, /has added that draft/);
  // Control: with the note's cards deleted, the draft is open to change again.
  const deleted = await askedOnceAdded((fake) => {
    for (const one of fake.cards) one.deleted_at = "2026-11-01";
  });
  assert.ok(!deleted.note.includes("has added"));
  assert.ok(deleted.shown);
});

Deno.test("a card added keeps its draft's id, against one whose id is taken", async () => {
  const fake = seed();
  const cards = PROPOSAL.groups[0]!.cards;
  const once = await commitOf(fake, { id: null, name: "하나" }, cards);
  assert.deepEqual(
    once.json.added.map((a: Row) => a.id),
    cards.map((c) => c.id),
  );
  for (const one of fake.cards) one.deleted_at = "2026-11-01";
  const again = await commitOf(fake, { id: null, name: "둘" }, cards);
  assert.equal(again.status, 200);
  assert.equal(new Set(fake.cards.map((one) => one.id)).size, 5);
});

Deno.test("two drafts for one new note make one note, whichever is added first, against a note of the name made before them", async () => {
  const fake = seed();
  const [first, second] = PROPOSAL.groups[0]!.cards;
  // The note of that name the user had is older than the drafts.
  const older = "00000000-0000-7000-8000-000000000001";
  fake.decks.push({ ...fake.decks[0], id: older, name: "동물" });
  const deck = { id: null, name: "동물" };
  const one = await commitOf(fake, deck, [second!]);
  const two = await commitOf(fake, deck, [first!, second!]);
  assert.notEqual(one.json.deck.id, older);
  assert.equal(two.json.deck.id, one.json.deck.id);
  assert.deepEqual(two.json.added.map((a: Row) => a.front), ["dog"]);
  assert.equal(live(fake, "동물").length, 2);
});

Deno.test("a message reads the user's notes for what was added only when it holds a draft", async () => {
  const reads = async (proposals?: Proposal[]) => {
    const fake = seed();
    fake.replies.push(says("네"));
    let count = 0;
    const fetchOf = fakeFetch(fake);
    const handler = handlerOf(fake, [], {
      fetch: (url, init) => {
        if (/\/rest\/v1\/(cards|decks)/.test(String(url))) count++;
        return fetchOf(url, init);
      },
    });
    const response = await handler(
      new Request("http://localhost/assistant", {
        method: "POST",
        headers: { Authorization: "Bearer ada-token" },
        body: JSON.stringify({
          messages: [
            { role: "user", text: "안녕" },
            { role: "assistant", text: "네", ...(proposals && { proposals }) },
            { role: "user", text: "그래" },
          ],
        }),
      }),
    );
    await response.text();
    return count;
  };
  assert.equal(await reads(), 0);
  assert.equal(await reads([PROPOSAL]), 1);
});

Deno.test("a card's form is written out for the model once, in propose_deck", async () => {
  const fake = seed();
  fake.replies.push(says("네"));
  await send(fake);
  const tools = fake.requests[0]!.tools as Row[];
  const written = tools.filter((tool) =>
    JSON.stringify(tool.parameters).includes('"meaning"')
  );
  assert.deepEqual(written.map((tool) => tool.name), ["propose_deck"]);
});

Deno.test("a message whose card forms cannot be read is refused unavailable before it starts, against one read", async () => {
  const fake = seed();
  fake.skillsDown = true;
  const run = await send(fake);
  assert.equal(run.status, 503);
  assert.deepEqual(run.json, { error: "unavailable" });
  assert.equal(fake.begun, 0);
  assert.equal(fake.requests.length, 0);
  // Control: a database missing a form's skill is refused too, rather than indexing a gap.
  const gap = seed();
  gap.skills = gap.skills.filter((row) => row.form !== "mixed");
  assert.equal((await send(gap)).status, 503);
  const read = seed();
  read.replies.push(says("안녕하세요!"));
  assert.equal((await send(read)).status, 200);
  assert.equal(read.begun, 1);
});

Deno.test("a commit adds only the checked cards through add_cards", async () => {
  const fake = seed();
  const run = await send(fake, {
    path: "/assistant/commit",
    body: {
      proposal: PROPOSAL,
      checked: {
        [PROPOSAL.groups[0]!.id]: [PROPOSAL.groups[0]!.cards[1]!.id],
        [PROPOSAL.groups[1]!.id]: [],
      },
    },
  });
  assert.equal(run.status, 200);
  assert.deepEqual(run.json.deck, { id: ADA_DECK, name: "영단어" });
  assert.deepEqual(run.json.added.map((a: Row) => a.front), ["cat"]);
  const inserted = fake.cards.filter((c) => c.deck_id === ADA_DECK).map((c) =>
    c.card_key
  );
  assert.deepEqual(inserted, ["apple", "cat"]);
  assert.equal(run.logs[0]!.outcome, "committed");
});

Deno.test("a commit of a new note creates it with every checked card", async () => {
  const fake = seed();
  const proposal = { ...PROPOSAL, deck: { id: null, name: "동물 노트" } };
  const run = await send(fake, {
    path: "/assistant/commit",
    body: {
      proposal,
      checked: {
        [PROPOSAL.groups[0]!.id]: PROPOSAL.groups[0]!.cards.map((c) => c.id),
      },
    },
  });
  assert.equal(run.status, 200);
  assert.equal(run.json.deck.name, "동물 노트");
  const deck = fake.decks.find((d) => d.name === "동물 노트")!;
  assert.equal(deck.user_id, ADA);
  assert.deepEqual(
    fake.cards.filter((c) => c.deck_id === deck.id).map((c) => c.card_key),
    ["dog", "cat"],
  );
});

Deno.test("a commit adds its cards with no model asked, also while every message is refused for want of a configuration or a key", async () => {
  const off: ((fake: Fake) => void)[] = [
    (fake) => fake.unconfigured = true,
    (fake) => fake.keyed = false,
  ];
  for (const turnOff of off) {
    const fake = seed();
    turnOff(fake);
    // Control: a message is refused.
    assert.equal((await send(fake)).status, 503);
    const run = await commitOf(
      fake,
      PROPOSAL.deck,
      PROPOSAL.groups[0]!.cards,
    );
    assert.equal(run.status, 200);
    assert.equal(run.json.added.length, 2);
    assert.equal(fake.requests.length, 0);
    assert.equal(fake.begun, 0);
  }
});

/** A commit of [cards] as one group of [proposal]'s deck, every one checked. */
function commitOf(
  fake: Fake,
  deck: Proposal["deck"],
  cards: Proposal["groups"][number]["cards"],
) {
  const group = { ...PROPOSAL.groups[0]!, cards };
  return send(fake, {
    path: "/assistant/commit",
    body: {
      proposal: { ...PROPOSAL, deck, groups: [group] },
      checked: { [group.id]: cards.map((c) => c.id) },
    },
  });
}

const BARE = (n: number) => ({
  id: `00000000-0000-7000-8000-${String(n).padStart(12, "0")}`,
  card: { blocks: [] },
});
const live = (fake: Fake, name: string) =>
  fake.decks.filter((d) => d.name === name && d.deleted_at === null);

Deno.test("a commit that refuses every card answers a refusal with each reason and leaves no new note behind, against one that wrote a card", async () => {
  const fake = seed();
  const run = await commitOf(fake, { id: null, name: "빈 노트" }, [
    BARE(1),
    BARE(2),
  ]);
  assert.equal(run.status, 422);
  assert.equal(run.json.error, "refused");
  assert.match(run.json.message, /^No card was written\. Card 0: .* Card 1: /);
  assert.equal(live(fake, "빈 노트").length, 0);
  assert.equal(run.logs[0]!.outcome, "refused");
  // Control: one card written keeps the 200, and the new note.
  const kept = seed();
  const ok = await commitOf(kept, { id: null, name: "새 노트" }, [
    BARE(1),
    PROPOSAL.groups[0]!.cards[0]!,
  ]);
  assert.equal(ok.status, 200);
  assert.equal(ok.json.added.length, 1);
  assert.equal(ok.json.refused.length, 1);
  assert.equal(live(kept, "새 노트").length, 1);
});

Deno.test("a commit that skips every card as a duplicate answers a refusal and leaves the existing note", async () => {
  const fake = seed();
  const run = await commitOf(fake, PROPOSAL.deck, [
    { id: PROPOSAL.groups[0]!.cards[0]!.id, card: card("apple", "사과") },
  ]);
  assert.equal(run.status, 422);
  assert.match(run.json.message, /^No card was written\. Card 0: /);
  assert.equal(live(fake, "영단어").length, 1);
});

Deno.test("a commit of a new note whose add_cards is refused whole leaves no note behind", async () => {
  const fake = seed();
  // The note is gone when add_cards reads it, as one deleted between the two calls.
  fake.unreadDecks = 1;
  const run = await commitOf(fake, { id: null, name: "사라진 노트" }, [
    PROPOSAL.groups[0]!.cards[0]!,
  ]);
  assert.equal(run.status, 422);
  assert.match(run.json.message, /No deck of the signed-in user/);
  assert.equal(fake.decks.some((d) => d.name === "사라진 노트"), true);
  assert.equal(live(fake, "사라진 노트").length, 0);
  assert.equal(run.logs[0]!.left_deck_id, undefined);
  // A note whose deletion is refused too is logged by id and reason, and the answer is the same.
  const stuck = seed();
  stuck.unreadDecks = 2;
  const left = await commitOf(stuck, { id: null, name: "남은 노트" }, [
    PROPOSAL.groups[0]!.cards[0]!,
  ]);
  assert.equal(left.status, 422);
  assert.match(left.json.message, /No deck of the signed-in user/);
  assert.equal(live(stuck, "남은 노트").length, 1);
  assert.equal(left.logs.length, 1);
  assert.equal(left.logs[0]!.left_deck_id, live(stuck, "남은 노트")[0]!.id);
  assert.match(left.logs[0]!.left_reason!, /No deck of the signed-in user/);
  assert.equal(JSON.stringify(left.logs[0]).includes("dog"), false);
});

Deno.test("a changes commit that updates no card answers a refusal with each reason, against one that updates a card", async () => {
  const APPLE = "00000000-0000-7000-8000-000000000c01";
  const change = (id: string) => ({
    id: "00000000-0000-7000-8000-0000000000d1",
    card: {
      id,
      blocks: [{ type: "text", front: "apple", back: "사과 (과일)" }],
    },
  });
  const changes = (fake: Fake, id: string) => {
    const group = { ...PROPOSAL.groups[0]!, cards: [change(id)] };
    return send(fake, {
      path: "/assistant/commit",
      body: {
        proposal: { ...PROPOSAL, kind: "changes", groups: [group] },
        checked: { [group.id]: [change(id).id] },
      },
    });
  };
  const missing = await changes(
    seed(),
    "00000000-0000-7000-8000-000000000c99",
  );
  assert.equal(missing.status, 422);
  assert.equal(missing.json.error, "refused");
  assert.match(missing.json.message, /^No card was written\. Card 0: /);
  const fake = seed();
  const ok = await changes(fake, APPLE);
  assert.equal(ok.status, 200);
  assert.equal(ok.json.updated.length, 1);
  assert.equal(live(fake, "영단어").length, 1);
});

Deno.test("a commit refuses a card its group lacks and another user's note, against its own", async () => {
  const unknown = await send(seed(), {
    path: "/assistant/commit",
    body: {
      proposal: PROPOSAL,
      checked: { [PROPOSAL.groups[0]!.id]: [PROPOSAL.groups[1]!.cards[0]!.id] },
    },
  });
  assert.equal(unknown.status, 400);
  assert.match(unknown.json.message, /has no card/);

  const graces = seed();
  const theirs = await send(graces, {
    path: "/assistant/commit",
    body: {
      proposal: { ...PROPOSAL, deck: { id: GRACE_DECK, name: "Grace's" } },
      checked: { [PROPOSAL.groups[0]!.id]: [PROPOSAL.groups[0]!.cards[0]!.id] },
    },
  });
  assert.equal(theirs.status, 422);
  assert.match(theirs.json.message, /No deck of the signed-in user/);
  assert.deepEqual(graces.writes, []);

  const own = await send(seed(), {
    path: "/assistant/commit",
    body: {
      proposal: PROPOSAL,
      checked: { [PROPOSAL.groups[0]!.id]: [PROPOSAL.groups[0]!.cards[0]!.id] },
    },
  });
  assert.equal(own.status, 200);
});

Deno.test("a message with the month's cost spent is refused by a name of its own before any model call", async () => {
  const spent = seed();
  spent.monthSpent = true;
  // Whatever else holds it back, the month is what to say: a day later it is spent all the same.
  spent.charged = 200_000;
  spent.running = true;
  const run = await send(spent);
  assert.equal(run.status, 429);
  assert.deepEqual(run.json, { error: "month_limit" });
  assert.equal(spent.requests.length, 0);
  assert.equal(run.logs[0]!.outcome, "month_limit");
});

Deno.test("a message with the day's token budget spent is refused before any model call, against one token left", async () => {
  const spent = seed();
  spent.charged = 200_000;
  const run = await send(spent);
  assert.equal(run.status, 429);
  assert.deepEqual(run.json, {
    error: "rate_limited",
    token_budget: 200_000,
    tokens_used: 200_000,
  });
  assert.equal(spent.requests.length, 0);
  assert.equal(run.logs[0]!.outcome, "rate_limited");

  // One token left lets a message start, and it is charged whole past the budget.
  const left = seed();
  left.charged = 199_999;
  left.replies.push(says("네"));
  const control = await send(left);
  assert.equal(control.status, 200);
  assert.equal(control.events.at(-1)!.data.tokens_used, 200_119);
  assert.equal(left.charged, 200_119);
});

Deno.test("a message while another of the user's runs is refused as busy, against one after it ended", async () => {
  const fake = seed();
  fake.running = true;
  const run = await send(fake);
  assert.equal(run.status, 429);
  assert.deepEqual(run.json, { error: "busy" });
  assert.equal(fake.requests.length, 0);
  assert.equal(run.logs[0]!.outcome, "busy");

  fake.running = false;
  fake.replies.push(says("네"));
  assert.equal((await send(fake)).status, 200);
});

Deno.test("a message is charged before the client sees its end, so the next one may start at once", async () => {
  const fake = seed();
  // A record that takes a while, as one over the network does.
  fake.finishMs = 20;
  fake.replies.push(says("네"), says("또"));
  const handler = handlerOf(fake, []);
  const request = () =>
    new Request("http://localhost/assistant", {
      method: "POST",
      headers: { Authorization: "Bearer ada-token" },
      body: JSON.stringify(ask("안녕")),
    });
  const first = await handler(request());
  const reader = first.body!.pipeThrough(new TextDecoderStream()).getReader();
  let read = "";
  while (!read.includes("event: usage")) {
    const next = await reader.read();
    assert.ok(!next.done, "the stream ended before its usage event");
    read += next.value;
  }
  // The usage event has arrived and the stream is not yet read to its end.
  const second = await handler(request());
  assert.equal(second.status, 200);
  await second.body?.cancel();
  await reader.cancel();
});

Deno.test("a provider without a key is refused uncounted", async () => {
  const fake = seed();
  fake.keyed = false;
  const run = await send(fake);
  assert.equal(run.status, 503);
  assert.deepEqual(run.json, { error: "unavailable" });
  assert.equal(fake.begun, 0);
});

Deno.test("citations are streamed once each", async () => {
  const fake = seed();
  const cited = {
    type: "response.output_text.annotation.added",
    annotation: {
      type: "url_citation",
      url: "https://example.com/a",
      title: "A",
    },
  };
  fake.replies.push(() =>
    responsesStream([
      { type: "response.output_text.delta", delta: "서울은 수도예요." },
      cited,
      cited,
      completed([message("서울은 수도예요.")], {
        ...usage,
        server_tool_use_details: { web_search_requests: 1 },
      }),
    ])
  );
  const run = await send(fake);
  assert.deepEqual(
    run.events.filter((e) => e.event === "citation").map((e) => e.data),
    [
      { url: "https://example.com/a", title: "A" },
    ],
  );
  assert.equal(run.events.at(-1)!.data.web_search_requests, 1);
});

Deno.test("a failed provider call ends the stream with an error and records it", async () => {
  const fake = seed();
  fake.replies.push(() =>
    Response.json({ error: { message: "overloaded" } }, { status: 529 })
  );
  const run = await send(fake);
  assert.deepEqual(run.events.map((e) => e.event), ["error", "usage"]);
  assert.equal(run.events.at(-1)!.data.outcome, "model_error");
  assert.equal(fake.finished[0]!.outcome, "model_error");
});

Deno.test("a refused model call logs the provider's status and a known code, never its text or an unknown code", async () => {
  const logged = async (reply: () => Response) => {
    const fake = seed();
    fake.replies.push(reply);
    const run = await send(fake);
    assert.equal(run.logs.length, 1);
    assert.equal(
      JSON.stringify([run.logs, run.events]).includes("영단어"),
      false,
    );
    const { outcome, provider_status, provider_error } = run.logs[0]!;
    return [outcome, provider_status, provider_error];
  };
  const refuse = (status: number, body: unknown) => () =>
    Response.json(body, { status });
  const text = "blocked: 영단어 노트 만들어 줘";

  assert.deepEqual(
    await logged(refuse(403, {
      error: {
        code: 403,
        message: text,
        metadata: { error_type: "permission_denied", raw: text },
      },
    })),
    ["model_error", 403, "permission_denied"],
  );
  assert.deepEqual(
    await logged(refuse(404, { error: { code: text, message: text } })),
    ["model_error", 404, null],
    "a code outside the list is not kept",
  );
  assert.deepEqual(
    await logged(refuse(404, {
      error: {
        code: 404,
        message: "No endpoints found matching your data policy.",
      },
    })),
    ["model_error", 404, "no_provider_for_terms"],
  );
  assert.deepEqual(
    await logged(() => new Response(text, { status: 502 })),
    ["model_error", 502, null],
    "a body that is not JSON",
  );
  assert.deepEqual(
    await logged(() =>
      responsesStream([{
        type: "response.failed",
        response: {
          error: { code: "server_error", message: text },
          error_type: "provider_unavailable",
        },
      }])
    ),
    ["model_error", 200, "provider_unavailable"],
    "a stream that fails after it began",
  );
  assert.deepEqual(
    await logged(() => {
      throw new TypeError("error sending request");
    }),
    ["model_error", null, null],
    "a provider that was not reached",
  );
  assert.deepEqual(
    await logged(says("네")),
    ["ok", undefined, undefined],
    "control: an answered call names no failure",
  );
});

Deno.test("a refused photo read logs the provider's status and code", async () => {
  const fake = seed();
  jobOf(fake, ADA, [photoOf(1)]);
  const refused = () =>
    Response.json({ error: { type: "rate_limit_error" } }, { status: 429 });
  fake.replies.push(refused, refused, refused);
  const run = await runWorker(fake);
  const read = run.logs.find((entry) => entry.user_id !== null)!;
  assert.deepEqual(
    [read.outcome, read.provider_status, read.provider_error],
    ["model_error", 429, "rate_limit_error"],
  );
});

Deno.test("the open note is named to the model", async () => {
  const fake = seed();
  fake.replies.push(says("네"));
  await send(fake, {
    body: { ...ask("카드 더 만들어 줘"), context: { deck_id: ADA_DECK } },
  });
  assert.match(
    String(fake.requests[0]!.instructions),
    /inside their note "영단어"/,
  );
});

Deno.test("an assistant turn that said nothing is left out of the history and its user turns meet as one, against a user turn that said nothing refused", async () => {
  const fake = seed();
  fake.replies.push(says("네"));
  const run = await send(fake, {
    body: {
      messages: [
        { role: "user", text: "안녕" },
        { role: "assistant", text: "" },
        { role: "user", text: "다시" },
      ],
    },
  });
  assert.equal(run.status, 200);
  const sent = input(fake.requests[0]!);
  assert.deepEqual(sent.map((m) => m.role), ["user"]);
  assert.equal(sent[0]!.content, "안녕\n\n다시");
  // Control: an empty user turn is still refused, and an empty turn between replies is left out.
  const refused = await send(seed(), {
    body: {
      messages: [
        { role: "user", text: "" },
        { role: "assistant", text: "응" },
        { role: "user", text: "다시" },
      ],
    },
  });
  assert.equal(refused.status, 400);
  const kept = seed();
  kept.replies.push(says("네"));
  assert.equal(
    (await send(kept, {
      body: {
        messages: [
          { role: "user", text: "하나" },
          { role: "assistant", text: "응" },
          { role: "user", text: "둘" },
          { role: "assistant", text: "" },
          { role: "user", text: "셋" },
        ],
      },
    })).status,
    200,
  );
  assert.deepEqual(
    input(kept.requests[0]!).map((m) => m.role),
    ["user", "assistant", "user"],
  );
});

Deno.test("a history that starts with an assistant turn is sent from its first user turn, against one that starts with a user", async () => {
  const fake = seed();
  fake.replies.push(says("네"));
  const run = await send(fake, {
    body: {
      messages: [
        { role: "assistant", text: "앞의 답" },
        { role: "user", text: "물어봄" },
      ],
    },
  });
  assert.equal(run.status, 200);
  assert.deepEqual(
    input(fake.requests[0]!).map((m) => m.role),
    ["user"],
  );
});

Deno.test("requests are refused before any count: no token, a suspended user, a malformed body", async () => {
  const fake = seed();
  assert.equal((await send(fake, { token: null })).status, 401);
  assert.equal((await send(fake, { token: "forged" })).status, 401);
  assert.equal((await send(fake, { method: "GET" })).status, 405);
  assert.equal((await send(fake, { body: { messages: [] } })).status, 400);
  assert.equal(
    (await send(fake, {
      body: { messages: [{ role: "assistant", text: "hi" }] },
    })).status,
    400,
  );
  const suspended = seed();
  suspended.suspended.add(ADA);
  assert.equal((await send(suspended)).status, 403);
  assert.equal(fake.begun + suspended.begun, 0);
  assert.equal(fake.requests.length + suspended.requests.length, 0);
});

/** An Anthropic messages stream of [events]. */
function messagesStream(events: unknown[]): Response {
  return new Response(
    events.map((event) => `data: ${JSON.stringify(event)}\n\n`).join(""),
    { headers: { "Content-Type": "text/event-stream" } },
  );
}

Deno.test("a call the provider paused is sent again to go on, within the call limit", async () => {
  const fake = seed();
  fake.configuration = {
    ...fake.configuration,
    provider: "anthropic",
    model: "claude-haiku-5-5",
  };
  fake.replies.push(
    () =>
      messagesStream([
        {
          type: "message_start",
          message: { usage: { input_tokens: 10, output_tokens: 1 } },
        },
        {
          type: "content_block_start",
          index: 0,
          content_block: {
            type: "server_tool_use",
            id: "srv_1",
            name: "web_search",
            input: {},
          },
        },
        { type: "content_block_stop", index: 0 },
        {
          type: "message_delta",
          delta: { stop_reason: "pause_turn" },
          usage: {
            output_tokens: 5,
            server_tool_use: { web_search_requests: 1 },
          },
        },
        { type: "message_stop" },
      ]),
    () =>
      messagesStream([
        {
          type: "message_start",
          message: { usage: { input_tokens: 20, output_tokens: 1 } },
        },
        {
          type: "content_block_start",
          index: 0,
          content_block: { type: "text", text: "" },
        },
        {
          type: "content_block_delta",
          index: 0,
          delta: { type: "text_delta", text: "찾았어요" },
        },
        { type: "content_block_stop", index: 0 },
        {
          type: "message_delta",
          delta: { stop_reason: "end_turn" },
          usage: { output_tokens: 7 },
        },
        { type: "message_stop" },
      ]),
  );
  const run = await send(fake);
  assert.equal(fake.requests.length, 2);
  // The paused message goes back as the last one, with no user turn after it.
  assert.equal((fake.requests[1]!.messages as Row[]).at(-1)!.role, "assistant");
  assert.deepEqual(run.events.map((e) => e.event), ["text", "usage"]);
  assert.equal(run.events.at(-1)!.data.outcome, "ok");
  assert.equal(run.events.at(-1)!.data.web_search_requests, 1);
});

/** The searches the request's web search tool may make, or null when it is sent none. */
const searches = (request: Row) => {
  const tool = (request.tools as Row[]).find((one) =>
    one.type === "openrouter:web_search"
  );
  return tool === undefined ? null : (tool.parameters as Row).max_uses;
};

Deno.test("web search is sent only after the model opened it, for the rest of that reply, against a reply that never does", async () => {
  const fake = seed();
  fake.configuration.web_search = true;
  fake.replies.push(
    calls_("list_decks", {}),
    calls_("open_web_search", { reason: "user_asked" }),
    says("찾았어요."),
    says("다음 답이에요."),
  );
  await send(fake);
  await send(fake);
  assert.deepEqual(fake.requests.map(searches), [null, null, 3, null]);
  const offered = (request: Row) =>
    (request.tools as Row[]).some((tool) => tool.name === "open_web_search");
  assert.ok(fake.requests.every(offered));

  const off = seed();
  off.replies.push(
    calls_("open_web_search", { reason: "user_asked" }),
    says("없어요."),
  );
  await send(off);
  assert.ok(!off.requests.some(offered), "a plan with no search has no tool");
  assert.match(answered(off.requests[1]!), /no tool named/);
  assert.deepEqual(off.requests.map(searches), [null, null]);
});

Deno.test("a turn's searches are shared by its calls, the search tool dropped once they are spent", async () => {
  const fake = seed();
  fake.configuration = {
    ...fake.configuration,
    web_search: true,
    max_searches: 3,
  };
  const searched = (requests: number, name = "list_decks") => () =>
    responsesStream([
      completed([functionCall(name, { reason: "user_asked" })], {
        ...usage,
        server_tool_use_details: { web_search_requests: requests },
      }),
    ]);
  fake.replies.push(
    searched(0, "open_web_search"),
    searched(2),
    searched(1),
    searched(0, "open_web_search"),
    says("끝"),
  );
  await send(fake);
  assert.deepEqual(fake.requests.map(searches), [null, 3, 1, null, null]);
  assert.match(answered(fake.requests[4]!), /searches are spent/);
});

/**
 * A reply that streams some text and holds until [gate] opens, then completes; its call's signal
 * aborting breaks the stream off, as a real fetch's body does.
 */
function held(gate: Promise<void>) {
  return (_body: Row, signal: AbortSignal) => {
    const encoder = new TextEncoder();
    const event = (value: Row) =>
      encoder.encode(
        `event: ${value.type}\ndata: ${JSON.stringify(value)}\n\n`,
      );
    return new Response(
      new ReadableStream<Uint8Array>({
        async start(controller) {
          controller.enqueue(
            event({ type: "response.output_text.delta", delta: "잠시만요" }),
          );
          const aborted = new Promise<"aborted">((resolve) =>
            signal.addEventListener("abort", () => resolve("aborted"), {
              once: true,
            })
          );
          const first = await Promise.race([
            gate.then(() => "open" as const),
            aborted,
          ]);
          if (first === "aborted") {
            controller.error(signal.reason);
            return;
          }
          controller.enqueue(event(completed([message("잠시만요")])));
          controller.close();
        },
      }),
      { headers: { "Content-Type": "text/event-stream" } },
    );
  };
}

/** Resolves once [condition] holds, failing after a second of event-loop turns. */
async function until(condition: () => boolean) {
  for (let turn = 0; turn < 1000; turn++) {
    if (condition()) return;
    await new Promise((resolve) => setTimeout(resolve, 1));
  }
  throw new Error("the condition never held");
}

Deno.test("a client that goes away ends the turn as cancelled and is charged the usage its stream reports after it went, against one that stays", async () => {
  const gone = seed();
  let open = () => {};
  gone.replies.push(held(new Promise((resolve) => open = resolve)));
  const logs: LogEntry[] = [];
  const response = await handlerOf(gone, logs)(
    new Request("http://localhost/assistant", {
      method: "POST",
      headers: { Authorization: "Bearer ada-token" },
      body: JSON.stringify(ask("안녕")),
    }),
  );
  assert.ok(response.body !== null);
  const reader = response.body.getReader();
  const first = await reader.read();
  assert.match(new TextDecoder().decode(first.value), /event: text/);
  await reader.cancel();
  open();
  await until(() => logs.length > 0);
  assert.equal(gone.finished.length, 1);
  assert.equal(gone.finished[0]!.outcome, "cancelled");
  assert.equal(gone.finished[0]!.model_calls, 1);
  // The OpenRouter stream reports its usage only at its end, after the client went: it is read
  // there and charged.
  assert.equal(gone.finished[0]!.input_tokens, 100);
  assert.equal(gone.finished[0]!.output_tokens, 20);
  assert.equal(logs[0]!.outcome, "cancelled");
  assert.equal(logs[0]!.outcome_recorded, true);

  const stays = seed();
  stays.replies.push(held(Promise.resolve()));
  const run = await send(stays);
  assert.deepEqual(run.events.map((e) => e.event), ["text", "usage"]);
  assert.equal(stays.finished[0]!.outcome, "ok");
});

Deno.test("the turn stops at its time limit, against a call made just inside it", async () => {
  const late = seed();
  late.replies.push(calls_("list_decks", {}), says("끝"));
  // The clock reads the limit once the first call was made.
  const run = await send(late, {
    now: () => late.requests.length === 0 ? 0 : TURN_LIMIT_MS,
  });
  assert.equal(late.requests.length, 1);
  assert.equal(run.events.at(-1)!.data.outcome, "time_limit");
  assert.equal(run.events.at(-1)!.data.model_calls, 1);
  assert.equal(late.finished[0]!.outcome, "time_limit");

  const inside = seed();
  inside.replies.push(calls_("list_decks", {}), says("끝"));
  const control = await send(inside, {
    now: () => inside.requests.length === 0 ? 0 : TURN_LIMIT_MS - 1,
  });
  assert.equal(inside.requests.length, 2);
  assert.equal(control.events.at(-1)!.data.outcome, "ok");
});

Deno.test("a call the turn's time runs out on ends as time_limit, against one that fails in time", async () => {
  const run = async (outOfTime: boolean) => {
    const fake = seed();
    const timer = new AbortController();
    let called = false;
    fake.replies.push((body, signal) => {
      called = true;
      setTimeout(() =>
        timer.abort(new DOMException("timed out", "TimeoutError"))
      );
      return held(new Promise(() => {}))(body, signal);
    });
    const done = await send(fake, {
      now: () => outOfTime && called ? TURN_LIMIT_MS : 0,
      timeout: () => timer.signal,
    });
    return { done, fake };
  };
  const late = await run(true);
  assert.deepEqual(late.done.events.map((e) => e.event), ["text", "usage"]);
  assert.equal(late.done.events.at(-1)!.data.outcome, "time_limit");
  assert.equal(late.fake.finished[0]!.outcome, "time_limit");

  const failed = await run(false);
  assert.deepEqual(failed.done.events.map((e) => e.event), [
    "text",
    "error",
    "usage",
  ]);
  assert.equal(failed.done.events.at(-1)!.data.outcome, "model_error");
});

Deno.test("a reply cut at the output limit ends as cut with an error event, against one that completes", async () => {
  const fake = seed();
  fake.replies.push(() =>
    responsesStream([
      { type: "response.output_text.delta", delta: "카드를 만들" },
      {
        type: "response.incomplete",
        response: {
          status: "incomplete",
          incomplete_details: { reason: "max_output_tokens" },
          output: [message("카드를 만들")],
          usage,
        },
      },
    ])
  );
  const run = await send(fake);
  assert.deepEqual(run.events.map((e) => e.event), ["text", "error", "usage"]);
  assert.deepEqual(run.events[1]!.data, { error: "cut" });
  assert.equal(run.events.at(-1)!.data.outcome, "cut");
  assert.equal(fake.finished[0]!.outcome, "cut");

  const whole = seed();
  whole.replies.push(says("카드를 만들었어요"));
  const control = await send(whole);
  assert.equal(control.events.at(-1)!.data.outcome, "ok");
});

Deno.test("a programming error surfaces unrecorded, against a network error ending as model_error", async () => {
  const broken = seed();
  broken.replies.push(() => {
    throw new RangeError("a defect in the function");
  });
  await assert.rejects(send(broken), RangeError);
  assert.deepEqual(broken.finished, []);

  const offline = seed();
  offline.replies.push(() => {
    throw new TypeError("error sending request");
  });
  const control = await send(offline);
  assert.equal(control.events.at(-1)!.data.outcome, "model_error");
  assert.equal(offline.finished[0]!.outcome, "model_error");
});

Deno.test("a request the adapter fails to build surfaces unrecorded, not as model_error, against fetch failing", async () => {
  const body = ADAPTERS.openrouter.body;
  let built = 0;
  Object.defineProperty(ADAPTERS.openrouter, "body", {
    value: () => {
      built++;
      throw new TypeError("a defect in the adapter");
    },
  });
  const broken = seed();
  broken.replies.push(says("네"));
  try {
    await assert.rejects(send(broken), TypeError);
  } finally {
    Object.defineProperty(ADAPTERS.openrouter, "body", { value: body });
  }
  assert.equal(built, 1);
  assert.equal(broken.replies.length, 1);
  assert.deepEqual(broken.finished, []);

  const offline = seed();
  offline.replies.push(() => {
    throw new TypeError("error sending request");
  });
  const control = await send(offline);
  assert.equal(control.events.at(-1)!.data.outcome, "model_error");
});

Deno.test("a body over 512 KiB is refused uncounted, against one at the cap", async () => {
  const padded = (bytes: number) => {
    const bare = JSON.stringify({ ...ask("안녕"), pad: "" });
    return {
      ...ask("안녕"),
      pad: "x".repeat(bytes - new TextEncoder().encode(bare).length),
    };
  };
  const over = seed();
  const run = await send(over, { body: padded(MAX_BODY_BYTES + 1) });
  assert.equal(run.status, 413);
  assert.deepEqual(run.json, { error: "too_large" });
  assert.equal(over.begun, 0);

  const at = seed();
  at.replies.push(says("네"));
  assert.equal((await send(at, { body: padded(MAX_BODY_BYTES) })).status, 200);
});

Deno.test("more than 40 turns, or a turn over 4,000 characters, is refused, against the limits", async () => {
  const turns = (n: number, text = "네") =>
    Array.from({ length: n }, (_, i) => ({
      role: (n - 1 - i) % 2 === 0 ? "user" : "assistant",
      text,
    }));
  const fake = seed();
  const many = await send(fake, { body: { messages: turns(MAX_TURNS + 1) } });
  assert.equal(many.status, 400);
  const long = await send(fake, {
    body: { messages: turns(1, "가".repeat(MAX_TURN_TEXT + 1)) },
  });
  assert.equal(long.status, 400);
  assert.equal(fake.begun, 0);

  const control = seed();
  control.replies.push(says("네"), says("네"));
  assert.equal(
    (await send(control, { body: { messages: turns(MAX_TURNS) } })).status,
    200,
  );
  assert.equal(
    (await send(control, {
      body: { messages: turns(1, "가".repeat(MAX_TURN_TEXT)) },
    })).status,
    200,
  );
});

Deno.test("what an assistant turn showed is told in the user turn after it as the app's notes, never as the assistant's words", async () => {
  const told = async (reply: Row) => {
    const fake = seed();
    fake.replies.push(says("네"));
    const run = await send(fake, {
      body: {
        messages: [
          { role: "user", text: "영단어 카드 만들어 줘" },
          { role: "assistant", ...reply },
          { role: "user", text: "더 해 줘" },
        ],
      },
    });
    assert.equal(run.status, 200);
    return input(fake.requests[0]!).map((m) => [
      String(m.role),
      String(m.content),
    ]);
  };
  const choice = { prompt: "어떤 걸로 할까요?", options: ["뜻", "예문"] };
  const spoke = await told({
    text: "만들었어요.",
    proposals: [PROPOSAL],
    choice,
  });
  assert.deepEqual(spoke.map(([role]) => role), ["user", "assistant", "user"]);
  assert.equal(spoke[1]![1], "만들었어요.");
  const last = spoke[2]![1]!;
  assert.match(last, /^<app_notes>\n[\s\S]+\n<\/app_notes>\n\n더 해 줘$/);
  assert.ok(last.includes("어떤 걸로 할까요? (뜻 / 예문)"));
  // Every card whole, numbered through the draft.
  assert.ok(last.includes(`1. ${JSON.stringify(card("dog", "개"))}`));
  assert.ok(
    last.includes(`3. ${JSON.stringify(card("I run", "나는 달린다"))}`),
  );

  // A turn of a draft alone said nothing, so it is no turn, and its draft is told all the same.
  const silent = await told({ text: "", proposals: [PROPOSAL] });
  assert.equal(silent.length, 1);
  assert.ok(silent[0]![1]!.includes(`proposal ${PROPOSAL.id}`));
  assert.ok(silent[0]![1]!.endsWith("더 해 줘"));
});

Deno.test("a draft shown again is described where it was last shown alone", async () => {
  const fake = seed();
  fake.replies.push(says("네"));
  const later = {
    ...PROPOSAL,
    groups: [PROPOSAL.groups[0]!],
  };
  await send(fake, {
    body: {
      messages: [
        { role: "user", text: "만들어 줘" },
        { role: "assistant", text: "만들었어요.", proposals: [PROPOSAL] },
        { role: "user", text: "문장은 빼 줘" },
        { role: "assistant", text: "뺐어요.", proposals: [later] },
        { role: "user", text: "좋아요" },
      ],
    },
  });
  const turns = input(fake.requests[0]!).map((m) => String(m.content));
  assert.match(turns[2]!, /a later version follows/);
  assert.ok(!turns[2]!.includes("dog"));
  assert.ok(turns[4]!.includes("dog"));
  assert.ok(!turns.join().includes("I run"));
});

Deno.test("the largest drafts the server shows are described shorter to fit, the latest first, never refused", async () => {
  const id = (kind: string, n: number) =>
    `00000000-0000-7000-8000-${kind}${String(n).padStart(11, "0")}`;
  // 100 cards, the most a proposal holds, of long fronts and backs.
  const big = (n: number): Proposal => ({
    id: id("f", n),
    kind: "cards",
    deck: { id: null, name: "노".repeat(500) },
    groups: Array.from({ length: 20 }, (_, g) => ({
      id: id("a", n * 100 + g),
      title: "가".repeat(60),
      format: "text",
      cards: Array.from({ length: 5 }, (_, c) => ({
        id: id("c", n * 1000 + g * 10 + c),
        card: card("f".repeat(200), "b".repeat(100)),
      })),
    })),
  });
  const told = async (count: number) => {
    const fake = seed();
    fake.replies.push(says("네"));
    const run = await send(fake, {
      body: {
        messages: [
          { role: "user", text: "카드 만들어 줘" },
          {
            role: "assistant",
            text: "만들었어요.",
            proposals: Array.from({ length: count }, (_, n) => big(n)),
          },
          { role: "user", text: "좋아요" },
        ],
      },
    });
    assert.equal(run.status, 200);
    const notes = String(input(fake.requests[0]!)[2]!.content);
    return Array.from({ length: count }, (_, n) => {
      const at = notes.indexOf(`proposal ${big(n).id}`);
      assert.notEqual(at, -1, `proposal ${n} is named`);
      const text = notes.slice(at).split("\n\n")[0]!;
      return text.includes("b".repeat(100))
        ? "whole"
        : text.includes("f".repeat(80))
        ? "fronts"
        : "counted";
    });
  };
  assert.ok(MAX_DESCRIBED >= 40_000, "setup: one draft of these fits whole");
  assert.deepEqual(await told(1), ["whole"]);
  assert.deepEqual(await told(3), ["counted", "counted", "whole"]);
});

Deno.test("a history with a question no tool sends is refused uncounted", async () => {
  const fake = seed();
  const refused = await send(fake, {
    body: {
      messages: [
        { role: "user", text: "카드 만들어 줘" },
        {
          role: "assistant",
          text: "",
          choice: { prompt: "어".repeat(201), options: ["네", "아니요"] },
        },
        { role: "user", text: "좋아요" },
      ],
    },
  });
  assert.equal(refused.status, 400);
  assert.equal(fake.begun, 0);
});

Deno.test("Anthropic's web fetches share the turn's searches with its web searches", async () => {
  const fake = seed();
  fake.configuration = {
    ...fake.configuration,
    provider: "anthropic",
    model: "claude-haiku-5-5",
    web_search: true,
    max_searches: 3,
  };
  fake.replies.push(
    () =>
      messagesStream([
        {
          type: "message_start",
          message: { usage: { input_tokens: 10, output_tokens: 1 } },
        },
        {
          type: "content_block_start",
          index: 0,
          content_block: {
            type: "tool_use",
            id: "toolu_1",
            name: "open_web_search",
            input: {},
          },
        },
        {
          type: "content_block_delta",
          index: 0,
          delta: {
            type: "input_json_delta",
            partial_json: '{"reason":"user_asked"}',
          },
        },
        { type: "content_block_stop", index: 0 },
        {
          type: "message_delta",
          delta: { stop_reason: "tool_use" },
          usage: {
            output_tokens: 5,
            server_tool_use: { web_search_requests: 1, web_fetch_requests: 1 },
          },
        },
        { type: "message_stop" },
      ]),
    () =>
      messagesStream([
        {
          type: "message_start",
          message: { usage: { input_tokens: 20, output_tokens: 1 } },
        },
        {
          type: "message_delta",
          delta: { stop_reason: "end_turn" },
          usage: { output_tokens: 2 },
        },
        { type: "message_stop" },
      ]),
  );
  await send(fake);
  const uses = (request: Row) =>
    (request.tools as Row[]).filter((tool) =>
      tool.name === "web_search" || tool.name === "web_fetch"
    ).map((tool) => tool.max_uses);
  assert.deepEqual(uses(fake.requests[0]!), []);
  assert.deepEqual(uses(fake.requests[1]!), [1, 1]);
});

Deno.test("the longest reply resent as history is shortened to its head and tail, never refused, against a user turn over the cap", async () => {
  // A whole turn's output at the call limit, four characters a token.
  const longest = "H" +
    "x".repeat(MAX_MODEL_CALLS * MAX_OUTPUT_TOKENS * 4 - 2) +
    "T";
  const fake = seed();
  fake.replies.push(says("네"));
  const run = await send(fake, {
    body: {
      messages: [
        { role: "user", text: "길게 설명해 줘" },
        { role: "assistant", text: longest },
        { role: "user", text: "고마워요" },
      ],
    },
  });
  assert.equal(run.status, 200);
  const turn = String(input(fake.requests[0]!)[1]!.content);
  assert.ok([...turn].length <= MAX_TURN_TEXT);
  assert.ok(turn.startsWith("Hxxx"), "the head is kept");
  assert.ok(turn.endsWith("xxxT"), "the tail is kept");
  assert.match(turn, /\[… \d+ characters left out …\]/);

  const user = seed();
  const refused = await send(user, {
    body: { messages: [{ role: "user", text: "x".repeat(MAX_TURN_TEXT + 1) }] },
  });
  assert.equal(refused.status, 400);
  assert.equal(user.begun, 0);
});

Deno.test("a call that fails is charged the tokens its provider reported before it failed", async () => {
  const fake = seed();
  fake.configuration = {
    ...fake.configuration,
    provider: "anthropic",
    model: "claude-haiku-5-5",
  };
  fake.replies.push(() =>
    messagesStream([
      {
        type: "message_start",
        message: { usage: { input_tokens: 500, output_tokens: 1 } },
      },
      { type: "error", error: { type: "overloaded_error" } },
    ])
  );
  const run = await send(fake);
  assert.equal(run.events.at(-1)!.data.outcome, "model_error");
  assert.equal(fake.finished[0]!.input_tokens, 500);
  assert.equal(fake.finished[0]!.output_tokens, 1);
  assert.equal(run.events.at(-1)!.data.tokens_used, 501);
});

/** An admin's draft request to the settings route, as the user of [token]. */
function draftRequest(fake: Fake, body: unknown, token = "ada-token") {
  return send(fake, {
    path: "/assistant/settings/configuration",
    token,
    body,
  });
}

const DRAFT = {
  plan: "pro",
  provider: "openrouter",
  model: "anthropic/claude-sonnet-5.5",
  prompt_version_id: 9,
  web_search: true,
  max_searches: 2,
  reasoning_effort: "low",
};

Deno.test("an admin's draft is saved after its check call answers, with every setting", async () => {
  const fake = seed();
  fake.replies.push(says("네"));
  const run = await draftRequest(fake, DRAFT);
  assert.equal(run.status, 200);
  assert.deepEqual(run.json, { saved: true, configuration_id: 99 });
  assert.deepEqual(fake.saved, [{
    admin_id: ADA,
    plan: "pro",
    provider: "openrouter",
    model: "anthropic/claude-sonnet-5.5",
    prompt_version_id: 9,
    web_search: true,
    max_searches: 2,
    reasoning_effort: "low",
  }]);
  // The check call is the draft's own: its model, effort and web search.
  const check = fake.requests[0]!;
  assert.equal(check.model, "anthropic/claude-sonnet-5.5");
  assert.deepEqual(check.reasoning, { effort: "low" });
  assert.ok(
    (check.tools as Row[]).some((tool) =>
      tool.type === "openrouter:web_search"
    ),
  );
  assert.equal(run.logs[0]!.route, "settings");
  assert.equal(run.logs[0]!.outcome, "saved");
});

Deno.test("a draft's reading model is checked by a call of its own and saved beside the conversation's, against a draft that names none", async () => {
  const fake = seed();
  const reading = {
    provider: "openrouter",
    model: "google/reader",
    reasoning_effort: "none",
  };
  fake.replies.push(says("네"), says("네"));
  const run = await draftRequest(fake, { ...DRAFT, reading });
  assert.equal(run.status, 200);
  assert.deepEqual(
    fake.requests.map((request) => [
      request.model,
      (request.tools as Row[]).length > 0,
    ]),
    [["anthropic/claude-sonnet-5.5", true], ["google/reader", false]],
  );
  assert.equal(fake.saved[0]!.model, "anthropic/claude-sonnet-5.5");
  assert.equal(fake.saved[0]!.reading_provider, "openrouter");
  assert.equal(fake.saved[0]!.reading_model, "google/reader");
  assert.equal(fake.saved[0]!.reading_effort, "none");

  fake.replies.push(says("네"));
  assert.equal((await draftRequest(fake, DRAFT)).status, 200);
  assert.ok(!("reading_model" in fake.saved[1]!), "it is kept as it was");
});

Deno.test("a draft whose reading model is malformed, cannot run at its effort or fails its check call saves nothing", async () => {
  const cases: [unknown, (() => Response)[], string][] = [
    ["google/reader", [], "bad_request"],
    [{ provider: "openrouter", model: "google/reader" }, [], "bad_request"],
    [
      {
        provider: "anthropic",
        model: "claude-opus-5-5",
        reasoning_effort: "none",
      },
      [],
      "effort_unsupported",
    ],
    [
      {
        provider: "openrouter",
        model: "google/gone",
        reasoning_effort: "none",
      },
      [says("네"), () => Response.json({}, { status: 404 })],
      "model_not_found",
    ],
  ];
  for (const [reading, replies, error] of cases) {
    const fake = seed();
    fake.replies.push(...replies);
    const run = await draftRequest(fake, { ...DRAFT, reading });
    assert.deepEqual(run.json, { error });
    assert.equal(fake.requests.length, replies.length);
    assert.deepEqual(fake.saved, []);
  }
});

Deno.test("a draft from a user who is not an admin is refused before any call, against an admin's", async () => {
  const fake = seed();
  const run = await draftRequest(fake, DRAFT, "grace-token");
  assert.equal(run.status, 403);
  assert.deepEqual(run.json, { error: "forbidden" });
  assert.equal(fake.requests.length, 0);
  assert.deepEqual(fake.saved, []);

  const unsigned = await draftRequest(fake, DRAFT, null as unknown as string);
  assert.equal(unsigned.status, 401);

  fake.replies.push(says("네"));
  assert.equal((await draftRequest(fake, DRAFT)).status, 200);
});

Deno.test("a draft of an invalid body is refused before any call, against a valid one", async () => {
  const fake = seed();
  for (
    const body of [
      { ...DRAFT, plan: "gold" },
      { ...DRAFT, provider: "acme" },
      { ...DRAFT, model: "no-vendor" },
      { ...DRAFT, web_search: "yes" },
      { ...DRAFT, max_searches: 11 },
      { ...DRAFT, max_searches: 0 },
      { ...DRAFT, reasoning_effort: "max" },
      { ...DRAFT, prompt_version_id: 0 },
      { ...DRAFT, reasoning_effort: undefined },
      [],
    ]
  ) {
    const run = await draftRequest(fake, body);
    assert.equal(run.status, 400, JSON.stringify(body));
    assert.deepEqual(run.json, { error: "bad_request" });
  }
  assert.equal(fake.requests.length, 0);
  assert.deepEqual(fake.saved, []);

  // Without a prompt version the draft keeps the one it had.
  fake.replies.push(says("네"));
  const kept = await draftRequest(fake, {
    ...DRAFT,
    prompt_version_id: undefined,
  });
  assert.equal(kept.status, 200);
  assert.ok(!("prompt_version_id" in fake.saved[0]!));
});

Deno.test("a draft whose check call fails saves nothing and names why, against one that answers", async () => {
  const failing = async (reply: () => Response) => {
    const fake = seed();
    fake.replies.push(reply);
    const run = await draftRequest(fake, DRAFT);
    assert.deepEqual(fake.saved, []);
    return { status: run.status, json: run.json };
  };
  assert.deepEqual(
    await failing(() => Response.json({}, { status: 401 })),
    { status: 422, json: { error: "key_refused" } },
  );
  assert.deepEqual(
    await failing(() =>
      Response.json({ error: { message: "No such model" } }, { status: 400 })
    ),
    { status: 422, json: { error: "model_not_found" } },
  );
  assert.deepEqual(
    await failing(() =>
      Response.json({
        error: { message: "No endpoints found matching your data policy." },
      }, { status: 404 })
    ),
    { status: 422, json: { error: "no_provider_for_terms" } },
  );
  assert.deepEqual(
    await failing(() => Response.json({}, { status: 500 })),
    { status: 422, json: { error: "call_failed" } },
  );
  assert.deepEqual(
    await failing(() =>
      responsesStream([{ type: "response.failed", response: {} }])
    ),
    { status: 422, json: { error: "call_failed" } },
  );
  assert.deepEqual(
    await failing(() => {
      throw new TypeError("error sending request");
    }),
    { status: 422, json: { error: "call_failed" } },
  );

  const keyless = seed();
  keyless.keyed = false;
  const run = await draftRequest(keyless, DRAFT);
  assert.equal(run.status, 409);
  assert.deepEqual(run.json, { error: "no_key" });
  assert.equal(keyless.requests.length, 0);

  const answers = seed();
  answers.replies.push(says("네"));
  assert.equal((await draftRequest(answers, DRAFT)).status, 200);
  assert.equal(answers.saved.length, 1);
});

Deno.test("a draft of a model that cannot run at its effort is refused as effort_unsupported before any call, against one that can", async () => {
  const opus = {
    ...DRAFT,
    provider: "anthropic",
    model: "claude-opus-5-5",
    web_search: false,
  };
  const fake = seed();
  const run = await draftRequest(fake, { ...opus, reasoning_effort: "none" });
  assert.equal(run.status, 400);
  assert.deepEqual(run.json, { error: "effort_unsupported" });
  assert.equal(fake.requests.length, 0);
  assert.deepEqual(fake.saved, []);

  fake.replies.push(() =>
    messagesStream([
      {
        type: "message_start",
        message: { usage: { input_tokens: 10, output_tokens: 1 } },
      },
      { type: "message_delta", delta: { stop_reason: "end_turn" }, usage: {} },
      { type: "message_stop" },
    ])
  );
  const control = await draftRequest(fake, {
    ...opus,
    reasoning_effort: "low",
  });
  assert.equal(control.status, 200);
  assert.equal(fake.saved.length, 1);
});

Deno.test("a call that breaks off before its provider reported usage is charged its request's input as an estimate", async () => {
  const fake = seed();
  // An OpenRouter stream that breaks off after its first text, before `response.completed`.
  fake.replies.push(() =>
    new Response(
      new ReadableStream<Uint8Array>({
        pull(controller) {
          controller.enqueue(new TextEncoder().encode(
            `event: response.output_text.delta\ndata: ${
              JSON.stringify({
                type: "response.output_text.delta",
                delta: "잠시",
              })
            }\n\n`,
          ));
          controller.error(new TypeError("connection reset"));
        },
      }),
      { headers: { "Content-Type": "text/event-stream" } },
    )
  );
  const run = await send(fake);
  assert.equal(run.events.at(-1)!.data.outcome, "model_error");
  const sent = new TextEncoder().encode(JSON.stringify(fake.requests[0]!))
    .length;
  assert.ok(sent > 0);
  assert.equal(
    fake.finished[0]!.input_tokens,
    Math.ceil(sent / BYTES_PER_TOKEN),
  );
  assert.equal(fake.finished[0]!.output_tokens, 0);

  // A call whose provider refused it outright is charged nothing.
  const refused = seed();
  refused.replies.push(() => Response.json({}, { status: 500 }));
  await send(refused);
  assert.equal(refused.finished[0]!.input_tokens, 0);
});

Deno.test("a history of the longest replies at every turn is never refused for its size, against a body over what it may hold", async () => {
  // Every turn but the last a longest reply of three-byte characters, as the server streams it.
  const reply = "가".repeat(MAX_REPLY_TEXT);
  const messages = [
    { role: "user", text: "시작" },
    ...Array.from({ length: MAX_TURNS - 2 }, () => ({
      role: "assistant",
      text: reply,
    })),
    { role: "user", text: "고마워요" },
  ];
  const fake = seed();
  fake.replies.push(says("네"));
  const run = await send(fake, { body: { messages } });
  assert.ok(
    new TextEncoder().encode(JSON.stringify({ messages })).length >
      MAX_BODY_BYTES,
    "setup: the history is over what a request may hold before it is shortened",
  );
  assert.equal(run.status, 200);
  const turns = input(fake.requests[0]!);
  assert.equal(turns.length, MAX_TURNS);
  assert.ok(
    turns.every((turn) => [...String(turn.content)].length <= MAX_TURN_TEXT),
  );

  const over = seed();
  const refused = await send(over, {
    body: {
      messages: [{ role: "user", text: "네" }],
      pad: "x".repeat(MAX_REQUEST_BYTES),
    },
  });
  assert.equal(refused.status, 413);
  assert.equal(over.begun, 0);
});

// Photo jobs (ADR 0198).

const photoOf = (n: number) => `e0000000-0000-7000-8000-0000000000${10 + n}`;

/** Starts a job of [user]'s over [photos] in the fake, as `start_assistant_job` would. */
function jobOf(
  fake: Fake,
  user: string,
  photos: readonly string[],
  instructions = "1단원만",
): string {
  for (const photo of photos) fake.uploaded.add(`${user}/${photo}`);
  const id = `f0000000-0000-7000-8000-0000000000${10 + fake.jobs.size}`;
  jobRpc(fake, "start_assistant_job", {
    user_id: user,
    job_id: id,
    photo_ids: photos,
    instructions,
  });
  assert.equal(fake.jobs.get(id)?.status, "running", "setup: the job runs");
  return id;
}

/** A reading of whichever photo the request names, as `# photo <n>`. */
const reads = (body: Row) => {
  const n = JSON.stringify(body.input).match(/This is photo (\d+)/)?.[1];
  return says(`# photo ${n}`)();
};

/** Runs the worker route as the function asks for it, and waits for its work. */
async function runWorker(
  fake: Fake,
  options: {
    token?: string;
    now?: () => number;
    timeout?: (ms: number) => AbortSignal;
  } = {},
) {
  const run = await send(fake, {
    path: "/assistant/jobs/work",
    token: options.token ?? "service-role-key",
    body: {},
    now: options.now,
    timeout: options.timeout,
  });
  await Promise.all(fake.tasks.splice(0));
  return run;
}

Deno.test("a message with photos starts their job before any model call, with the user's words as its instructions, and ends with the job sent, against a message with none", async () => {
  const fake = seed();
  const photos = [photoOf(1), photoOf(2)];
  for (const photo of photos) fake.uploaded.add(`${ADA}/${photo}`);
  const run = await send(fake, {
    body: {
      messages: [{
        role: "user",
        text: "1단원만, 표는 표로",
        photos: photos.map((photo) => photo.toUpperCase()),
      }],
    },
  });
  assert.equal(run.status, 200);
  const [id, job] = [...fake.jobs.entries()][0]!;
  assert.equal(job.user, ADA);
  assert.equal(job.instructions, "1단원만, 표는 표로");
  assert.deepEqual(job.photos.map((photo) => photo.photo_id), photos);
  assert.equal(fake.kicks, 1, "the worker is asked for");
  assert.equal(fake.requests.length, 0, "no model is called");
  assert.deepEqual(run.events.map((e) => e.event), ["job", "usage"]);
  assert.deepEqual(run.events[0]!.data, { id, photos: 2, status: "running" });
  assert.equal(run.events[1]!.data.outcome, "ok");
  assert.equal(fake.finished[0]!.model_calls, 0);
  assert.equal(fake.finished[0]!.input_tokens, 0);

  const none = seed();
  none.replies.push(says("사진을 보내 주세요."));
  const without = await send(none);
  assert.equal(none.jobs.size, 0);
  assert.equal(none.kicks, 0);
  assert.ok(!without.events.some((e) => e.event === "job"));
});

/** The conversation after a job over one photo started, up to [later], the user's next words. */
const afterJob = (job: string, later = "사진 읽기가 끝났어요.") => ({
  messages: [
    { role: "user", text: "외울 카드로", photos: [photoOf(1)] },
    { role: "assistant", text: "", job: { id: job, photos: 1 } },
    { role: "user", text: later },
  ],
});

Deno.test("what a done job read is in the next message's call, beside what the user asked with the photos, and starts no job again", async () => {
  const fake = seed();
  const id = jobOf(fake, ADA, [photoOf(1), photoOf(2)]);
  const job = fake.jobs.get(id)!;
  Object.assign(job.photos[0]!, {
    status: "read",
    cut: false,
    reading: "# 소수의 뜻",
  });
  job.photos[1]!.status = "failed";
  job.status = "done";
  fake.replies.push(says("만들게요."));
  await send(fake, { body: afterJob(id) });
  assert.equal(fake.jobs.size, 1);
  const turns = input(fake.requests[0]!);
  assert.equal(turns.length, 1, "the job's turn said nothing");
  const text = String(turns[0]!.content);
  assert.ok(text.includes("외울 카드로"));
  assert.ok(text.includes("Photo 1:\n# 소수의 뜻"));
  assert.match(text, /Not read: photo 2 \(failed\)/);
  assert.ok(text.endsWith("사진 읽기가 끝났어요."));
});

Deno.test("only the latest job's readings are sent, a page of them, and one still running or no longer kept is said so", async () => {
  const told = async (
    change: (job: FakeJob) => void,
    kept = true,
  ) => {
    const fake = seed();
    const id = jobOf(fake, ADA, [photoOf(1), photoOf(2)]);
    change(fake.jobs.get(id)!);
    if (!kept) fake.jobs.clear();
    const earlier = GRACE_DECK;
    fake.replies.push(says("네"));
    await send(fake, {
      body: {
        messages: [
          { role: "user", text: "이거", photos: [photoOf(3)] },
          { role: "assistant", text: "", job: { id: earlier, photos: 1 } },
          { role: "user", text: "이것도", photos: [photoOf(1), photoOf(2)] },
          { role: "assistant", text: "", job: { id, photos: 2 } },
          { role: "user", text: "어때?" },
        ],
      },
    });
    const text = String(input(fake.requests[0]!)[0]!.content);
    assert.ok(text.includes(`Photo job ${earlier} read 1 photos earlier`));
    return text;
  };
  const long = await told((job) => {
    for (const photo of job.photos) {
      photo.status = "read";
      photo.cut = photo.position === 1;
      photo.reading = `${photo.position}`.repeat(READ_PAGE - 10);
    }
    job.status = "done";
  });
  assert.ok(long.includes("Photo 1, read only in part:\n111"));
  assert.ok(!long.includes("222"));
  assert.match(long, /Photos 2 to 2 are .* call read_photo_job with from 2/);
  assert.match(await told(() => {}), /still reading: 2 of 2 photos are left/);
  assert.match(await told(() => {}, false), /no longer kept/);
});

/** A chat over a done job of [readings], one a photo, up to [later]'s turns after the job is done. */
async function toldAfter(readings: readonly string[], later: readonly Row[]) {
  const fake = seed();
  const photos = readings.map((_, index) => photoOf(index + 1));
  const id = jobOf(fake, ADA, photos);
  const job = fake.jobs.get(id)!;
  for (const [index, reading] of readings.entries()) {
    Object.assign(job.photos[index]!, { status: "read", cut: false, reading });
  }
  job.status = "done";
  fake.replies.push(says("네"));
  await send(fake, {
    body: {
      messages: [
        { role: "user", text: "카드로", photos },
        { role: "assistant", text: "", job: { id, photos: photos.length } },
        { role: "user", text: "사진 읽기가 끝났어요." },
        ...later,
      ],
    },
  });
  return String(input(fake.requests[0]!).at(-1)!.content);
}

const ASKED = {
  role: "assistant",
  text: "",
  choice: { prompt: "무엇부터 할까요?", options: ["별표 친 것", "전부"] },
};

Deno.test("the readings are whole in the first reply to them and cut to a shorter page after it, the rest named", async () => {
  const readings = ["가", "나", "다"].map((letter) =>
    letter.repeat(LATER_PAGE / 2)
  );
  const first = await toldAfter(readings, []);
  assert.ok(readings.every((reading) => first.includes(reading)));
  assert.ok(!first.includes("read_photo_job"));
  const after = await toldAfter(readings, [
    ASKED,
    { role: "user", text: "전부" },
  ]);
  assert.ok(after.includes(readings[1]!) && !after.includes(readings[2]!));
  assert.match(after, /Photos 3 to 3 are read too .* with from 3\./);
});

Deno.test("a place that could not be read is the model's to tell in its first reply, and named as told after it", async () => {
  const reading =
    "# 조선\n- 태조\n\n## Not read for sure\n- 오른쪽 위 손글씨: 훈구와 사림";
  const first = await toldAfter(["# 고려", reading], []);
  assert.match(
    first,
    /the user does not know it yet[^]*\n- photo 2: 오른쪽 위/,
  );
  assert.ok(!first.includes("Not read for sure"));
  const after = await toldAfter(["# 고려", reading], [
    ASKED,
    { role: "user", text: "전부" },
  ]);
  assert.match(after, /do not say it again[^]*\n- photo 2: 오른쪽 위/);
  assert.doesNotMatch(
    await toldAfter(["# 고려", "# 조선\n\n## Not read for sure\nnone."], []),
    /not be read for sure/i,
  );
});

Deno.test("an answer to the question about the photos is told to be of a sample, against one in the user's own words, a draft shown and no question", async () => {
  const picked = await toldAfter(["# 조선"], [
    ASKED,
    { role: "user", text: "전부" },
  ]);
  assert.match(picked, /picked an option[^]*3 to 5 cards in all/);
  const own = await toldAfter(["# 조선"], [
    ASKED,
    { role: "user", text: "세종만 다 해 줘" },
  ]);
  assert.match(own, /own words[^]*make exactly that/);
  const drafts = (count: number) =>
    toldAfter(["# 조선"], [
      ASKED,
      { role: "user", text: "전부" },
      ...Array.from({ length: count }, (_, index) => [
        {
          role: "assistant",
          text: "어때요?",
          proposals: [{
            ...PROPOSAL,
            id: `${PROPOSAL.id.slice(0, -1)}${index}`,
          }],
        },
        { role: "user", text: "나머지도" },
      ]).flat(),
    ]);
  assert.match(await drafts(1), /are a sample[^]*every fact/);
  for (const text of [await drafts(2), await toldAfter(["# 조선"], [])]) {
    assert.doesNotMatch(text, /sample/);
  }
});

Deno.test("a question that leaves out what could not be read is asked again once, and the sentence on it is said before the question", async () => {
  const ask = (unread?: string) =>
    calls_("ask_choice", {
      prompt: "무엇부터 할까요?",
      options: ["별표 친 것", "전부"],
      ...(unread !== undefined && { unread }),
    });
  const play = async (reading: string, ...replies: Fake["replies"]) => {
    const fake = seed();
    const id = jobOf(fake, ADA, [photoOf(1)]);
    const job = fake.jobs.get(id)!;
    Object.assign(job.photos[0]!, { status: "read", cut: false, reading });
    job.status = "done";
    fake.replies.push(...replies);
    const { events } = await send(fake, { body: afterJob(id) });
    return {
      requests: fake.requests.length,
      events: events.filter((e) => e.event !== "usage")
        .map((e) => [e.event, e.data.delta ?? e.data.prompt]),
    };
  };
  const unsure = "# 조선\n\n## Not read for sure\n- 오른쪽 위: 훈구와 사림";
  const said = "오른쪽 위 훈구와 사림 필기는 읽지 못했어요.";
  const question = ["choice", "무엇부터 할까요?"];
  const told = { requests: 2, events: [["text", said], question] };
  assert.deepEqual(await play(unsure, ask(), ask(said)), told);
  assert.deepEqual(await play(unsure, ask(said)), { ...told, requests: 1 });
  assert.deepEqual(
    await play(unsure, ask(), ask()),
    { requests: 2, events: [question] },
    "a model that never says it still asks",
  );
  assert.deepEqual(
    await play("# 조선", ask(said)),
    { requests: 1, events: [question] },
    "nothing was unread",
  );
});

Deno.test("a draft with a card like an earlier one's is held back until the model says which repeat, and shown without them, against one of other cards", async () => {
  const others = [
    card("섬진강의 상류에 놓인 댐은?", "옥정호를 만든 댐"),
    card("영산강 하구의 도시는?", "목포"),
  ];
  const rivers = {
    ...PROPOSAL,
    groups: [{
      ...PROPOSAL.groups[0]!,
      cards: [
        card("한강이 흘러드는 바다와 길이는?", "황해, 494km"),
        ...others,
      ].map((one, index) => ({
        id: `00000000-0000-7000-8000-0000000000d${index}`,
        card: one,
      })),
    }],
  };
  const more = (...cards: Row[]) =>
    calls_("propose_deck", {
      name: "강",
      groups: [{ title: "나머지", format: "text", cards }],
    });
  const again = card("한강이 흘러드는 바다는?", "황해");
  const fresh = card("낙동강이 시작되는 산은?", "함백산");
  const play = async (...replies: Fake["replies"]) => {
    const fake = seed();
    fake.replies.push(...replies);
    const run = await send(fake, {
      body: {
        messages: [
          { role: "user", text: "강 카드 만들어 줘" },
          { role: "assistant", text: "만들었어요.", proposals: [rivers] },
          { role: "user", text: "나머지도" },
        ],
      },
    });
    const shown = run.events.filter((e) => e.event === "proposal")
      .map((e) =>
        (e.data as unknown as Proposal).groups.flatMap((group) =>
          group.cards.map((one) => one.card)
        )
      );
    return { fake, shown };
  };
  /** The model's answer to the draft held back: [remove] of it. */
  const removes = (remove: number[]) => (request: Row) => {
    const id = answered(request).match(/proposal_id (\S+)/)?.[1];
    return calls_("revise_cards", { proposal_id: id, remove })();
  };
  const cut = await play(more(again, fresh), removes([1]), says("더했어요."));
  assert.match(answered(cut.fake.requests[1]!), /Not shown yet[^]*\n1\. 한강/);
  assert.deepEqual(cut.shown, [[fresh]]);
  const kept = await play(more(again, fresh), removes([]), says("더했어요."));
  assert.deepEqual(kept.shown, [[again, fresh]]);
  const all = await play(more(again), removes([1]), says("다 했어요."));
  assert.deepEqual(all.shown, []);
  const left = await play(more(again, fresh), says("더했어요."));
  assert.deepEqual(left.shown, [[again, fresh]], "shown though not revised");
  const misnamed = await play(
    more(again, fresh),
    calls_("revise_cards", { proposal_id: rivers.id, remove: [1] }),
    says("더했어요."),
  );
  assert.deepEqual(misnamed.shown, [[fresh]], "answered by another's id");
  const anew = await play(
    more(again, fresh),
    more(again, fresh),
    says("더했어요."),
  );
  assert.deepEqual(anew.shown, [[again, fresh]], "proposed anew, shown once");
  const changed = card("한강이 흘러드는 바다와 길이는?", "황해, 약 494km");
  const instead = await play(
    more(changed),
    calls_("revise_cards", {
      proposal_id: rivers.id,
      cards: [{ number: 1, card: changed }],
    }),
    says("고쳤어요."),
  );
  assert.deepEqual(
    instead.shown,
    [[changed, ...others]],
    "the earlier draft changed",
  );
  const beside = await play(more(again), more(fresh), says("더했어요."));
  assert.deepEqual(beside.shown, [[fresh], [again]], "another draft is not it");
  const other = await play(more(fresh), says("더했어요."));
  assert.deepEqual(other.shown, [[fresh]]);
  assert.equal(other.fake.requests.length, 2, "nothing asked of it");
});

Deno.test("a control token a reply ends with is left out, however it is cut, against one inside the reply and a sign that is none", async () => {
  const shown = async (...deltas: string[]) => {
    const fake = seed();
    fake.replies.push(says(...deltas));
    const run = await send(fake, {
      body: { messages: [{ role: "user", text: "안녕" }] },
    });
    return run.events.filter((e) => e.event === "text")
      .map((e) => e.data.delta).join("");
  };
  assert.equal(await shown("만들었어요. <|end|>"), "만들었어요.");
  assert.equal(
    await shown("만들었어요.", " <", "|en", "d|", ">\n"),
    "만들었어요.",
  );
  assert.equal(
    await shown("<|end|>", "는 글의 끝이에요."),
    "<|end|>는 글의 끝이에요.",
  );
  assert.equal(await shown("3 < 5 ", "<"), "3 < 5 <");
});

Deno.test("a card that may repeat is shown beside the earlier one of its own name, against one made alike of another", async () => {
  const king = (name: string, year: number) =>
    card(
      `${name} 왕은 언제 왕위에 올라 어떤 변화를 일으켰나요?`,
      `${year}년에 왕위에 올라 항구를 열었어요.`,
    );
  const group = PROPOSAL.groups[0]!;
  const kings = {
    ...PROPOSAL,
    groups: [{
      ...group,
      cards: [
        king("나루", 295),
        card(
          "보람 왕은 언제 즉위해 어떤 변화를 일으켰나요?",
          "761년에 즉위해 항구를 열었어요.",
        ),
        king("가온", 434),
      ]
        .map((one, index) => ({
          id: `01920000-0000-7000-8000-00000000090${index}`,
          card: one,
        })),
    }],
  };
  const fake = seed();
  fake.replies.push(
    calls_("propose_deck", {
      name: "왕",
      groups: [{
        title: "왕",
        format: "text",
        cards: [king("보람", 761)],
      }],
    }),
    says("더했어요."),
  );
  await send(fake, {
    body: {
      messages: [
        { role: "user", text: "왕 카드 만들어 줘" },
        { role: "assistant", text: "만들었어요.", proposals: [kings] },
        { role: "user", text: "더" },
      ],
    },
  });
  assert.match(answered(fake.requests[1]!), /already shown: 보람 왕은/);
});

Deno.test("photos whose job is refused are said to the model with the reason, and read with a later message, against photos that start one", async () => {
  const first = {
    role: "user",
    text: "읽어 줘",
    photos: [photoOf(3)],
  };
  const reasons: [string, (fake: Fake) => void, RegExp][] = [
    ["busy", (fake) => jobOf(fake, ADA, [photoOf(1)]), /still being read/],
    ["not uploaded", (fake) => fake.uploaded.clear(), /attach them again/],
  ];
  for (const [name, spoil, reason] of reasons) {
    const fake = seed();
    fake.uploaded.add(`${ADA}/${photoOf(3)}`);
    spoil(fake);
    const before = fake.jobs.size;
    fake.replies.push(says("잠시만요."));
    const run = await send(fake, { body: { messages: [first] } });
    assert.equal(fake.jobs.size, before, name);
    assert.ok(!run.events.some((e) => e.event === "job"), name);
    assert.match(String(input(fake.requests[0]!)[0]!.content), reason, name);
  }

  const later = seed();
  later.uploaded.add(`${ADA}/${photoOf(3)}`);
  const run = await send(later, {
    body: {
      messages: [
        first,
        { role: "assistant", text: "잠시만요." },
        { role: "user", text: "이제 해 줘" },
      ],
    },
  });
  assert.ok(run.events.some((e) => e.event === "job"));
  assert.equal([...later.jobs.values()][0]!.instructions, "읽어 줘");
});

Deno.test("photos that are gone are said to be so until 말랑이 has replied, against ones that wait for another job", async () => {
  const told = async (reply: string, spoil: (fake: Fake) => void) => {
    const fake = seed();
    spoil(fake);
    fake.replies.push(says("네"));
    await send(fake, {
      body: {
        messages: [
          { role: "user", text: "읽어 줘", photos: [photoOf(3)] },
          { role: "assistant", text: reply },
          { role: "user", text: "그럼 사과 카드 만들어 줘" },
        ],
      },
    });
    return String(input(fake.requests[0]!)[0]!.content);
  };
  const gone = await told("다시 붙여 주세요.", () => {});
  assert.match(gone, /attached 1 photos\. They were not read\.\n/);
  // A reply that failed before any text said nothing.
  assert.match(await told("", () => {}), /attach them again/);
  const busy = await told("잠시만요.", (fake) => {
    jobOf(fake, ADA, [photoOf(1)]);
  });
  assert.match(busy, /still being read/);
});

Deno.test("photos of a day whose tokens ran out meanwhile are not read, and the model is told why", async () => {
  const fake = seed();
  fake.uploaded.add(`${ADA}/${photoOf(3)}`);
  const fetchOf = fakeFetch(fake);
  const logs: LogEntry[] = [];
  fake.replies.push(says("내일 다시 해요."));
  // The message starts under the budget, and a read of another job spends the rest meanwhile.
  const handler = handlerOf(fake, logs, {
    fetch: (url, init) => {
      if (String(url).endsWith("/start_assistant_job")) fake.charged = 200_000;
      return fetchOf(url, init);
    },
  });
  const response = await handler(
    new Request("http://localhost/assistant", {
      method: "POST",
      headers: { Authorization: "Bearer ada-token" },
      body: JSON.stringify({
        messages: [{ role: "user", text: "읽어 줘", photos: [photoOf(3)] }],
      }),
    }),
  );
  await response.text();
  assert.equal(fake.jobs.size, 0);
  assert.match(
    String(input(fake.requests[0]!)[0]!.content),
    /tokens for today are spent/,
  );
});

Deno.test("a turn's photos are 1 to 50 distinct ids, and are the user's alone", async () => {
  const many = Array.from(
    { length: 51 },
    (_, n) => `e0000000-0000-7000-8000-${String(n).padStart(12, "0")}`,
  );
  const turn = (photos: unknown) => ({
    messages: [{ role: "user", text: "읽어 줘", photos }],
  });
  for (const photos of [many, [photoOf(1), photoOf(1)], ["page.jpg"], []]) {
    const fake = seed();
    assert.equal((await send(fake, { body: turn(photos) })).status, 400);
    assert.equal(fake.begun, 0);
  }
  const fifty = seed();
  for (const photo of many.slice(0, 50)) fifty.uploaded.add(`${ADA}/${photo}`);
  assert.equal(
    (await send(fifty, { body: turn(many.slice(0, 50)) })).status,
    200,
  );
  assert.equal([...fifty.jobs.values()][0]!.photos.length, 50);

  const misplaced = seed();
  assert.equal(
    (await send(misplaced, {
      body: {
        messages: [
          { role: "assistant", text: "네", photos: [photoOf(1)] },
          { role: "user", text: "읽어 줘" },
        ],
      },
    })).status,
    400,
  );
});

Deno.test("the worker reads each queued photo with one call of the job's model, records and charges its reading, and deletes the photos once the job is done", async () => {
  const fake = seed();
  const photos = [photoOf(1), photoOf(2)];
  const id = jobOf(fake, ADA, photos);
  fake.replies.push(reads, reads);
  const run = await runWorker(fake);
  assert.equal(run.status, 202);
  const job = fake.jobs.get(id)!;
  assert.equal(job.status, "done");
  assert.deepEqual(job.photos.map((photo) => [photo.status, photo.reading]), [
    ["read", "# photo 1"],
    ["read", "# photo 2"],
  ]);
  assert.equal(fake.requests.length, 2, "one call a photo");
  for (const request of fake.requests) {
    assert.equal(request.model, fake.configuration.model);
    assert.equal(request.instructions, `${READING_PROMPT}\n\n${LYING_RULE}`);
    assert.deepEqual(request.tools, []);
    const [image, text] = input(request)[0]!.content as Row[];
    const n = String(text!.text).match(/This is photo (\d+)/)![1];
    assert.equal(
      image!.image_url,
      `${SUPABASE_URL}/storage/v1/object/sign/assistant-photos/${ADA}/${
        photos[Number(n) - 1]
      }?token=t`,
    );
    assert.match(String(text!.text), /1단원만/);
  }
  assert.equal(fake.charged, 240, "each read is charged what it used");
  assert.deepEqual(
    [...fake.deleted].sort(),
    photos.map((p) => `${ADA}/${p}`).sort(),
  );
  assert.equal(fake.kicks, 0, "an emptied queue asks for no further work");
  const steps = run.logs.filter((entry) =>
    entry.route === "work" && entry.user_id !== null
  );
  assert.deepEqual(
    steps.map((entry) => [entry.outcome, entry.outcome_recorded]),
    [["ok", true], ["ok", true]],
  );

  const refused = seed();
  jobOf(refused, ADA, [photoOf(1)]);
  const user = await runWorker(refused, { token: "ada-token" });
  assert.equal(user.status, 401);
  assert.equal(refused.requests.length, 0, "a user's token runs no work");
});

/** Reads one photo with the model answering [answers] in turn; the reading, the requests and the log. */
async function readOf(answers: string[], photo: Uint8Array = JPEG) {
  const fake = seed();
  fake.photo = photo;
  const id = jobOf(fake, ADA, [photoOf(1)]);
  fake.replies.push(...answers.map((answer) => says(answer)));
  const run = await runWorker(fake);
  assert.equal(fake.replies.length, 0, "setup: every answer was asked for");
  const sent = fake.requests.map((request) =>
    String((input(request)[0]!.content as Row[])[0]!.image_url)
  );
  return {
    reading: fake.jobs.get(id)!.photos[0]!.reading,
    /** What each call was shown: the photo as sent, or the orientation its one Exif segment names. */
    shown: sent.map((address) => {
      if (!address.startsWith("data:")) return "as sent";
      const [, tiff, more] = atob(address.split(",")[1]!).split("Exif\0\0");
      return more === undefined ? tiff!.charCodeAt(8 + 2 + 9) : "two";
    }),
    plain: fake.requests.at(-1)!.instructions === READING_PROMPT,
    charged: fake.charged,
    calls: run.logs.find((entry) => entry.user_id !== null)!.model_calls,
  };
}

Deno.test("a photo read as lying on its side is read again turned, each answer added to the turn before, against one upright or unsure read once", async () => {
  for (
    const said of [
      "Top edge: top\n\n",
      "**Top edge:** unsure\n",
      "The lines read from left to right.\n\nTop edge: top\n\n",
      "",
    ]
  ) {
    const once = await readOf([`${said}# 1단원`]);
    assert.equal(once.reading, "# 1단원");
    assert.deepEqual(once.shown, ["as sent"]);
  }
  const right = await readOf(["Top edge: right", "Top edge: top\n# 1단원"]);
  assert.equal(right.reading, "# 1단원");
  assert.deepEqual(right.shown, ["as sent", 8]);
  const explained = await readOf([
    "The title runs down the right side.\n\nTop edge: right",
    "# 1단원\n\nTop edge: top",
  ]);
  assert.equal(explained.reading, "# 1단원");
  assert.deepEqual(explained.shown, ["as sent", 8]);
  const last = await readOf(["# 조선\n\nTop edge: top"]);
  assert.equal(last.reading, "# 조선", "Korean letters are no marks");
  assert.equal(right.calls, 2);
  assert.equal(right.charged, 240, "both calls are charged");
  // A page whose top points left, first taken for right: turned that way it stands on its head.
  const left = await readOf([
    "Top edge: right",
    "Top edge: bottom",
    "Top edge: top\n# 1단원",
  ]);
  assert.equal(left.reading, "# 1단원");
  assert.deepEqual(left.shown, ["as sent", 8, 6]);
  const head = await readOf(["Top edge: bottom", "Top edge: top\n# 1단원"]);
  assert.deepEqual(head.shown, ["as sent", 3]);
});

Deno.test("a photo with Exif of its own is turned from how that shows it, its Exif replaced", async () => {
  const said = ["Top edge: right", "Top edge: top\n# 1단원"];
  const app = await readOf(said, APP_JPEG);
  assert.equal(app.reading, "# 1단원");
  assert.deepEqual(app.shown, ["as sent", 8]);
  const set = turned(APP_JPEG, 1)!;
  assert.deepEqual(
    set.slice(-600),
    APP_JPEG.slice(-600),
    "the image data stays as it was",
  );
  assert.deepEqual(turned(set, 3), turned(APP_JPEG, 0));
  // An orientation of 3 shows it on its head: a quarter more is 6.
  assert.deepEqual(
    (await readOf(said, turned(APP_JPEG, 2)!)).shown,
    ["as sent", 6],
  );
});

const WEBP = await Deno.readFile("supabase/fixtures/picture/upright.webp");

Deno.test("a photo that never reads as upright once turned, or cannot be turned, is read as it was sent", async () => {
  const mirrored = turned(JPEG, 0)!;
  mirrored[2 + 4 + 6 + 8 + 2 + 9] = 2;
  const cases: [string, string[], Uint8Array, unknown[]][] = [
    ["never upright", ["right", "right", "right"], JPEG, ["as sent", 8, 3]],
    ["back where it began", ["right", "left"], JPEG, ["as sent", 8]],
    ["unsure once turned", ["right", "unsure"], JPEG, ["as sent", 8]],
    ["no JPEG", ["right"], WEBP, ["as sent"]],
    ["mirrored by its Exif", ["right"], mirrored, ["as sent"]],
  ];
  for (const [name, said, photo, shown] of cases) {
    const read = await readOf(
      [...said.map((edge) => `Top edge: ${edge}`), "# 1단원"],
      photo,
    );
    assert.equal(read.reading, "# 1단원", name);
    assert.deepEqual(read.shown, [...shown, "as sent"], name);
    assert.ok(read.plain, `${name}: the last call does not ask how it lies`);
  }
});

/** The app's photo with a made-up remark after its end, which no viewer draws. */
const REMARKED = Uint8Array.from([
  ...APP_JPEG,
  ...new TextEncoder().encode("a made-up remark"),
]);
const COPY_OF_1 = `pixels/${ADA}/${photoOf(1)}`;

/** The image a request holds or, as the provider would fetch it then, has the address of. */
function imageOf(
  fake: Fake,
  body: Row,
): { address: string; bytes: Uint8Array } {
  const address = String(
    (input(body)[0]!.content as Row[])[0]!.image_url,
  );
  const [, data] = address.split(";base64,");
  if (data !== undefined) {
    return {
      address,
      bytes: Uint8Array.from(atob(data), (c) => c.charCodeAt(0)),
    };
  }
  const name = new URL(address).pathname.split("/assistant-photos/")[1]!;
  assert.ok(fake.uploaded.has(name) || fake.copies.has(name));
  return { address, bytes: fake.copies.get(name) ?? fake.photo! };
}

/** Whether [bytes] holds [text]. */
const holds = (bytes: Uint8Array, text: string) =>
  new TextDecoder("latin1").decode(bytes).includes(text);

Deno.test("a provider is given a photo's pixels, colours and orientation alone, turned or not: from the upload's own address when it holds nothing else, and otherwise from a copy that is gone afterwards, the upload never written", async () => {
  const pixels = pixelsOnly(REMARKED, "image/jpeg")!;
  for (const text of ["Camera", "a made-up remark"]) {
    assert.ok(holds(REMARKED, text), "setup: the upload holds more");
  }
  for (const photo of [REMARKED, pixels]) {
    const fake = seed();
    fake.photo = photo;
    const before = photo.slice();
    jobOf(fake, ADA, [photoOf(1), photoOf(2)]);
    // One photo is asked for turned, twice, and then as it lies.
    fake.queue[1]!.visible = false;
    const given: { address: string; bytes: Uint8Array }[] = [];
    for (const said of ["right", "right", "right", "none"]) {
      fake.replies.push((body) => {
        given.push(imageOf(fake, body));
        return says(`Top edge: ${said}\n# 1단원`)();
      });
    }
    await runWorker(fake);
    assert.equal(given.length, 4);
    const own = photo === pixels;
    const from = `${SUPABASE_URL}/storage/v1/object/sign/assistant-photos/${
      own ? `${ADA}/${photoOf(1)}` : COPY_OF_1
    }?token=t`;
    assert.deepEqual(
      given.map(({ address }) => address.startsWith("data:") || address),
      [from, true, true, from],
    );
    assert.deepEqual(given[0]!.bytes, pixels);
    assert.deepEqual(given[1]!.bytes, turned(pixels, 1));
    assert.deepEqual(given[2]!.bytes, turned(pixels, 2));
    assert.deepEqual(given[3]!.bytes, pixels);
    assert.equal(fake.copied, own ? 0 : 1);
    assert.equal(fake.copies.size, 0, "the copy is gone");
    assert.ok(
      fake.uploaded.has(`${ADA}/${photoOf(1)}`),
      "the upload stays while its job runs",
    );
    assert.deepEqual(photo, before);
  }
});

Deno.test("a photo is turned from its pixels, colours and orientation alone, also when its owner has put another file in the upload's place since the first call", async () => {
  const fake = seed();
  fake.photo = JPEG;
  jobOf(fake, ADA, [photoOf(1)]);
  let given: Uint8Array | null = null;
  fake.replies.push(() => {
    fake.photo = REMARKED;
    return says("Top edge: right")();
  }, (body) => {
    given = imageOf(fake, body).bytes;
    return says("Top edge: top\n# 1단원")();
  });
  await runWorker(fake);
  assert.deepEqual(given, turned(pixelsOnly(REMARKED, "image/jpeg")!, 1));
});

Deno.test("a copy is gone after a read that failed and made anew for the next, and after one Storage kept while saying it did not", async () => {
  const fake = seed();
  fake.photo = REMARKED;
  jobOf(fake, ADA, [photoOf(1)]);
  const seen: number[] = [];
  const fails = (reply: () => Response) => () => {
    seen.push(fake.copies.size);
    return reply();
  };
  fake.replies.push(
    fails(() => {
      throw new TypeError("the network is down");
    }),
    fails(() => Response.json({}, { status: 429 })),
    fails(() => responsesStream([])),
  );
  for (let run = 0; run < 3; run++) {
    await runWorker(fake);
    assert.equal(fake.copies.size, 0, `after run ${run}`);
  }
  assert.deepEqual(seen, [1, 1, 1], "each read had a copy");
  assert.equal(fake.copied, 3);

  for (const down of ["refused", "stored"] as const) {
    const broken = seed();
    broken.photo = REMARKED;
    broken.copyDown = down;
    jobOf(broken, ADA, [photoOf(1)]);
    await runWorker(broken);
    assert.equal(broken.copied > 0, down === "stored", "setup");
    assert.equal(broken.requests.length, 0, "nothing goes to the provider");
    assert.ok(broken.steps.length > 0);
    assert.ok(broken.steps.every((step) => step.outcome === "not_sent"));
    assert.equal(broken.copies.size, 0, down);
  }
});

Deno.test("a photo whose parts cannot be told apart is unreadable and one Storage does not give is not sent, with no call", async () => {
  for (
    const [photo, outcome] of [
      [REMARKED.subarray(0, 40), "unreadable"],
      [new Uint8Array(20), "unreadable"],
      [null, "not_sent"],
    ] as const
  ) {
    const fake = seed();
    fake.photo = photo;
    const id = jobOf(fake, ADA, [photoOf(1)]);
    await runWorker(fake);
    assert.equal(fake.requests.length, 0);
    assert.equal(fake.copied, 0);
    assert.equal(fake.steps[0]!.outcome, outcome);
    assert.equal(fake.charged, 0);
    if (outcome === "unreadable") {
      assert.equal(fake.jobs.get(id)!.photos[0]!.status, "failed");
    }
  }
});

Deno.test("a copy a killed worker or a refused deletion left goes with its job's photos, when the job is read or cancelled", async () => {
  const refused = seed();
  refused.photo = REMARKED;
  const id = jobOf(refused, ADA, [photoOf(1)]);
  refused.replies.push(reads);
  refused.storageDown = true;
  const run = await runWorker(refused);
  assert.equal(refused.jobs.get(id)!.photos[0]!.status, "read");
  assert.deepEqual([...refused.copies.keys()], [COPY_OF_1], "setup");
  assert.ok(run.logs.some((entry) => entry.outcome === "unavailable"));
  refused.storageDown = false;
  await runWorker(refused);
  assert.equal(refused.copies.size, 0);

  const cancelled = seed();
  const running = jobOf(cancelled, ADA, [photoOf(1)]);
  cancelled.copies.set(COPY_OF_1, JPEG);
  await send(cancelled, {
    path: `/assistant/jobs/${running}/cancel`,
    body: {},
  });
  assert.equal(cancelled.jobs.get(running)!.status, "cancelled");
  assert.equal(cancelled.copies.size, 0);
});

/**
 * The work's whole time once [fake]'s first step is recorded, so the worker takes no more, or once
 * its lanes have waited so often that none will be.
 */
const overOnceRead = (fake: Fake) =>
  fake.steps[0]?.outcome || fake.waited.length > 1_000 ? WORK_LIMIT_MS : 0;

Deno.test("photos read at once are prepared one after another, and one left with too little of its step's time to be read is not sent, uncharged, against one with just enough", async () => {
  const fake = seed();
  jobOf(fake, ADA, [photoOf(1), photoOf(2), photoOf(3)]);
  let held = 0;
  let most = 0;
  Object.defineProperty(fake, "photo", {
    get: () => {
      most = Math.max(most, ++held);
      return REMARKED;
    },
  });
  const store = fake.copies.set.bind(fake.copies);
  fake.copies.set = (name, bytes) => {
    held--;
    return store(name, bytes);
  };
  fake.replies.push(reads, reads, reads);
  await runWorker(fake);
  assert.equal(fake.copied, 3, "setup: every photo was copied");
  assert.equal(most, 1);

  const room = STEP_LIMIT_MS - MIN_READ_MS;
  for (
    const [took, outcome] of [
      [room, "ok"],
      [room + 1, "not_sent"],
    ] as const
  ) {
    for (const photo of [JPEG, REMARKED]) {
      const slow = seed();
      jobOf(slow, ADA, [photoOf(1)]);
      let clock = 0;
      Object.defineProperty(slow, "photo", {
        get: () => {
          clock += took;
          return photo;
        },
      });
      const read = outcome === "ok";
      if (read) slow.replies.push(reads);
      await runWorker(slow, { now: () => clock + overOnceRead(slow) });
      assert.deepEqual(slow.steps.map((step) => step.outcome), [outcome]);
      assert.equal(slow.requests.length, read ? 1 : 0);
      assert.equal(slow.charged, read ? 120 : 0);
      assert.equal(slow.copies.size, 0);
    }
  }
});

Deno.test("a photo whose turn comes with too little of its step's time left is not asked of Storage", async () => {
  const fake = seed();
  jobOf(fake, ADA, [photoOf(1), photoOf(2)]);
  let clock = 0;
  let given = 0;
  Object.defineProperty(fake, "photo", {
    get: () => {
      given++;
      clock += STEP_LIMIT_MS - MIN_READ_MS + 1;
      return JPEG;
    },
  });
  await runWorker(fake, { now: () => clock + overOnceRead(fake) });
  assert.deepEqual(
    fake.steps.map((step) => step.outcome),
    ["not_sent", "not_sent"],
  );
  assert.equal(given, 1);
});

Deno.test("a photo with too little of its step's time left once its bytes are had to be turned is not sent again, charged its first call alone", async () => {
  const fake = seed();
  jobOf(fake, ADA, [photoOf(1)]);
  let clock = 0;
  fake.replies.push(() => {
    Object.defineProperty(fake, "photo", {
      get: () => {
        clock += STEP_LIMIT_MS - MIN_READ_MS + 1;
        return JPEG;
      },
    });
    return says("Top edge: right")();
  });
  await runWorker(fake, { now: () => clock + overOnceRead(fake) });
  assert.equal(fake.requests.length, 1);
  assert.equal(fake.steps[0]!.outcome, "not_sent");
  assert.equal(fake.charged, 120);
});

/** An answer that never comes: it fails once [signal] aborts, as `fetch` does. */
const never = (signal: AbortSignal) =>
  new Promise<Response>((_, fail) => {
    const abort = () => fail(signal.reason);
    if (signal.aborted) abort();
    else signal.addEventListener("abort", abort);
  });

/** An answer whose body never comes, and breaks off once [signal] aborts. */
const bodiless = (signal: AbortSignal) =>
  Promise.resolve(
    new Response(
      new ReadableStream({
        start: (body) =>
          signal.addEventListener("abort", () => body.error(signal.reason)),
      }),
    ),
  );

/** [ms] of the function's as so many of 1,000: a time limit that runs out within a test. */
const soon = (ms: number) => AbortSignal.timeout(Math.ceil(ms / 1000));

Deno.test("a Storage that never answers holds up no other photo: its step is recorded, and the photo of another user after it is read", async () => {
  const hangs: [string, Fake["storage"], string][] = [
    [
      "storing and deleting the copy",
      (method, path, signal) =>
        (method === "POST" && path.includes("/object/assistant-photos/")) ||
          method === "DELETE"
          ? never(signal)
          : null,
      "not_sent",
    ],
    [
      "deleting the copy once read",
      (method, _, signal) => method === "DELETE" ? never(signal) : null,
      "ok",
    ],
    [
      "the body of the signed address",
      (method, path, signal) =>
        method === "POST" && path.includes("/object/sign/")
          ? bodiless(signal)
          : null,
      "not_sent",
    ],
    [
      "the body of the photo",
      (method, path, signal) =>
        method === "GET" && path.includes("/object/sign/")
          ? bodiless(signal)
          : null,
      "not_sent",
    ],
  ];
  for (const [name, storage, outcome] of hangs) {
    const fake = seed();
    fake.photo = REMARKED;
    jobOf(fake, ADA, [photoOf(1)]);
    jobOf(fake, GRACE, [photoOf(2)]);
    fake.storage = (method, path, signal, body) =>
      path.includes(ADA) ||
        (method === "DELETE" && String(body.prefixes) === COPY_OF_1)
        ? storage(method, path, signal, body)
        : null;
    fake.replies.push(reads, reads);
    // The queue is read once by each lane.
    let clock = 0;
    const run = runWorker(fake, {
      now: () => clock,
      timeout: soon,
    });
    const stop = setTimeout(() => clock = WORK_LIMIT_MS, 200);
    const late = Promise.withResolvers<false>();
    const stuck = setTimeout(() => late.resolve(false), 3_000);
    const ended = await Promise.race([run.then(() => true), late.promise]);
    clearTimeout(stop);
    clearTimeout(stuck);
    assert.ok(ended, `${name}: the worker ends`);
    assert.equal(fake.steps[0]!.outcome, outcome, name);
    assert.equal(fake.steps[1]!.outcome, "ok", `${name}: Grace's is read`);
  }
});

Deno.test("a photo read records the cache tokens its call read and wrote", async () => {
  const fake = seed();
  jobOf(fake, ADA, [photoOf(1)]);
  fake.replies.push(() =>
    responsesStream([
      completed([message("# photo 1")], {
        ...usage,
        input_tokens_details: { cached_tokens: 64, cache_write_tokens: 12 },
      }),
    ])
  );
  await runWorker(fake);
  assert.deepEqual(
    fake.steps.map((step) => [step.cache_read_tokens, step.cache_write_tokens]),
    [[64, 12]],
  );
});

Deno.test("a photo's read, sent once, asks for no prompt caching, against a message's call to the same model", async () => {
  const fake = seed();
  jobOf(fake, ADA, [photoOf(1)]);
  fake.replies.push(reads);
  await runWorker(fake);
  assert.equal("cache_control" in fake.requests[0]!, false);

  fake.replies.push(says("네."));
  await send(fake);
  assert.deepEqual(fake.requests[1]!.cache_control, { type: "ephemeral" });
});

Deno.test("a read that fails after its request was sent is charged the photo estimate and retried, the photo failed on its third, and a photo Storage lacks fails unread", async () => {
  const fake = seed();
  const id = jobOf(fake, ADA, [photoOf(1)]);
  const down = (): Response => {
    throw new TypeError("the network is down");
  };
  fake.replies.push(down, down, down);
  const job = fake.jobs.get(id)!;
  // Each invocation that runs out of time asks for the next, as the function's chain does.
  for (let run = 0; run < 5 && job.status === "running"; run++) {
    await runWorker(fake);
  }
  assert.deepEqual(
    job.photos.map((photo) => [photo.status, photo.attempts]),
    [["failed", 3]],
  );
  assert.equal(job.status, "done");
  assert.deepEqual(fake.steps.map((step) => step.outcome), [
    "model_error",
    "model_error",
    "model_error",
  ]);
  assert.deepEqual(
    fake.steps.map((step) => step.input_tokens),
    [
      ASSISTANT_PHOTO_ESTIMATE_TOKENS,
      ASSISTANT_PHOTO_ESTIMATE_TOKENS,
      ASSISTANT_PHOTO_ESTIMATE_TOKENS,
    ],
    "each failed read is charged the photo estimate",
  );

  const refused = seed();
  const all = jobOf(refused, ADA, [photoOf(1)]);
  const rejected = () => Response.json({}, { status: 429 });
  refused.replies.push(rejected, rejected, rejected);
  for (
    let run = 0;
    run < 5 && refused.jobs.get(all)!.status === "running";
    run++
  ) {
    await runWorker(refused);
  }
  assert.deepEqual(
    refused.steps.map((step) => [step.outcome, step.input_tokens]),
    [["model_error", 0], ["model_error", 0], ["model_error", 0]],
    "control: a request the provider refused is charged nothing",
  );

  const lacking = seed();
  const gone = jobOf(lacking, ADA, [photoOf(1)]);
  lacking.uploaded.clear();
  await runWorker(lacking);
  assert.equal(
    lacking.requests.length,
    0,
    "no model call for a photo Storage lacks",
  );
  assert.deepEqual(lacking.steps.map((step) => step.outcome), ["unreadable"]);
  assert.equal(lacking.jobs.get(gone)!.photos[0]!.status, "failed");
});

Deno.test("a provider's Retry-After on a 429 or 529 is sent with the step, in seconds or as an HTTP date, against no wait for another status, a missing or a bad header", async () => {
  const asked = async (response: () => Response) => {
    const fake = seed();
    jobOf(fake, ADA, [photoOf(1)]);
    fake.replies.push(response, response, response);
    await runWorker(fake);
    const [step] = fake.steps;
    return [step!.outcome, step!.input_tokens, step!.retry_after_seconds];
  };
  const refuse = (status: number, headers: Record<string, string>) => () =>
    Response.json({}, { status, headers });
  assert.deepEqual(
    await asked(refuse(429, { "retry-after": "45" })),
    ["model_error", 0, 45],
  );
  assert.deepEqual(
    await asked(refuse(529, { "retry-after": "7" })),
    ["model_error", 0, 7],
    "a 529 as well, charged nothing",
  );
  const [, , byDate] = await asked(() =>
    Response.json({}, {
      status: 429,
      headers: { "retry-after": new Date(clock + 90_000).toUTCString() },
    })
  );
  assert.ok(
    typeof byDate === "number" && byDate > 0 && byDate <= 92,
    `an HTTP date is the seconds until it by the worker's clock, got ${byDate}`,
  );
  assert.deepEqual(
    await asked(refuse(429, {})),
    ["model_error", 0, null],
    "control: with no header the step asks for no wait, and the 30 s and 120 s of ADR 0218 hold",
  );
  assert.deepEqual(
    await asked(refuse(429, { "retry-after": "soon" })),
    ["model_error", 0, null],
    "a header that is neither seconds nor a date is not obeyed",
  );
  assert.deepEqual(
    await asked(refuse(503, { "retry-after": "45" })),
    ["model_error", 0, null],
    "another status keeps the schedule",
  );
});

Deno.test("retryAfterSeconds reads seconds and HTTP dates, and nothing else", () => {
  const now = Date.UTC(2026, 10, 9, 12, 0, 0);
  assert.equal(retryAfterSeconds("0", now), 0);
  assert.equal(retryAfterSeconds(" 120 ", now), 120);
  assert.equal(
    retryAfterSeconds("Mon, 09 Nov 2026 12:01:30 GMT", now),
    90,
  );
  assert.equal(
    retryAfterSeconds("Mon, 09 Nov 2026 11:00:00 GMT", now),
    0,
    "a date in the past is no wait",
  );
  for (const bad of [null, "", "soon", "-5", "1.5", "99999999999"]) {
    assert.equal(retryAfterSeconds(bad, now), undefined, String(bad));
  }
});

Deno.test("a read that fails on our side before its request is sent is recorded as not sent and charged nothing, with no call", async () => {
  const keyless = seed();
  jobOf(keyless, ADA, [photoOf(1)]);
  keyless.keyed = false;
  await runWorker(keyless);
  assert.equal(keyless.requests.length, 0, "no call without a key");
  assert.deepEqual(
    keyless.steps.map((step) => [step.outcome, step.input_tokens]),
    [["not_sent", 0]],
    "a missing key",
  );

  const unsigned = seed();
  jobOf(unsigned, ADA, [photoOf(1)]);
  unsigned.signDown = true;
  await runWorker(unsigned);
  assert.equal(unsigned.requests.length, 0, "no call when signing fails");
  assert.deepEqual(
    unsigned.steps.map((step) => [step.outcome, step.input_tokens]),
    [["not_sent", 0]],
    "a signing that failed",
  );
  assert.equal(unsigned.charged, 0);
});

Deno.test("a job the database ended, by the budget or a third failed read, has its photos deleted by the next worker, and a deletion that failed is retried", async () => {
  const fake = seed();
  const photos = [photoOf(1), photoOf(2)];
  const id = jobOf(fake, ADA, photos);
  const job = fake.jobs.get(id)!;
  // What `next_assistant_job_step` does when the day's budget is spent: no worker's code runs.
  for (const photo of job.photos) photo.status = "skipped";
  fake.queue = [];
  job.status = "done";
  fake.storageDown = true;
  const down = await runWorker(fake);
  assert.deepEqual(fake.deleted, [], "setup: Storage refused the deletion");
  assert.equal(job.cleared, false, "a failed deletion is not recorded");
  assert.ok(
    down.logs.some((entry) =>
      entry.route === "work" && entry.outcome === "unavailable"
    ),
    "and reaches a log",
  );

  fake.storageDown = false;
  await runWorker(fake);
  assert.deepEqual(
    [...fake.deleted].sort(),
    photos.map((p) => `${ADA}/${p}`).sort(),
  );
  assert.equal(job.cleared, true);
  fake.deleted.length = 0;
  await runWorker(fake);
  assert.deepEqual(fake.deleted, [], "a cleared job is left alone");

  const running = seed();
  jobOf(running, ADA, [photoOf(1)]);
  running.queue.forEach((message) => message.visible = false);
  await runWorker(running);
  assert.deepEqual(running.deleted, [], "a running job keeps its photos");
});

Deno.test("the worker deletes the uploads older than 24 hours that no job names, and a failed deletion is logged and tried again", async () => {
  const fake = seed();
  const named = photoOf(1);
  const unread = photoOf(2);
  const fresh = photoOf(3);
  jobOf(fake, ADA, [named]);
  fake.queue.forEach((message) => message.visible = false);
  for (const photo of [unread, fresh]) fake.uploaded.add(`${ADA}/${photo}`);
  for (const photo of [named, unread]) fake.aged.add(`${ADA}/${photo}`);
  fake.storageDown = true;
  const down = await runWorker(fake);
  assert.deepEqual(fake.deleted, [], "setup: Storage refused the deletion");
  assert.ok(
    down.logs.some((entry) =>
      entry.route === "work" && entry.outcome === "unavailable"
    ),
    "and it reaches a log",
  );
  fake.storageDown = false;
  await runWorker(fake);
  assert.deepEqual(
    fake.deleted,
    [`${ADA}/${unread}`],
    "only the old upload no job names is deleted, not the one a job names or the fresh one",
  );
  assert.ok(fake.uploaded.has(`${ADA}/${named}`));
  assert.ok(fake.uploaded.has(`${ADA}/${fresh}`));
});

Deno.test("the photo estimate of the worker is the one the sweep charges", async () => {
  const sql = await Deno.readTextFile(
    "supabase/migrations/20261109210000_assistant_photo_charges.sql",
  );
  const held = sql.match(
    /assistant_photo_estimate_tokens\(\) returns integer[\s\S]*?select (\d+);/,
  );
  assert.ok(held, "setup: the migration holds the estimate");
  assert.equal(Number(held[1]), ASSISTANT_PHOTO_ESTIMATE_TOKENS);
});

Deno.test("a lane that fails on Supabase is logged, and the other work goes on", async () => {
  const fake = seed();
  jobOf(fake, ADA, [photoOf(1)]);
  fake.queueDown = true;
  const run = await runWorker(fake);
  assert.equal(run.status, 202);
  const failed = run.logs.filter((entry) =>
    entry.route === "work" && entry.outcome === "unavailable"
  );
  assert.equal(failed.length, 3, "each of the three lanes logs its failure");
  assert.equal(fake.kicks, 0);
});

Deno.test("the worker starts no read its time cannot hold and asks for a fresh invocation", async () => {
  const fake = seed();
  const id = jobOf(fake, ADA, [photoOf(1)]);
  let first = true;
  // The work starts at 0, and every later reading of the clock leaves no room for a read.
  const now = () => {
    if (first) {
      first = false;
      return 0;
    }
    return WORK_LIMIT_MS - STEP_LIMIT_MS + 1;
  };
  await runWorker(fake, { now });
  assert.equal(fake.requests.length, 0);
  assert.equal(fake.jobs.get(id)!.photos[0]!.status, "queued");
  assert.equal(fake.kicks, 1);
});

Deno.test("a job's poll answers each photo's status without its reading, asks for the worker when no read began for 3 minutes, and answers another user's 404", async () => {
  const fake = seed();
  const id = jobOf(fake, ADA, [photoOf(1), photoOf(2)]);
  const job = fake.jobs.get(id)!;
  job.photos[0]!.status = "read";
  job.photos[0]!.reading = "# 1단원";
  const created = Date.parse(job.createdAt);
  const fresh = await send(fake, {
    path: `/assistant/jobs/${id}`,
    method: "GET",
    now: () => created + 1000,
  });
  assert.equal(fresh.status, 200);
  assert.deepEqual(fresh.json, {
    id,
    status: "running",
    photos: [
      { position: 1, photo_id: photoOf(1), status: "read" },
      { position: 2, photo_id: photoOf(2), status: "queued" },
    ],
    read: 1,
    queued: 1,
    failed: 0,
    skipped: 0,
    cancelled: 0,
    created_at: job.createdAt,
    finished_at: null,
  });
  assert.equal(fake.kicks, 0, "a job read recently needs no worker asked for");
  await send(fake, {
    path: `/assistant/jobs/${id}`,
    method: "GET",
    now: () => created + STALE_MS + 1,
  });
  assert.equal(fake.kicks, 1, "a stale job asks for the worker");
  const other = await send(fake, {
    path: `/assistant/jobs/${id}`,
    method: "GET",
    token: "grace-token",
  });
  assert.equal(other.status, 404);
  const posted = await send(fake, { path: `/assistant/jobs/${id}` });
  assert.equal(posted.status, 405);
});

Deno.test("a job's cancel stops its photos not yet read and deletes its photos, and answers another user's 404", async () => {
  const fake = seed();
  const id = jobOf(fake, ADA, [photoOf(1), photoOf(2)]);
  const other = await send(fake, {
    path: `/assistant/jobs/${id}/cancel`,
    token: "grace-token",
    body: {},
  });
  assert.equal(other.status, 404);
  assert.equal(fake.jobs.get(id)!.status, "running");
  const run = await send(fake, {
    path: `/assistant/jobs/${id}/cancel`,
    body: {},
  });
  assert.equal(run.status, 200);
  assert.deepEqual(run.json, { id, status: "cancelled" });
  assert.deepEqual(fake.jobs.get(id)!.photos.map((photo) => photo.status), [
    "cancelled",
    "cancelled",
  ]);
  assert.equal(fake.queue.length, 0);
  assert.deepEqual(fake.deleted, [
    `${ADA}/${photoOf(1)}`,
    `${ADA}/${photoOf(2)}`,
  ]);
});

Deno.test("read_photo_job answers a job's readings a page at a time, and cancel_photo_job cancels one, each refusing a job that is none", async () => {
  const fake = seed();
  const id = jobOf(fake, ADA, [photoOf(1), photoOf(2)]);
  const job = fake.jobs.get(id)!;
  for (const photo of job.photos) {
    photo.status = "read";
    photo.cut = false;
    photo.reading = `${photo.position}`.repeat(READ_PAGE - 10);
  }
  job.status = "done";
  fake.replies.push(
    calls_("read_photo_job", { job_id: id }),
    calls_("read_photo_job", { job_id: id, from: 2 }),
    calls_("read_photo_job", { job_id: GRACE_DECK }),
    says("다 읽었어요."),
  );
  await send(fake);
  const page = (n: number) =>
    JSON.parse(String(input(fake.requests[n]!).at(-1)!.output));
  assert.deepEqual(page(1).readings.map((r: Row) => r.photo), [1]);
  assert.equal(page(1).next_from, 2);
  assert.equal(page(1).read, 2);
  assert.deepEqual(page(2).readings.map((r: Row) => r.photo), [2]);
  assert.equal(page(2).next_from, null);
  assert.match(answered(fake.requests[3]!), /no photo job/i);

  const cancelling = seed();
  const running = jobOf(cancelling, ADA, [photoOf(1)]);
  cancelling.replies.push(
    calls_("cancel_photo_job", { job_id: running }),
    says("멈췄어요."),
  );
  await send(cancelling);
  assert.equal(cancelling.jobs.get(running)!.status, "cancelled");
  assert.deepEqual(cancelling.deleted, [`${ADA}/${photoOf(1)}`]);
});

/** A deck of the study record: [user]'s, with the counts the function answers. */
function studyDeck(user: string, id: string, name: string, answers = 4): Row {
  return {
    user_id: user,
    deck_id: id,
    id,
    name,
    new: 2,
    learning: 3,
    mastered: 1,
    due: 4,
    answers,
    known: answers === 0 ? 0 : 1,
  };
}

/** A card of the study record answered "again" [misses] times, whose front reads [text]. */
function studyCard(user: string, deck: string, n: number, text: string): Row {
  return {
    user_id: user,
    id: `00000000-0000-7000-8000-${String(n).padStart(12, "0")}`,
    deck_id: deck,
    misses: 3,
    answers: 5,
    front: [{
      type: "text",
      v: 2,
      id: `00000000-0000-7000-8000-0000000000${
        String(n % 100).padStart(2, "0")
      }`,
      payload: { front: text, back: "뜻" },
    }],
    back: [],
    template: "free",
    template_version: 2,
  };
}

Deno.test("read_study_record answers the caller's own record with each card as list_cards returns it, and none of another user's", async () => {
  const fake = seed();
  fake.studyDecks.push(
    studyDeck(ADA, ADA_DECK, "영단어"),
    studyDeck(ADA, "00000000-0000-7000-8000-0000000000d2", "빈 노트", 0),
    studyDeck(GRACE, GRACE_DECK, "Grace's"),
  );
  fake.studyMissed.push(
    {
      ...studyCard(ADA, ADA_DECK, 1, "apple"),
      id: fake.cards[0]!.id,
      front: fake.cards[0]!.front,
    },
    studyCard(GRACE, GRACE_DECK, 2, "grace's card"),
  );
  fake.replies.push(
    calls_("search_cards", { query: "apple" }),
    calls_("read_study_record", {}),
    says("정리했어요."),
  );
  await send(fake);
  const listed = JSON.parse(answered(fake.requests[1]!)).cards[0];
  assert.equal(listed.blocks[0].type, "text");
  const record = JSON.parse(answered(fake.requests[2]!));
  assert.deepEqual(
    record.decks.map((deck: Row) => [deck.name, deck.known_percent]),
    [["영단어", 25], ["빈 노트", null]],
  );
  assert.deepEqual(record.decks[0].cards, {
    new: 2,
    learning: 3,
    mastered: 1,
  });
  assert.equal(record.decks[0].due, 4);
  assert.equal(record.most_missed.length, 1);
  assert.deepEqual(record.most_missed[0].blocks, listed.blocks);
  assert.equal(record.most_missed[0].id, listed.id);
  assert.equal(record.most_missed[0].missed, 3);
  assert.ok(!JSON.stringify(record).includes("Grace"));
  assert.deepEqual(fake.studyCalls, [{
    deck_id: null,
    period_days: 30,
    time_zone: "Asia/Seoul",
  }]);

  // Control: the other user, sent the same call, reads her own record and none of Ada's.
  const grace = seed();
  grace.studyDecks.push(...fake.studyDecks);
  grace.studyMissed.push(...fake.studyMissed);
  grace.replies.push(calls_("read_study_record", {}), says("네."));
  await send(grace, { token: "grace-token" });
  const hers = JSON.parse(answered(grace.requests[1]!));
  assert.deepEqual(hers.decks.map((deck: Row) => deck.name), ["Grace's"]);
  assert.equal(hers.most_missed.length, 1);
});

Deno.test("read_study_record asks for one deck and a period, and refuses an id that is none, an unknown deck and a period out of bounds", async () => {
  const fake = seed();
  fake.studyDecks.push(studyDeck(ADA, ADA_DECK, "영단어"));
  fake.replies.push(
    calls_("read_study_record", { deck_id: ADA_DECK, period_days: 7 }),
    calls_("read_study_record", { deck_id: "not-an-id" }),
    calls_("read_study_record", { deck_id: GRACE_DECK }),
    calls_("read_study_record", { period_days: 0 }),
    calls_("read_study_record", { period_days: 366 }),
    calls_("read_study_record", { period_days: 1.5 }),
    says("끝"),
  );
  await send(fake);
  assert.equal(
    JSON.parse(answered(fake.requests[1]!)).decks[0].name,
    "영단어",
  );
  assert.match(answered(fake.requests[2]!), /^deck_id must be a deck's id/);
  assert.match(answered(fake.requests[3]!), /^No deck of the signed-in user/);
  for (const n of [4, 5, 6]) {
    assert.match(answered(fake.requests[n]!), /^period_days is a number/);
  }
  // Only the first and the unknown deck's calls reached the database.
  assert.deepEqual(fake.studyCalls, [
    { deck_id: ADA_DECK, period_days: 7, time_zone: "Asia/Seoul" },
    { deck_id: GRACE_DECK, period_days: 30, time_zone: "Asia/Seoul" },
  ]);
});

Deno.test("read_study_record keeps its answer under a page, cutting the least missed cards and counting them, against a record that fits", async () => {
  const big = seed();
  big.studyDecks.push(studyDeck(ADA, ADA_DECK, "영단어"));
  for (let n = 1; n <= 50; n++) {
    big.studyMissed.push(studyCard(ADA, ADA_DECK, n, `${n} `.repeat(600)));
  }
  big.replies.push(calls_("read_study_record", {}), says("많네요."));
  await send(big);
  const cut = JSON.parse(answered(big.requests[1]!));
  assert.ok(answered(big.requests[1]!).length <= READ_PAGE);
  assert.ok(cut.most_missed_cut > 0);
  assert.equal(cut.most_missed.length + cut.most_missed_cut, 50);
  assert.equal(cut.most_missed[0].id, big.studyMissed[0]!.id);

  const small = seed();
  small.studyDecks.push(studyDeck(ADA, ADA_DECK, "영단어"));
  for (let n = 1; n <= 50; n++) {
    small.studyMissed.push(studyCard(ADA, ADA_DECK, n, `card ${n}`));
  }
  small.replies.push(calls_("read_study_record", {}), says("네."));
  await send(small);
  const whole = JSON.parse(answered(small.requests[1]!));
  assert.equal(whole.most_missed.length, 50);
  assert.equal(whole.most_missed_cut, 0);
});

Deno.test("read_study_record counts the study day in the zone the message names, and in Asia/Seoul when it names none", async () => {
  const named = seed();
  named.replies.push(calls_("read_study_record", {}), says("네."));
  const run = await send(named, {
    body: { ...ask("틀린 것만"), context: { time_zone: "America/New_York" } },
  });
  assert.equal(run.status, 200);
  assert.deepEqual(named.studyCalls.map((call) => call.time_zone), [
    "America/New_York",
  ]);

  // Control: the same message without a zone is counted in Seoul's, with the note open as before.
  const none = seed();
  none.replies.push(calls_("read_study_record", {}), says("네."));
  await send(none, {
    body: { ...ask("틀린 것만"), context: { deck_id: ADA_DECK } },
  });
  assert.deepEqual(none.studyCalls.map((call) => call.time_zone), [
    "Asia/Seoul",
  ]);

  // Both in one context, the zone spelled in another case and read as the runtime spells it.
  const both = seed();
  both.replies.push(calls_("read_study_record", {}), says("네."));
  await send(both, {
    body: {
      ...ask("틀린 것만"),
      context: { deck_id: ADA_DECK, time_zone: "europe/london" },
    },
  });
  assert.deepEqual(both.studyCalls.map((call) => call.time_zone), [
    "Europe/London",
  ]);
});

Deno.test("a message whose time zone is no IANA name is refused before any count, against a valid one", async () => {
  const fake = seed();
  for (
    const time_zone of [
      "KST",
      "+09:00",
      "Asia/Seoul; drop table",
      "",
      5,
      null,
    ]
  ) {
    const run = await send(fake, {
      body: { ...ask("안녕"), context: { time_zone } },
    });
    assert.equal(run.status, 400, JSON.stringify(time_zone));
    assert.deepEqual(run.json, { error: "bad_request" });
  }
  assert.equal(fake.begun, 0);
  assert.equal(fake.requests.length, 0);

  fake.replies.push(says("네"));
  const valid = await send(fake, {
    body: { ...ask("안녕"), context: { time_zone: "Asia/Seoul" } },
  });
  assert.equal(valid.status, 200);
});

Deno.test("a zone Intl does not know is read as absent, the message answered and the study day counted in Asia/Seoul, against a known zone", async () => {
  for (const unknown of ["Etc/Unknown", "Mars/Phobos"]) {
    const fake = seed();
    fake.replies.push(calls_("read_study_record", {}), says("네."));
    const run = await send(fake, {
      body: { ...ask("틀린 것만"), context: { time_zone: unknown } },
    });
    assert.equal(run.status, 200, unknown);
    assert.deepEqual(fake.studyCalls.map((call) => call.time_zone), [
      "Asia/Seoul",
    ], unknown);
  }

  // Control: a zone Intl knows is counted in.
  const known = seed();
  known.replies.push(calls_("read_study_record", {}), says("네."));
  await send(known, {
    body: { ...ask("틀린 것만"), context: { time_zone: "America/Denver" } },
  });
  assert.deepEqual(known.studyCalls.map((call) => call.time_zone), [
    "America/Denver",
  ]);
});

Deno.test("a zone Intl knows and Postgres does not is read again in Asia/Seoul, and any other database refusal is not, against a zone both know", async () => {
  const fake = seed();
  fake.unknownZones.add("America/Denver");
  fake.studyDecks.push(studyDeck(ADA, ADA_DECK, "영단어"));
  fake.replies.push(calls_("read_study_record", {}), says("네."));
  await send(fake, {
    body: { ...ask("틀린 것만"), context: { time_zone: "America/Denver" } },
  });
  assert.deepEqual(fake.studyCalls.map((call) => call.time_zone), [
    "America/Denver",
    "Asia/Seoul",
  ]);
  assert.equal(
    JSON.parse(answered(fake.requests[1]!)).decks[0].name,
    "영단어",
  );

  // Control: a zone the database knows is asked once.
  const own = seed();
  own.studyDecks.push(studyDeck(ADA, ADA_DECK, "영단어"));
  own.replies.push(calls_("read_study_record", {}), says("네."));
  await send(own, {
    body: { ...ask("틀린 것만"), context: { time_zone: "Europe/Paris" } },
  });
  assert.deepEqual(own.studyCalls.map((call) => call.time_zone), [
    "Europe/Paris",
  ]);

  // Another refusal of the database, even of the same SQLSTATE, is not a zone it does not know.
  const broken = seed();
  broken.brokenZones.add("America/Denver");
  broken.replies.push(calls_("read_study_record", {}), says("네."));
  await send(broken, {
    body: { ...ask("틀린 것만"), context: { time_zone: "America/Denver" } },
  });
  assert.deepEqual(broken.studyCalls.map((call) => call.time_zone), [
    "America/Denver",
  ]);
  assert.match(answered(broken.requests[1]!), /did not answer/);

  // Control: no fallback when no zone was named, so Seoul refused is the server not answering.
  const seoul = seed();
  seoul.unknownZones.add("Asia/Seoul");
  seoul.replies.push(calls_("read_study_record", {}), says("네."));
  await send(seoul);
  assert.deepEqual(seoul.studyCalls.map((call) => call.time_zone), [
    "Asia/Seoul",
  ]);
  assert.match(answered(seoul.requests[1]!), /did not answer/);
});

Deno.test("a commit writes a proposed cloze as version 2 and a proposed text card as version 3, the marks in it kept", async () => {
  const proposal: Proposal = {
    ...PROPOSAL,
    groups: [{
      id: PROPOSAL.groups[0]!.id,
      title: "섞어서",
      format: "text",
      cards: [
        {
          id: "00000000-0000-7000-8000-0000000000c4",
          card: {
            blocks: [{ type: "cloze", text: "I {{c1::run}} daily" }],
          },
        },
        {
          id: "00000000-0000-7000-8000-0000000000c5",
          card: {
            blocks: [{ type: "text", front: "pear", back: "**배**\n- 과일" }],
          },
        },
      ],
    }],
  };
  const fake = seed();
  const run = await send(fake, {
    path: "/assistant/commit",
    body: {
      proposal,
      checked: {
        [proposal.groups[0]!.id]: proposal.groups[0]!.cards.map((c) => c.id),
      },
    },
  });
  assert.equal(run.status, 200);
  const stored = fake.cards.filter((c) => c.deck_id === ADA_DECK).flatMap((c) =>
    (c.front as Row[]).map(({ type, v, payload }) => ({ type, v, payload }))
  ).filter(({ payload }) => (payload as Row).front !== "apple");
  assert.deepEqual(stored, [
    { type: "cloze", v: 2, payload: { text: "I {{c1::run}} daily" } },
    {
      type: "text",
      v: 3,
      payload: { front: "pear", back: "**배**\n- 과일" },
    },
  ]);
});

/** What a model's reply holds: a mark, a list and an Anki cloze, each in the form the markup stores. */
const MARKED = {
  note: "**광합성**\n- 빛\n- 물",
  cloze: "물은 {{c1::수소}}와 {{c2::산소}}로 이뤄져요.",
};

/** The blocks of every card [fake] holds beyond those [before] names. */
const writtenBlocks = (fake: Fake, before: ReadonlySet<unknown>) =>
  fake.cards.filter((c) => !before.has(c.id)).flatMap((c) =>
    (c.front as Row[]).map(({ type, v, payload }) => ({ type, v, payload }))
  );

/** Commits [proposal] as the app's 만들기 does, every card checked. */
async function commitAll(fake: Fake, proposal: Proposal) {
  const run = await send(fake, {
    path: "/assistant/commit",
    body: {
      proposal,
      checked: Object.fromEntries(
        proposal.groups.map((g) => [g.id, g.cards.map((c) => c.id)]),
      ),
    },
  });
  assert.equal(run.status, 200);
}

const MARKED_PROPOSAL = () =>
  calls_("propose_deck", {
    name: "광합성",
    groups: [
      {
        title: "개념",
        format: "text",
        cards: [{
          blocks: [{
            type: "text",
            front: "식물의 양분 만들기",
            back: MARKED.note,
          }],
        }],
      },
      {
        title: "빈칸",
        format: "cloze",
        cards: [{ blocks: [{ type: "cloze", text: MARKED.cloze }] }],
      },
    ],
  });

Deno.test("a chat reply holding a mark, a list and an Anki cloze is proposed and, committed, stored as text version 3 and cloze version 2", async () => {
  const fake = seed();
  const before = new Set(fake.cards.map((c) => c.id));
  fake.replies.push(MARKED_PROPOSAL(), says("만들었어요."));
  const run = await send(fake);
  const proposal = run.events.find((e) => e.event === "proposal")!
    .data as unknown as Proposal;
  await commitAll(fake, proposal);
  assert.deepEqual(
    writtenBlocks(fake, before).sort((a, b) =>
      String(a.type).localeCompare(String(b.type))
    ),
    [
      { type: "cloze", v: 2, payload: { text: MARKED.cloze } },
      {
        type: "text",
        v: 3,
        payload: { front: "식물의 양분 만들기", back: MARKED.note },
      },
    ],
  );
});

Deno.test("a photo job's reading holding a mark, a list and an Anki cloze reaches the chat whole and the cards made from it are stored as text version 3 and cloze version 2", async () => {
  const fake = seed();
  const before = new Set(fake.cards.map((c) => c.id));
  const id = jobOf(fake, ADA, [photoOf(1)]);
  const reading = `# 광합성\n${MARKED.note}\n${MARKED.cloze}`;
  fake.replies.push(() => says(reading)());
  await runWorker(fake);
  assert.equal(fake.jobs.get(id)!.photos[0]!.reading, reading);
  fake.replies.push(
    calls_("read_photo_job", { job_id: id }),
    MARKED_PROPOSAL(),
    says("만들었어요."),
  );
  const run = await send(fake);
  const read = JSON.parse(String(input(fake.requests.at(-2)!).at(-1)!.output));
  assert.equal(read.readings[0].text, reading);
  const proposal = run.events.find((e) => e.event === "proposal")!
    .data as unknown as Proposal;
  await commitAll(fake, proposal);
  assert.deepEqual(
    writtenBlocks(fake, before).sort((a, b) =>
      String(a.type).localeCompare(String(b.type))
    ),
    [
      { type: "cloze", v: 2, payload: { text: MARKED.cloze } },
      {
        type: "text",
        v: 3,
        payload: { front: "식물의 양분 만들기", back: MARKED.note },
      },
    ],
  );
});

const THREE_KINGDOMS = {
  columns: ["구분", "고구려", "백제", "신라"],
  rows: [
    ["수도", "평양", "사비", "금성"],
    ["중앙 관제", "대대로", "6좌평", "상대등"],
    ["귀족 회의", "제가 회의", "정사암 회의", "화백 회의"],
    ["지방 행정", "5부", "5방", "5주"],
    ["특수 행정 구역", "-", "22담로", "2소경"],
    ["군사 조직", "대모달", "방령", "서당"],
    ["관등", "10여 관등", "16관등", "17관등"],
  ],
};
const tableCard = (extra: Record<string, unknown>) => ({
  blocks: [{ type: "table", ...THREE_KINGDOMS, ...extra }],
});

Deno.test("a table read from a photo is shown as one table group, and an invalid shape is refused with the group, card, field and form to send (#823)", async () => {
  const propose = async (groups: unknown) => {
    const fake = seed();
    fake.replies.push(
      calls_("propose_cards", { deck_id: ADA_DECK, groups }),
      says("끝"),
    );
    const run = await send(fake);
    // The refused cards reach the model as JSON, so a quote in a sentence is escaped there.
    return { run, told: answered(fake.requests[1]!).replaceAll('\\"', '"') };
  };
  const group = (card: unknown) => [{
    title: "삼국 통치 체제",
    format: "table",
    cards: [card],
  }];
  // The 4 x 7 table with its `-` cell, blanks on cells of text and on the `-` cell.
  const { run } = await propose(group(tableCard({
    blanks: [{ row: 0, column: 1 }, { row: 4, column: 1 }, {
      row: 6,
      column: 3,
    }],
  })));
  const shown = run.events.find((e) => e.event === "proposal")!
    .data as unknown as Proposal;
  assert.deepEqual(shown.groups.map((g) => [g.format, g.cards.length]), [
    ["table", 1],
  ]);

  const refused: [string, unknown, RegExp][] = [
    [
      "no blanks",
      group(tableCard({})),
      /groups\[0\]\.cards\[0\]: block 0: a table needs blanks.*"blanks":\[\{"row":0,"column":1\}\]/,
    ],
    [
      "a block as the card",
      group({
        type: "table",
        ...THREE_KINGDOMS,
        blanks: [{ row: 0, column: 1 }],
      }),
      /groups\[0\]\.cards\[0\]: a card is \{"blocks":\[\.\.\.\]\}.*type table/,
    ],
    [
      "a short row",
      group(tableCard({
        rows: [...THREE_KINGDOMS.rows.slice(0, 6), ["관등", "10여 관등"]],
        blanks: [{ row: 0, column: 1 }],
      })),
      /block 0: a table needs every row to be a list of 4 texts, one per column, and rows\[6\] is 2 texts/,
    ],
    [
      "a blank outside the table",
      group(tableCard({ blanks: [{ row: 7, column: 1 }] })),
      /inside the table's 7 rows and 4 columns, and blanks\[0\] \(row 7, column 1\) is outside/,
    ],
    [
      "a blank on an empty cell",
      group(tableCard({
        rows: THREE_KINGDOMS.rows.map((row) =>
          row.map((c) => c === "-" ? "" : c)
        ),
        blanks: [{ row: 4, column: 1 }],
      })),
      /blanks\[0\] \(row 4, column 1\) is an empty cell/,
    ],
    [
      "a span past its cell's text",
      group(tableCard({ spans: [{ row: 0, column: 1, start: 0, end: 9 }] })),
      /groups\[0\]\.cards\[0\]: block 0: a table needs each span to run from start to end inside its cell's text of 2 units, and spans\[0\] runs 0 to 9/,
    ],
    [
      "a span in a blank cell",
      group(tableCard({
        blanks: [{ row: 0, column: 1 }],
        spans: [{ row: 0, column: 1, start: 0, end: 1 }],
      })),
      /spans\[0\] is in the blank at row 0, column 1/,
    ],
    [
      "groups as a JSON string",
      JSON.stringify(group(tableCard({ blanks: [{ row: 0, column: 1 }] }))),
      /^groups is text, and must be a list.*\{"title":"1단원","format":"text","cards":\[\.\.\.\]\}/,
    ],
    [
      "a format that is no form",
      [{ title: "삼국", format: "표", cards: [tableCard({})] }],
      /^groups\[0\]\.format must be one of text, senses, cloze, table, image, mixed/,
    ],
    [
      "a group without cards",
      [{ title: "삼국", format: "table" }],
      /^groups\[0\]\.cards must be a list of at least one card/,
    ],
  ];
  for (const [name, groups, expected] of refused) {
    const { run, told } = await propose(groups);
    assert.ok(!run.events.some((e) => e.event === "proposal"), name);
    assert.match(told, expected, name);
  }
});

const ENV: Record<string, string> = {
  SUPABASE_URL,
  SUPABASE_ANON_KEY: "anon-key",
  SUPABASE_SERVICE_ROLE_KEY: "service-role-key",
};

Deno.test("a request is refused not_configured, uncounted, while any platform variable is missing, against all three set", async () => {
  for (const missing of Object.keys(ENV)) {
    const fake = seed();
    const config = readConfig((name) => name === missing ? "" : ENV[name]);
    for (const path of ["/assistant", "/assistant/commit"]) {
      const run = await send(fake, { path, config });
      assert.equal(run.status, 503, `${missing} missing on ${path}`);
      assert.deepEqual(run.json, { error: "not_configured" });
    }
    assert.equal(fake.begun, 0);
    assert.equal(fake.requests.length, 0);
  }
  const set = seed();
  set.replies.push(says("네"));
  const run = await send(set, { config: readConfig((name) => ENV[name]) });
  assert.equal(run.status, 200);
});

Deno.test("a message is refused not_configured and uncounted for a plan with no configuration, against the plan with one", async () => {
  const none = seed();
  none.unconfigured = true;
  const run = await send(none);
  assert.equal(run.status, 503);
  assert.deepEqual(run.json, { error: "not_configured" });
  assert.equal(none.begun, 0);
  assert.equal(none.requests.length, 0);

  const some = seed();
  some.replies.push(says("네"));
  assert.equal((await send(some)).status, 200);
});

Deno.test("a commit body over 512 KiB is refused too_large and writes nothing, against one at the cap", async () => {
  const padded = (bytes: number) => {
    const body = {
      proposal: PROPOSAL,
      checked: { [PROPOSAL.groups[0]!.id]: [PROPOSAL.groups[0]!.cards[1]!.id] },
    };
    const bare = JSON.stringify({ ...body, pad: "" });
    return {
      ...body,
      pad: "x".repeat(bytes - new TextEncoder().encode(bare).length),
    };
  };
  const over = seed();
  const run = await send(over, {
    path: "/assistant/commit",
    body: padded(512 * 1024 + 1),
  });
  assert.equal(run.status, 413);
  assert.deepEqual(run.json, { error: "too_large" });
  assert.deepEqual(over.writes, []);

  const at = seed();
  const control = await send(at, {
    path: "/assistant/commit",
    body: padded(512 * 1024),
  });
  assert.equal(control.status, 200);
  assert.deepEqual(control.json.added.map((a: Row) => a.front), ["cat"]);
});

Deno.test("ask_choice takes 2 to 6 options, a prompt of at most 200 and an option of at most 40 characters, each against the value just inside", async () => {
  const text = (n: number) => "가".repeat(n);
  const options = (n: number, length = 1) =>
    Array.from({ length: n }, (_, i) => `${i}${text(length - 1)}`);
  const choose = async (args: Row) => {
    const fake = seed();
    fake.replies.push(calls_("ask_choice", args), says("다시 물을게요."));
    const run = await send(fake);
    const shown = run.events.some((e) => e.event === "choice");
    if (!shown) assert.match(answered(fake.requests[1]!), /ask_choice takes/);
    return shown;
  };
  const fits = { prompt: "고르세요", options: options(2) };
  assert.equal(await choose(fits), true, "setup: the choice is shown");
  assert.equal(await choose({ ...fits, options: options(1) }), false);
  assert.equal(await choose({ ...fits, options: options(6) }), true);
  assert.equal(await choose({ ...fits, options: options(7) }), false);
  assert.equal(await choose({ ...fits, prompt: text(200) }), true);
  assert.equal(await choose({ ...fits, prompt: text(201) }), false);
  assert.equal(await choose({ ...fits, options: options(2, 40) }), true);
  assert.equal(await choose({ ...fits, options: options(2, 41) }), false);
});

Deno.test("a proposal holds 1 to 20 groups of a title of at most 60 characters, each against the value just inside", async () => {
  const group = (title: string) => ({
    title,
    format: "text",
    cards: [card("word", "뜻")],
  });
  const propose = async (groups: unknown) => {
    const fake = seed();
    fake.replies.push(
      calls_("propose_deck", { name: "노트", groups }),
      says("다시 만들게요."),
    );
    const run = await send(fake);
    const shown = run.events.some((e) => e.event === "proposal");
    if (!shown) assert.match(answered(fake.requests[1]!), /groups/);
    return shown;
  };
  const many = (n: number) =>
    Array.from({ length: n }, (_, i) => group(`${i + 1}단원`));
  assert.equal(await propose(many(1)), true, "setup: the proposal is shown");
  assert.equal(await propose([]), false);
  assert.equal(await propose(many(20)), true);
  assert.equal(await propose(many(21)), false);
  assert.equal(await propose([group("가".repeat(60))]), true);
  assert.equal(await propose([group("가".repeat(61))]), false);
});

Deno.test("a photo's address is signed for 600 seconds", async () => {
  const fake = seed();
  jobOf(fake, ADA, [photoOf(1)]);
  fake.replies.push(reads);
  await runWorker(fake);
  assert.equal(fake.requests.length, 1, "setup: the photo was read");
  assert.deepEqual(fake.signed, [{ expiresIn: 600 }]);
});

Deno.test("a photo's reading is cut at 50,000 characters, against one of 50,000", async () => {
  const read = async (length: number) => {
    const fake = seed();
    const id = jobOf(fake, ADA, [photoOf(1)]);
    fake.replies.push(() => says("가".repeat(length))());
    await runWorker(fake);
    const photo = fake.jobs.get(id)!.photos[0]!;
    assert.equal(photo.status, "read", "setup: the photo was read");
    return [...photo.reading!].length;
  };
  assert.equal(await read(50_000), 50_000);
  assert.equal(await read(50_001), 50_000);
});

Deno.test("a lane waits 5 seconds while every queued photo is hidden, against an empty queue", async () => {
  const hidden = seed();
  const id = jobOf(hidden, ADA, [photoOf(1)]);
  hidden.queue.forEach((message) => message.visible = false);
  await runWorker(hidden);
  assert.equal(hidden.jobs.get(id)!.photos[0]!.status, "queued");
  assert.ok(hidden.waited.length > 0, "the lanes waited");
  assert.deepEqual(new Set(hidden.waited), new Set([5_000]));

  const empty = seed();
  await runWorker(empty);
  assert.deepEqual(empty.waited, []);
});
