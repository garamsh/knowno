import { http, HttpResponse } from "msw";

import type { CardId } from "@/features/decks";
import {
  dateAfter,
  dayStates,
  recordDays,
  streakOf,
  studyDateOf,
  studyDayStart,
  mergeDayGoals,
  sameGoal,
} from "@/features/study";
import { pageSize } from "@/supabase/select-all";

import { bearerUser, supabaseUrl, testUser } from "./handlers";

type Row = Record<string, unknown>;
type Table =
  | "decks"
  | "cards"
  | "reviews"
  | "card_memories"
  | "card_states"
  | "schedule_models"
  | "media"
  | "profiles"
  | "study_goals"
  | "study_time_choices";

const tables: readonly Table[] = [
  "decks",
  "cards",
  "reviews",
  "card_memories",
  "card_states",
  "schedule_models",
  "media",
  "profiles",
  "study_goals",
  "study_time_choices",
];

/** The columns each table's primary key holds, as server.md lists them. */
const keys: Record<Table, readonly string[]> = {
  decks: ["id"],
  cards: ["id"],
  reviews: ["id"],
  card_memories: ["user_id", "card_id"],
  card_states: ["user_id", "card_id"],
  schedule_models: ["user_id", "since"],
  media: ["user_id", "id"],
  profiles: ["user_id"],
  study_goals: ["user_id", "day"],
  study_time_choices: ["user_id"],
};

/** The columns a client may update in each table: every one but a review's, as server.md grants. */
const updatable: Record<Table, readonly string[] | null> = {
  decks: null,
  cards: null,
  reviews: ["rating", "updated_at"],
  card_memories: null,
  card_states: null,
  schedule_models: [],
  media: [],
  profiles: ["display_name"],
  study_goals: [],
  study_time_choices: [],
};

/**
 * Every column of the tables whose requests the fake checks, as server.md lists them; a filter,
 * a selected column or a written one outside them is refused, as PostgREST refuses it.
 */
const columns: Record<Table, readonly string[] | null> = {
  decks: null,
  cards: null,
  reviews: [
    "id",
    "user_id",
    "card_id",
    "rating",
    "reviewed_at",
    "duration_ms",
    "fuzz_factor",
    "updated_at",
    "revision",
  ],
  card_memories: [
    "user_id",
    "card_id",
    "model",
    "stability",
    "stability_fast",
    "difficulty",
    "last_review",
    "due",
    "review_count",
    "updated_at",
    "revision",
  ],
  card_states: [
    "user_id",
    "card_id",
    "stability",
    "difficulty",
    "last_review",
    "due",
    "updated_at",
    "revision",
  ],
  schedule_models: ["user_id", "since", "model"],
  media: ["user_id", "id", "kind", "mime_type", "byte_size", "sha256", "created_at"],
  profiles: ["user_id", "display_name", "created_at"],
  study_goals: ["user_id", "day", "goal", "finished", "met", "updated_at", "revision"],
  study_time_choices: ["user_id", "minutes", "updated_at", "revision"],
};

/** PostgREST's answer to a request naming a column [table] lacks, or null when it names none. */
function unknownColumn(table: Table, names: Iterable<string>): Response | null {
  const known = columns[table];
  if (!known) return null;
  for (const name of names) {
    if (!known.includes(name)) {
      return HttpResponse.json(
        { code: "42703", message: `column ${table}.${name} does not exist` },
        { status: 400 },
      );
    }
  }
  return null;
}

/** The columns a request's query string filters on or selects. */
function namedColumns(params: URLSearchParams): string[] {
  const selected = (params.get("select") ?? "*")
    .replace(embeddedCard, "*")
    .replace(embeddedAnswers, "*")
    .split(",")
    .map((name) => name.trim())
    .filter((name) => name !== "*");
  const filtered = [...params.keys()].filter(
    (name) => !reserved.has(name) && !name.startsWith("cards."),
  );
  return [...filtered, ...selected];
}

/** A state's card and deck, as the app embeds them, whose absence leaves the state out. */
const embeddedCard = "cards!inner(deleted_at,decks!inner(deleted_at))";

/** A state's card and its latest answer, as the app embeds them. */
const embeddedAnswers = "cards!inner(reviews(rating,reviewed_at))";

function isTable(name: string | readonly string[] | undefined): name is Table {
  return typeof name === "string" && (tables as readonly string[]).includes(name);
}

