import "server-only";

import type { CardId } from "@/features/decks";
import { classifyFailure, requestTimeoutMs, type ServerFailure } from "@/supabase/failure";
import { field, parseTime } from "@/supabase/row";
import { selectAll } from "@/supabase/select-all";
import type { createClient } from "@/supabase/server";

import {
  type FuzzedReviewRecord,
  type ModelChange,
  readyServerEngine,
  type Schedule,
  scheduleOf,
  toMilliseconds,
  toSeconds,
} from "./engine-server";
import type { CardState, CardStates } from "./queue";

// Each reviewed card's memory in `card_memories`, which is only ever computed from the card's
// answers and its account's models (ADR 0287).

type Supabase = Awaited<ReturnType<typeof createClient>>;

/** The most cards `stale_card_memories` returns, and the most memories one request stores. */
export const cardsPerRequest = 500;

/**
 * When each card of [userId] with an answer was last reviewed and is next due, leaving out deleted
 * cards, whose memories stay stored until they are purged, and the live cards of a deleted deck,
 * which no screen shows. It first computes again each memory that
 * does not cover its card's answers under the account's model. A card whose
 * answers the engine refuses keeps what is stored, or none. A memory the server does not store, as
 * a suspended account's, is computed again by the next read. Returns a server failure, or
 * `unreadable` for a row this version cannot read.
 */
export async function readCardStates(
  supabase: Supabase,
  userId: string,
): Promise<{ states: CardStates } | { failure: ServerFailure | "unreadable" }> {
  const refreshed = await refreshStaleMemories(supabase, userId);
  if ("failure" in refreshed) return refreshed;
  // Read after the stale cards, so a memory another request stored in between is not missed.
  const read = await selectAll((from, to, counted) =>
    supabase
      .from("card_memories")
      .select(
        "card_id, stability, stability_fast, difficulty, last_review, due, cards!inner(deleted_at, decks!inner(deleted_at))",
        counted ? { count: "exact" } : {},
      )
      .eq("user_id", userId)
      .is("cards.deleted_at", null)
      .order("card_id")
      .range(from, to)
      .abortSignal(AbortSignal.timeout(requestTimeoutMs)),
  );
  if ("failure" in read) return read;
  const states: CardStates = { ...refreshed.states };
  for (const row of read.rows) {
    const cardId = field(row, "card_id");
    const lastReview = parseTime(field(row, "last_review"));
    const due = parseTime(field(row, "due"));
    const stability = field(row, "stability");
    const stabilityFast = field(row, "stability_fast");
    const difficulty = field(row, "difficulty");
    if (
      typeof cardId !== "string" ||
      lastReview === null ||
      due === null ||
      typeof stability !== "number" ||
      typeof difficulty !== "number" ||
      (stabilityFast !== null && typeof stabilityFast !== "number")
    ) {
      return { failure: "unreadable" };
    }
    if (field(field(field(row, "cards"), "decks"), "deleted_at") !== null) {
      delete states[cardId as CardId];
    } else {
      states[cardId as CardId] ??= {
        lastReview,
        due,
        ...(stabilityFast !== null && { fsrs7: { stability, stabilityFast, difficulty } }),
      };
    }
  }
  return { states };
}

/**
 * Computes and stores the memory of every card `stale_card_memories` returns, reading each page on
 * from the last card of the one before, so a card that stays stale is met once. Returns what it
 * computed, stored or not. A failure keeps the pages stored before it, so the next read goes on
 * from them.
 */
async function refreshStaleMemories(
  supabase: Supabase,
  userId: string,
): Promise<{ states: CardStates } | { failure: ServerFailure | "unreadable" }> {
  const states: CardStates = {};
  let start: { models: ModelChange[]; revision: number } | undefined;
  let storing: Promise<boolean> = Promise.resolve(true);
  let after: string | null = null;
  for (;;) {
    const read = await supabase
      .rpc("stale_card_memories", { max_cards: cardsPerRequest, after_card_id: after })
      .abortSignal(AbortSignal.timeout(requestTimeoutMs));
    if (read.error) {
      await storing;
      return { failure: classifyFailure(read.error, read.status) };
    }
    const rows: unknown = read.data;
    if (!Array.isArray(rows)) return { failure: "unreadable" };
    if (rows.length === 0) break;
    if (!start) {
      const [ran, latest, engine] = await Promise.all([
        readModels(supabase, userId),
        readLatestRevision(supabase, userId),
        readyServerEngine(),
      ]);
      if ("failure" in ran) return ran;
      if ("failure" in latest) return latest;
      if ("failure" in engine) return engine;
      start = { models: ran.models, revision: latest.revision };
      // The page is read again, so that every answer changed after it has a later revision.
      continue;
    }
    const memories: MemoryRow[] = [];
    for (const row of rows) {
      const cardId = field(row, "card_id");
      if (typeof cardId !== "string") return { failure: "unreadable" };
      after = cardId;
      const answers = parseAnswers(row);
      const memory = answers && memoryOf(userId, cardId, answers, start.models);
      if (!memory) continue;
      memories.push(memory.row);
      states[cardId as CardId] = memory.state;
    }
    // Once the server refuses to store one page, no later page is sent.
    storing = storing.then((stored) => stored && storeMemories(supabase, memories));
    if (rows.length < cardsPerRequest) break;
  }
  if ((await storing) && start) {
    for (const cardId of await readChangedCards(supabase, userId, start.revision)) {
      if (states[cardId]) await refreshMemory(supabase, userId, cardId);
    }
  }
  return { states };
}

/** The most times `refreshMemory` computes a card whose answers change while it does. */
const refreshAttempts = 3;

/** The models of an account that never left FSRS-6, the one installed apps compute with. */
const fsrs6Alone: ModelChange[] = [{ since: 0n, model: "fsrs6" }];

/**
 * Computes the memory of [cardId] from every answer stored for it and stores it, and beside it the
 * `card_states` row installed apps read (ADR 0287), each whether or not the other is stored. It
 * does so again where an answer changed in between: a memory stored after a change it does not
 * hold is not listed as stale. A failure is logged and leaves the memory stale, which the next
 * `readCardStates` computes again, and the state as it was until the card's next answer.
 */
export async function refreshMemory(
  supabase: Supabase,
  userId: string,
  cardId: CardId,
): Promise<void> {
  for (let attempt = 0; attempt < refreshAttempts; attempt += 1) {
    const [read, ran, engine] = await Promise.all([
      selectAll((from, to, counted) =>
        supabase
          .from("reviews")
          .select("rating, reviewed_at, fuzz_factor, revision", counted ? { count: "exact" } : {})
          .eq("user_id", userId)
          .eq("card_id", cardId)
          .order("reviewed_at")
          .order("id")
          .range(from, to)
          .abortSignal(AbortSignal.timeout(requestTimeoutMs)),
      ),
      readModels(supabase, userId),
      readyServerEngine(),
    ]);
    if ("failure" in read || "failure" in ran || "failure" in engine) {
      console.error(`the memory of card ${cardId} was not computed`);
      return;
    }
    const answers = allParsed(read.rows, (row) =>
      parseAnswer(field(row, "rating"), field(row, "reviewed_at"), field(row, "fuzz_factor")),
    );
    const memory = answers && memoryOf(userId, cardId, answers, ran.models);
    const fsrs6 = answers && memoryOf(userId, cardId, answers, fsrs6Alone);
    const stored = await Promise.all([
      memory && storeMemories(supabase, [memory.row]),
      fsrs6 && storeState(supabase, fsrs6.row),
    ]);
    if (!stored.includes(true)) return;
    const latest = Math.max(...read.rows.map((row) => Number(field(row, "revision"))));
    const changed = await readChangedCards(supabase, userId, latest);
    if (!changed.includes(cardId)) return;
  }
}

/** The revision of [userId]'s answer stored or changed last, or 0 without one. */
async function readLatestRevision(
  supabase: Supabase,
  userId: string,
): Promise<{ revision: number } | { failure: ServerFailure | "unreadable" }> {
  const read = await supabase
    .from("reviews")
    .select("revision")
    .eq("user_id", userId)
    .order("revision", { ascending: false })
    .limit(1)
    .abortSignal(AbortSignal.timeout(requestTimeoutMs));
  if (read.error) return { failure: classifyFailure(read.error, read.status) };
  const revision: unknown = read.data.length === 0 ? 0 : field(read.data[0], "revision");
  return typeof revision === "number" ? { revision } : { failure: "unreadable" };
}

/**
 * The cards of [userId] with an answer stored or changed after [revision], each once; none, and
 * the failure logged, when they cannot be read.
 */
async function readChangedCards(
  supabase: Supabase,
  userId: string,
  revision: number,
): Promise<CardId[]> {
  const read = await selectAll((from, to, counted) =>
    supabase
      .from("reviews")
      .select("card_id", counted ? { count: "exact" } : {})
      .eq("user_id", userId)
      .gt("revision", revision)
      .order("revision")
      .range(from, to)
      .abortSignal(AbortSignal.timeout(requestTimeoutMs)),
  );
  if ("failure" in read) {
    console.error(`the answers changed since were not read: ${read.failure}`);
    return [];
  }
  return [...new Set(read.rows.map((row) => String(field(row, "card_id")) as CardId))];
}

/** Every change of model of [userId]'s account, oldest first; none for one on FSRS-7 alone. */
export async function readModels(
  supabase: Supabase,
  userId: string,
): Promise<{ models: ModelChange[] } | { failure: ServerFailure | "unreadable" }> {
  const read = await supabase
    .from("schedule_models")
    .select("since, model")
    .eq("user_id", userId)
    .order("since")
    .abortSignal(AbortSignal.timeout(requestTimeoutMs));
  if (read.error) return { failure: classifyFailure(read.error, read.status) };
  const models = allParsed(read.data, (row): ModelChange | null => {
    const since = parseTime(field(row, "since"));
    const model = field(row, "model");
    if (since === null || (model !== 6 && model !== 7)) return null;
    return { since: toSeconds(since), model: model === 6 ? "fsrs6" : "fsrs7" };
  });
  return models ? { models } : { failure: "unreadable" };
}