/** Whether [row] passes one PostgREST filter, `<column>=<operator>.<value>`. */
function passes(row: Row, column: string, filter: string): boolean {
  const [operator, ...rest] = filter.split(".");
  const operand = rest.join(".");
  const value = column.startsWith("cards.")
    ? (row.cards as Row)[column.slice("cards.".length)]
    : row[column];
  switch (operator) {
    case "is":
      return operand === "null" ? value === null || value === undefined : false;
    case "eq":
      return String(value) === operand;
    case "in": {
      const list = operand.replace(/^\(|\)$/g, "").split(",");
      return list.map((item) => item.replace(/^"|"$/g, "")).includes(String(value));
    }
    case "gt":
      return typeof value === "number"
        ? value > Number(operand)
        : typeof value === "string" && Date.parse(value) > Date.parse(operand);
    case "lt":
      return typeof value === "string" && Date.parse(value) < Date.parse(operand);
    case "lte":
      return typeof value === "string" && Date.parse(value) <= Date.parse(operand);
    case "gte":
      return typeof value === "string" && Date.parse(value) >= Date.parse(operand);
    default:
      throw new Error(`the fake PostgREST does not know the filter ${column}=${filter}`);
  }
}

const reserved = new Set(["select", "order", "offset", "limit", "on_conflict", "columns"]);

/** The tables' uuid columns, as server.md lists them. */
const uuidColumns = new Set([
  "id",
  "user_id",
  "deck_id",
  "card_id",
  "origin_deck_id",
  "image_media_id",
]);

const uuidForm = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/**
 * PostgREST's answer to an `eq` or `in` filter on a uuid column with a value that is not a uuid,
 * which Postgres refuses as `22P02` before reading a row, or null when every such value is one.
 */
function malformedUuid(params: URLSearchParams): Response | null {
  for (const [column, filter] of params) {
    if (!uuidColumns.has(column)) continue;
    const [operator, ...rest] = filter.split(".");
    const operand = rest.join(".");
    const values =
      operator === "eq"
        ? [operand]
        : operator === "in"
          ? operand
              .replace(/^\(|\)$/g, "")
              .split(",")
              .map((item) => item.replace(/^"|"$/g, ""))
          : [];
    const bad = values.find((value) => !uuidForm.test(value));
    if (bad !== undefined) {
      return HttpResponse.json(
        { code: "22P02", message: `invalid input syntax for type uuid: "${bad}"` },
        { status: 400 },
      );
    }
  }
  return null;
}

function matching(rows: Row[], params: URLSearchParams): Row[] {
  return rows.filter((row) =>
    [...params].every(
      ([column, filter]) =>
        reserved.has(column) || column.startsWith("cards.reviews.") || passes(row, column, filter),
    ),
  );
}

/** [rows] in the order `order=<column>.<asc|desc>` asks for, or as stored without one. */
function ordered(rows: Row[], order: string | null): Row[] {
  if (order === null) return rows;
  const [column = "", direction] = order.split(".");
  const sign = direction === "desc" ? -1 : 1;
  const key = (row: Row) => {
    const value = row[column];
    return typeof value === "number" ? value : String(value);
  };
  return rows.toSorted((a, b) => sign * (key(a) < key(b) ? -1 : key(a) > key(b) ? 1 : 0));
}

/** A write's answer: the rows it wrote under `Prefer: return=representation`, else none. */
function returned(request: Request, rows: Row[]): Response {
  return request.headers.get("prefer")?.includes("return=representation")
    ? HttpResponse.json(rows)
    : new HttpResponse(null, { status: 204 });
}

/**
 * The page of [rows] the request's `offset` and `limit` name, no more than the server's
 * `max_rows`, with how many there are when it asks for the count.
 */
function paged(request: Request, rows: Row[]): Response {
  const { searchParams } = new URL(request.url);
  const offset = Number(searchParams.get("offset") ?? 0);
  const limit = Math.min(Number(searchParams.get("limit") ?? Infinity), pageSize);
  const page = rows.slice(offset, offset + limit);
  if (!request.headers.get("prefer")?.includes("count=exact")) return HttpResponse.json(page);
  const range = page.length > 0 ? `${String(offset)}-${String(offset + page.length - 1)}` : "*";
  return HttpResponse.json(page, {
    headers: { "content-range": `${range}/${String(rows.length)}` },
  });
}

/** [answers] as the server's study functions aggregate a card's. */
function columnsOf(answers: Row[]): Row {
  return {
    ratings: answers.map((row) => row.rating),
    reviewed_at: answers.map((row) => row.reviewed_at),
    fuzz_factors: answers.map((row) => row.fuzz_factor ?? null),
  };
}

/** One copy of a study day's goal, as `save_day_goals` takes it. */
export type GoalCopy = {
  day: string;
  goal: number;
  finished: number;
  met: boolean;
  updated_at: string;
};

/** The one row two copies of a day make, as the server's `save_day_goals` merges them. */
export function mergeGoals(stored: GoalCopy, saved: GoalCopy): GoalCopy {
  const kept = mergeDayGoals(stored, saved);
  if (sameGoal(stored, kept)) return stored;
  const later = Date.parse(saved.updated_at) > Date.parse(stored.updated_at) ? saved : stored;
  return { ...stored, ...kept, updated_at: later.updated_at };
}

/** A request that waits until the test releases it. */
type Held = { release: () => void; released: Promise<void> };

/**
 * PostgREST over the synced tables, `card_memories`, `schedule_models`, `media` and `profiles`, in memory, for a session Supabase
 * Auth knows: what a test
 * seeds is what the app reads, and what the app writes lands in [rows]. A row a test seeds
 * for another user stands in for one row-level security lets every user read, as another
 * user's public deck and its cards; the request's filters decide whether it is returned. It applies the
 * filters the app sends, its order by one column, the paging of `offset` and `limit` with the
 * count `Prefer: count=exact` asks for, the server's revision on every write, an upsert's
 * `resolution`, the rows a write returns under `Prefer: return=representation`, a `profiles`
 * row's `user_id` defaulting to the caller as the server's does, and the reviews' column grant. It answers `study_streak_before` from the seeded
 * reviews and goals with the web's own `streakOf`, as the server counts the same days, and
 * `study_days_before` with the web's own `studyDayStart`, as the server groups the same days;
 * `study_record_days` with the web's own `recordDays`, as the server counts the same days; and
 * `study_analysis_answers` with every seeded review by card, as the server groups them; and `stale_card_memories` by the server's rule, a page at a time.
 * It holds each user's `study_settings` row, which a user reads only its own of, and answers
 * `save_day_goals` by the server's merge, [mergeGoals].
 */
export class FakePostgrest {
  readonly rows: Record<Table, Row[]> = {
    decks: [],
    cards: [],
    reviews: [],
    card_memories: [],
    card_states: [],
    schedule_models: [],
    media: [],
    profiles: [],
    study_goals: [],
    study_time_choices: [],
  };
  /** Each user's study settings, by user id, as `public.study_settings` holds them. */
  readonly studySettings = new Map<string, { daily_minutes: number; updated_at: string }>();
  /** What `exam_mode_open` answers: whether exam mode and the picked study time are open. */
  examModeOpen = false;
  /** What `my_deck_screening` answers for a deck id: its refusal layer and findings, once it is refused. */
  readonly refusals = new Map<string, { refusal: string; findings: unknown[] }>();
  /** Every request answered, as `<method> <table>`. */
  readonly requests: string[] = [];
  /** Whether `study_days_before` counts missed cards, as a server does from ADR 0335 on. */
  countsMisses = true;
  /** The columns each read selected, as `<table>: <select>`. */
  readonly selected: string[] = [];
  private revision = 0;
  private held: Partial<Record<Table, Held>> = {};
  private failing: Partial<Record<Table, number>> = {};

  /** Stores [rows] in [table] as the phone's sync would have, owned by [testUser] unless a row names its `user_id`. */
  seed(table: Table, ...rows: Row[]) {
    for (const row of rows) this.rows[table].push(this.stamp({ user_id: testUser.id, ...row }));
  }

  /** Holds every request to [table] unanswered until the returned function is called. */
  hold(table: Table): () => void {
    let release = () => undefined as void;
    const released = new Promise<void>((resolve) => {
      release = resolve;
    });
    this.held[table] = { release, released };
    return () => {
      delete this.held[table];
      release();
    };
  }

  /** Fails every request to [table] with HTTP [status] until the returned function is called. */
  fail(table: Table, status: number): () => void {
    this.failing[table] = status;
    return () => {
      delete this.failing[table];
    };
  }