/**
 * The answers of a card as the server's functions return them, `ratings`, `reviewed_at` and
 * `fuzz_factors` side by side, or null when they do not parse.
 */
export function parseAnswers(row: unknown): FuzzedReviewRecord[] | null {
  const ratings = field(row, "ratings");
  const times = field(row, "reviewed_at");
  const factors = field(row, "fuzz_factors");
  if (!Array.isArray(ratings) || !Array.isArray(times) || !Array.isArray(factors)) return null;
  if (times.length !== ratings.length || factors.length !== ratings.length) return null;
  return allParsed(ratings, (rating, index) => parseAnswer(rating, times[index], factors[index]));
}

function parseAnswer(rating: unknown, time: unknown, factor: unknown): FuzzedReviewRecord | null {
  const reviewedAt = parseTime(time);
  if (rating !== "good" && rating !== "again") return null;
  if (reviewedAt === null || (factor !== null && typeof factor !== "number")) return null;
  return {
    answer: rating === "good" ? "know" : "dontKnow",
    at: toSeconds(reviewedAt),
    fuzzFactor: factor,
  };
}

/** Each of [values] parsed by [parse], or null when one does not parse. */
function allParsed<T>(
  values: readonly unknown[],
  parse: (value: unknown, index: number) => T | null,
): T[] | null {
  const parsed: T[] = [];
  for (const [index, value] of values.entries()) {
    const one = parse(value, index);
    if (one === null) return null;
    parsed.push(one);
  }
  return parsed;
}

/** A row of `card_memories` as this version stores it. */
type MemoryRow = {
  user_id: string;
  card_id: string;
  model: 6 | 7;
  stability: number;
  stability_fast: number | null;
  difficulty: number;
  last_review: string;
  due: string;
  review_count: number;
  updated_at: string;
};

/** The row and state [answers] give [cardId], or null without an answer or for refused ones. */
function memoryOf(
  userId: string,
  cardId: string,
  answers: FuzzedReviewRecord[],
  models: ModelChange[],
): { row: MemoryRow; state: CardState } | null {
  const scheduled = scheduleOf(answers, models);
  if ("error" in scheduled) {
    console.error(`the engine refused the answers of card ${cardId}: ${scheduled.error.kind}`);
    return null;
  }
  if (!scheduled.schedule) return null;
  const { memory } = scheduled.schedule;
  const state = stateOf(scheduled.schedule);
  return {
    state,
    row: {
      user_id: userId,
      card_id: cardId,
      model: memory.model === "fsrs6" ? 6 : 7,
      stability: memory.stability,
      stability_fast: memory.model === "fsrs7" ? memory.stabilityFast : null,
      difficulty: memory.difficulty,
      last_review: new Date(state.lastReview).toISOString(),
      due: new Date(state.due).toISOString(),
      review_count: answers.length,
      updated_at: new Date().toISOString(),
    },
  };
}

/** When a card of [schedule] was last reviewed and is next due, with its memory under FSRS-7. */
export function stateOf({ memory, due }: Schedule): CardState {
  return {
    lastReview: toMilliseconds(memory.lastReview),
    due: toMilliseconds(due),
    ...(memory.model === "fsrs7" && {
      fsrs7: {
        stability: memory.stability,
        stabilityFast: memory.stabilityFast,
        difficulty: memory.difficulty,
      },
    }),
  };
}

/** Stores [memories], and returns whether the server did; a refusal is logged. */
async function storeMemories(supabase: Supabase, memories: MemoryRow[]): Promise<boolean> {
  if (memories.length === 0) return true;
  const { error, status } = await supabase
    .from("card_memories")
    .upsert(memories, { onConflict: "user_id,card_id" })
    .abortSignal(AbortSignal.timeout(requestTimeoutMs));
  if (!error) return true;
  console.error(`card memories were not stored: ${classifyFailure(error, status)}: ${error.code}`);
  return false;
}

/** Stores [memory], an FSRS-6 one, as its card's `card_states` row, and returns as `storeMemories`. */
async function storeState(supabase: Supabase, memory: MemoryRow): Promise<boolean> {
  const { user_id, card_id, stability, difficulty, last_review, due, updated_at } = memory;
  const { error, status } = await supabase
    .from("card_states")
    .upsert(
      { user_id, card_id, stability, difficulty, last_review, due, updated_at },
      { onConflict: "user_id,card_id" },
    )
    .abortSignal(AbortSignal.timeout(requestTimeoutMs));
  if (!error) return true;
  console.error(`a card state was not stored: ${classifyFailure(error, status)}: ${error.code}`);
  return false;
}