  private stamp(row: Row): Row {
    this.revision += 1;
    return { ...row, revision: this.revision };
  }

  /** [userId]'s live cards with an answer, in card id order, with their answers, oldest first, and memory. */
  private answered(userId: string): { card: Row; answers: Row[]; memory: Row | undefined }[] {
    const own = (row: Row) => row.user_id === userId;
    return this.rows.cards
      .filter((row) => own(row) && row.deleted_at == null)
      .toSorted((a, b) => (String(a.id) < String(b.id) ? -1 : 1))
      .map((card) => ({
        card,
        answers: this.rows.reviews
          .filter((row) => own(row) && row.card_id === card.id)
          .toSorted(
            (a, b) => Date.parse(String(a.reviewed_at)) - Date.parse(String(b.reviewed_at)),
          ),
        memory: this.rows.card_memories.find((row) => own(row) && row.card_id === card.id),
      }))
      .filter(({ answers }) => answers.length > 0);
  }

  private keyOf(table: Table, row: Row): string {
    return keys[table].map((column) => String(row[column])).join("/");
  }

  private async gate(table: Table): Promise<Response | null> {
    await this.held[table]?.released;
    const status = this.failing[table];
    if (status === undefined) return null;
    return HttpResponse.json({ code: "", message: "failing" }, { status });
  }

  /** The rows of [table], each with its card and deck where [params] selects [embeddedCard]. */
  private embedded(table: Table, params: URLSearchParams): Row[] {
    if (params.get("select")?.includes(embeddedAnswers)) {
      // The one order the app asks for: the latest answer first, a tie to the higher id.
      const time = (row: Row) => Date.parse(String(row.reviewed_at));
      return this.rows[table].map((row) => {
        const [latest] = this.rows.reviews
          .filter((review) => review.card_id === row.card_id && review.user_id === row.user_id)
          .toSorted((a, b) => time(b) - time(a) || (String(a.id) < String(b.id) ? 1 : -1));
        const reviews = latest ? [{ rating: latest.rating, reviewed_at: latest.reviewed_at }] : [];
        return { ...row, cards: { reviews } };
      });
    }
    if (!params.get("select")?.includes(embeddedCard)) return this.rows[table];
    return this.rows[table].flatMap((row) => {
      const card = this.rows.cards.find(({ id }) => id === row.card_id);
      const deck = card && this.rows.decks.find(({ id }) => id === card.deck_id);
      if (!deck) return [];
      const decks = { deleted_at: deck.deleted_at };
      return [{ ...row, cards: { deleted_at: card.deleted_at, decks } }];
    });
  }

  readonly handlers = [
    http.get(`${supabaseUrl}/rest/v1/study_settings`, ({ request }) => {
      const user = bearerUser(request.headers.get("authorization"));
      if (!user) {
        return HttpResponse.json({ code: "42501", message: "permission denied" }, { status: 401 });
      }
      this.requests.push("GET study_settings");
      // Row-level security returns the caller's own row alone, whatever the filter names.
      const own = new URL(request.url).searchParams.get("user_id") === `eq.${user.id}`;
      const row = own ? this.studySettings.get(user.id) : undefined;
      const rows = row ? [{ user_id: user.id, ...row }] : [];
      if (request.headers.get("accept")?.includes("vnd.pgrst.object")) {
        return rows.length === 1
          ? HttpResponse.json(rows[0])
          : HttpResponse.json({ code: "PGRST116", message: "no row" }, { status: 406 });
      }
      return HttpResponse.json(rows);
    }),
    http.post(`${supabaseUrl}/rest/v1/rpc/exam_mode_open`, () => {
      this.requests.push("POST rpc/exam_mode_open");
      return HttpResponse.json(this.examModeOpen);
    }),
    http.post(`${supabaseUrl}/rest/v1/rpc/my_deck_screening`, async ({ request }) => {
      const user = bearerUser(request.headers.get("authorization"));
      if (!user) {
        return HttpResponse.json({ code: "42501", message: "permission denied" }, { status: 401 });
      }
      this.requests.push("POST rpc/my_deck_screening");
      const { deck_id: id } = (await request.json()) as { deck_id: string };
      const deck = this.rows.decks.find((row) => row.id === id && row.user_id === user.id);
      if (!deck) return HttpResponse.json({ code: "P0002", message: "no deck" }, { status: 404 });
      const refused = this.refusals.get(id);
      return HttpResponse.json({
        state: deck.publication,
        refusal: deck.publication === "refused" ? (refused?.refusal ?? null) : null,
        findings: deck.publication === "refused" ? (refused?.findings ?? []) : [],
      });
    }),
    http.post(`${supabaseUrl}/rest/v1/rpc/save_day_goals`, async ({ request }) => {
      const refused = await this.gate("study_goals");
      if (refused) return refused;
      const user = bearerUser(request.headers.get("authorization"));
      if (!user) {
        return HttpResponse.json({ code: "42501", message: "permission denied" }, { status: 401 });
      }
      this.requests.push("POST rpc/save_day_goals");
      const { goals } = (await request.json()) as { goals: GoalCopy[] };
      for (const saved of goals) {
        const rows = this.rows.study_goals;
        const at = rows.findIndex((row) => row.user_id === user.id && row.day === saved.day);
        const kept = at === -1 ? saved : mergeGoals(rows[at] as GoalCopy, saved);
        rows[at === -1 ? rows.length : at] = this.stamp({ user_id: user.id, ...kept });
      }
      return HttpResponse.json(goals.map(({ day }) => day));
    }),
    http.post(`${supabaseUrl}/rest/v1/rpc/study_streak_before`, async ({ request }) => {
      const refused = await this.gate("reviews");
      if (refused) return refused;
      const user = bearerUser(request.headers.get("authorization"));
      if (!user) {
        return HttpResponse.json({ code: "42501", message: "permission denied" }, { status: 401 });
      }
      this.requests.push("POST rpc/study_streak_before");
      const { time_zone: timeZone, before } = (await request.json()) as {
        time_zone: string;
        before: string;
      };
      const start = studyDayStart(Date.parse(before), timeZone);
      const answers = this.rows.reviews
        .filter((row) => row.user_id === user.id)
        .map((row) => Date.parse(String(row.reviewed_at)))
        .filter((at) => at < start);
      const goals = (this.rows.study_goals as unknown as (GoalCopy & { user_id: string })[]).filter(
        (row) => row.user_id === user.id,
      );
      const answered = answers.map((at) => studyDateOf(studyDayStart(at, timeZone), timeZone));
      const yesterday = dateAfter(studyDateOf(start, timeZone), -1);
      const first = [yesterday, ...answered, ...goals.map(({ day }) => day)].sort()[0] ?? yesterday;
      const days = dayStates(
        new Map(goals.map((goal) => [goal.day, goal])),
        new Set(answered),
        first,
        yesterday,
      );
      // The day holding [start] is not counted, so the one before it is no longer today.
      return HttpResponse.json(streakOf([...days, "missed"]));
    }),
    http.post(`${supabaseUrl}/rest/v1/rpc/study_days_before`, async ({ request }) => {
      const refused = await this.gate("reviews");
      if (refused) return refused;
      const user = bearerUser(request.headers.get("authorization"));
      if (!user) {
        return HttpResponse.json({ code: "42501", message: "permission denied" }, { status: 401 });
      }
      this.requests.push("POST rpc/study_days_before");
      const body = (await request.json()) as {
        time_zone: string;
        before: string;
        days: number;
        cap_ms: number;
      };
      const live = this.rows.reviews
        .filter((row) => row.user_id === user.id)
        .map((row) => ({
          card: String(row.card_id),
          at: Date.parse(String(row.reviewed_at)),
          ms: Number(row.duration_ms),
          missed: row.rating === "again" ? 1 : 0,
        }))
        .sort((a, b) => a.at - b.at);
      const before = Date.parse(body.before);
      const totals = new Map<number, Row>();
      const reviewCards = new Map<number, Set<string>>();
      for (const answer of live.filter(({ at }) => at < before)) {
        const day = studyDayStart(answer.at, body.time_zone);
        const total = totals.get(day) ?? {
          day_start: new Date(day).toISOString(),
          review_ms: 0,
          reviews: 0,
          first_ms: 0,
          first_answers: 0,
          review_card_ms: 0,
          review_cards: 0,
          ...(this.countsMisses ? { first_misses: 0, review_misses: 0 } : {}),
        };
        const first = !live.some(({ card, at }) => card === answer.card && at < answer.at);
        const ms = Math.min(answer.ms, body.cap_ms);
        if (first) {
          total.first_ms = Number(total.first_ms) + ms;
          total.first_answers = Number(total.first_answers) + 1;
          if (this.countsMisses) total.first_misses = Number(total.first_misses) + answer.missed;
        } else {
          total.review_ms = Number(total.review_ms) + ms;
          total.reviews = Number(total.reviews) + 1;
        }
        if (live.some(({ card, at }) => card === answer.card && at < day)) {
          const cards = reviewCards.get(day) ?? new Set();
          if (this.countsMisses && !cards.has(answer.card)) {
            total.review_misses = Number(total.review_misses) + answer.missed;
          }
          reviewCards.set(day, cards.add(answer.card));
          total.review_card_ms = Number(total.review_card_ms) + ms;
          total.review_cards = cards.size;
        }
        totals.set(day, total);
      }
      const days = [...totals.keys()].sort((a, b) => a - b).slice(-body.days);
      return HttpResponse.json(days.map((day) => totals.get(day)));
    }),
    http.post(`${supabaseUrl}/rest/v1/rpc/study_record_days`, async ({ request }) => {
      const refused = await this.gate("reviews");
      if (refused) return refused;
      const user = bearerUser(request.headers.get("authorization"));
      if (!user) {
        return HttpResponse.json({ code: "42501", message: "permission denied" }, { status: 401 });
      }
      this.requests.push("POST rpc/study_record_days");
      const body = (await request.json()) as { time_zone: string; before: string };
      const before = Date.parse(body.before);
      const answers = this.rows.reviews
        .filter((row) => row.user_id === user.id)
        .map((row) => ({
          cardId: String(row.card_id) as CardId,
          know: row.rating === "good",
          reviewedAt: Date.parse(String(row.reviewed_at)),
        }))
        .filter((answer) => answer.reviewedAt < before);
      return HttpResponse.json(
        recordDays(answers, body.time_zone).map((day) => ({
          day_start: new Date(day.dayStart).toISOString(),
          cards: day.cards,
          reviews: day.reviews,
          known: day.known,
        })),
      );
    }),
    http.post(`${supabaseUrl}/rest/v1/rpc/study_analysis_answers`, async ({ request }) => {
      const refused = await this.gate("reviews");
      if (refused) return refused;
      const user = bearerUser(request.headers.get("authorization"));
      if (!user) {
        return HttpResponse.json({ code: "42501", message: "permission denied" }, { status: 401 });
      }
      this.requests.push("POST rpc/study_analysis_answers");
      const byCard = new Map<string, Row[]>();
      for (const row of this.rows.reviews.filter((row) => row.user_id === user.id)) {
        const card = String(row.card_id);
        byCard.set(card, [...(byCard.get(card) ?? []), row]);
      }
      const rows = [...byCard.entries()]
        .sort(([a], [b]) => a.localeCompare(b))
        .map(([card, rows]) => {
          const answers = rows.sort(
            (a, b) => Date.parse(String(a.reviewed_at)) - Date.parse(String(b.reviewed_at)),
          );
          return {
            card_id: card,
            ...columnsOf(answers),
            durations: answers.map((answer) => Number(answer.duration_ms)),
          };
        });
      return paged(request, rows);
    }),
    http.post(`${supabaseUrl}/rest/v1/rpc/stale_card_memories`, async ({ request }) => {
      const refused = await this.gate("card_memories");
      if (refused) return refused;
      const user = bearerUser(request.headers.get("authorization"));
      if (!user) {
        return HttpResponse.json({ code: "42501", message: "permission denied" }, { status: 401 });
      }
      this.requests.push("POST rpc/stale_card_memories");
      const { max_cards: max, after_card_id: after } = (await request.json()) as {
        max_cards: number;
        after_card_id: string | null;
      };
      const model = this.rows.schedule_models
        .filter((row) => row.user_id === user.id)
        .toSorted((a, b) => Date.parse(String(a.since)) - Date.parse(String(b.since)))
        .at(-1)?.model;
      const stale = this.answered(user.id).filter(
        ({ card, answers, memory }) =>
          (after === null || String(card.id) > after) &&
          (!memory ||
            memory.model !== (model ?? 7) ||
            memory.review_count !== answers.length ||
            answers.some((row) => Number(row.revision) > Number(memory.revision))),
      );
      return HttpResponse.json(
        stale
          .slice(0, Math.min(Math.max(max, 1), 500))
          .map(({ card, answers }) => ({ card_id: card.id, ...columnsOf(answers) })),
      );
    }),
    http.get(`${supabaseUrl}/rest/v1/:table`, async ({ request, params }) => {
      const { table } = params;
      if (!isTable(table)) return HttpResponse.json({}, { status: 404 });
      const refused = await this.gate(table);
      if (refused) return refused;
      if (!bearerUser(request.headers.get("authorization"))) {
        return HttpResponse.json({ code: "42501", message: "permission denied" }, { status: 401 });
      }
      this.requests.push(`GET ${table}`);
      const url = new URL(request.url);
      const unknown = unknownColumn(table, namedColumns(url.searchParams));
      if (unknown) return unknown;
      this.selected.push(`${table}: ${url.searchParams.get("select") ?? "*"}`);
      const malformed = malformedUuid(url.searchParams);
      if (malformed) return malformed;
      const rows = ordered(
        matching(this.embedded(table, url.searchParams), url.searchParams),
        url.searchParams.get("order"),
      );
      return paged(request, rows);
    }),
    http.post(`${supabaseUrl}/rest/v1/:table`, async ({ request, params }) => {
      const { table } = params;
      if (!isTable(table)) return HttpResponse.json({}, { status: 404 });
      const refused = await this.gate(table);
      if (refused) return refused;
      this.requests.push(`POST ${table}`);
      const body: unknown = await request.json();
      const caller = bearerUser(request.headers.get("authorization"));
      const incoming = ((Array.isArray(body) ? body : [body]) as Row[]).map((row) =>
        table === "profiles" && caller ? { user_id: caller.id, ...row } : row,
      );
      const unknown = unknownColumn(
        table,
        incoming.flatMap((row) => Object.keys(row)),
      );
      if (unknown) return unknown;
      const ignore = request.headers.get("prefer")?.includes("resolution=ignore-duplicates");
      for (const row of incoming) {
        const at = this.rows[table].findIndex(
          (stored) => this.keyOf(table, stored) === this.keyOf(table, row),
        );
        if (at === -1)
          this.rows[table].push(
            this.stamp(table === "decks" ? { publication: "private", ...row } : row),
          );
        else if (!ignore) this.rows[table][at] = this.stamp(row);
      }
      return new HttpResponse(null, { status: 201 });
    }),
    http.patch(`${supabaseUrl}/rest/v1/:table`, async ({ request, params }) => {
      const { table } = params;
      if (!isTable(table)) return HttpResponse.json({}, { status: 404 });
      const refused = await this.gate(table);
      if (refused) return refused;
      this.requests.push(`PATCH ${table}`);
      const body = (await request.json()) as Row;
      const url = new URL(request.url);
      const unknown = unknownColumn(table, [
        ...Object.keys(body),
        ...namedColumns(url.searchParams),
      ]);
      if (unknown) return unknown;
      const allowed = updatable[table];
      if (allowed && Object.keys(body).some((column) => !allowed.includes(column))) {
        return HttpResponse.json({ code: "42501", message: "permission denied" }, { status: 403 });
      }
      const malformed = malformedUuid(url.searchParams);
      if (malformed) return malformed;
      const written: Row[] = [];
      for (const row of matching(this.rows[table], url.searchParams)) {
        const at = this.rows[table].indexOf(row);
        // The server's trigger keeps `publication` with `visibility`: a deck made private is.
        const kept =
          table === "decks" && body.visibility === "private" && row.publication !== "refused"
            ? { publication: "private" }
            : {};
        const next = this.stamp({ ...row, ...body, ...kept });
        this.rows[table][at] = next;
        written.push(next);
      }
      return returned(request, written);
    }),
    http.delete(`${supabaseUrl}/rest/v1/:table`, async ({ request, params }) => {
      const { table } = params;
      if (!isTable(table)) return HttpResponse.json({}, { status: 404 });
      const refused = await this.gate(table);
      if (refused) return refused;
      this.requests.push(`DELETE ${table}`);
      const url = new URL(request.url);
      const unknown = unknownColumn(table, namedColumns(url.searchParams));
      if (unknown) return unknown;
      const malformed = malformedUuid(url.searchParams);
      if (malformed) return malformed;
      const removed = matching(this.rows[table], url.searchParams);
      this.rows[table] = this.rows[table].filter((row) => !removed.includes(row));
      return returned(request, removed);
    }),
  ];
}
