import "server-only";

import {
  type CardEntry,
  type CardId,
  type Deck,
  type DeckId,
  describeContent,
  type LibraryFailure,
  readDeckList,
  readLibrary,
} from "@/features/decks";
import { requestTimeoutMs, type ServerFailure } from "@/supabase/failure";
import { field } from "@/supabase/row";
import { selectAll } from "@/supabase/select-all";
import { createClient } from "@/supabase/server";
import { readUserId } from "@/supabase/session";

import { analyse, type Analysis, type AnalysisAnswer, type AnalysisCard } from "./analysis";
import { parseAnswers, readModels, stateOf } from "./card-memories";
import { type AheadCard, daysAhead } from "./days-ahead";
import { readDayProgress } from "./day-progress";
import { type ModelChange, readyServerEngine, recallAt, scheduleOf } from "./engine-server";
import { type DeckProgress, deckProgress, progressOf } from "./overview";
import { type CardStates, studyDateOf } from "./queue";
import { readExamToday } from "./read-exam";
import { readToday } from "./read-today";
import { bestStreakOf, dayStates, parseGoal, streakOf } from "./study-days";
import type { DayGoal } from "./study-goals";
import { dueCards } from "./study-order";

/** A note the 분석 page names, with its cards counted. */
export type AnalysisNote = { deck: Deck; progress: DeckProgress };

/** A card often missed: its two sides in words, and on how many days it was missed. */
export type WrongRow = { id: CardId; front: string; back: string; days: number };

/**
 * What the 분석 page shows, read in the zone the browser names in its cookie: its [Analysis], the
 * notes it names by id, the cards often missed with their content, today's study day as a calendar
 * date at midnight UTC, and the current and best streaks.
 */
export type AnalysisRead = {
  analysis: Analysis;
  notes: Map<string, AnalysisNote>;
  wrong: WrongRow[];
  /** Whether there is a live card to study. */
  hasCards: boolean;
  today: number;
  streak: number;
  bestStreak: number;
};

/**
 * Reads the signed-in user's [AnalysisRead]: the decks and their cards, every answer and the
 * account's models, each card's memory computed from its answers through the engine on the server
 * (ADR 0047, ADR 0319); or a server failure, or `unreadable` for a row this version cannot read. A
 * card whose answers the engine refuses counts as new.
 */
export async function readAnalysis(): Promise<
  { read: AnalysisRead; cards: CardEntry[] } | { failure: LibraryFailure }
> {
  const supabase = await createClient();
  const session = await readUserId(supabase);
  if ("failure" in session) return session;
  const [library, answered, goals, ran, engine, studyDay] = await Promise.all([
    readDeckList(),
    readAnswers(supabase),
    readGoals(supabase, session.userId),
    readModels(supabase, session.userId),
    readyServerEngine(),
    readToday(),
  ]);
  if ("failure" in library) return library;
  if ("failure" in answered) return answered;
  if ("failure" in goals) return goals;
  if ("failure" in ran) return ran;
  if ("failure" in engine) return engine;
  if ("failure" in studyDay) return studyDay;
  const { day, readAt: now, timeZone } = studyDay.today;

  const states: CardStates = {};
  const recalls = new Map<CardId, number>();
  const reviewed: AheadCard[] = [];
  const live = new Set(library.library.cards.map((card) => card.id));
  for (const [cardId, { records }] of answered.cards) {
    if (!live.has(cardId)) continue;
    const memory = memoryOf(records, ran.models, now);
    if (!memory) continue;
    states[cardId] = memory.state;
    recalls.set(cardId, memory.recall);
    reviewed.push({ id: cardId, memory: memory.memory, due: memory.state.due });
  }
  const cards: AnalysisCard[] = library.library.cards.map(({ id, deckId }) => {
    const state = states[id];
    return {
      id,
      deckId,
      progress: progressOf(state),
      ...(state && { recall: recalls.get(id) }),
    };
  });
  const answers: AnalysisAnswer[] = [...answered.cards.values()].flatMap((card) => card.answers);
  const exam = await readExamToday(studyDay.today);
  const theirs = exam
    ? library.library.cards.filter((card) => exam.deckIds.includes(card.deckId))
    : [];
  const theirReviewed = new Set(theirs.flatMap(({ id }) => (states[id] ? [id] : [])));
  const ahead = daysAhead({
    cards: reviewed,
    left: dueCards(
      reviewed.map(({ id }) => id),
      states,
      studyDay.today.answers.filter(({ cardId }) => states[cardId]),
      day,
    ),
    before: studyDay.today.before,
    startedToday: studyDay.today.startedToday,
    unstarted: library.library.cards.length - reviewed.length,
    days: studyDay.today.daysBefore,
    model: studyDay.today.model,
    now,
    timeZone,
    studyMinutes: studyDay.today.studyTime?.chosen,
    ...(exam && {
      exam: {
        on: exam,
        cards: theirReviewed,
        unstarted: theirs.length - theirReviewed.size,
        head: readDayProgress(studyDay.today, library.library.cards, exam).head,
      },
    }),
  });
  const analysis = analyse(cards, answers, now, timeZone, ahead);

  const byDeck = new Map<DeckId, { id: CardId }[]>();
  for (const card of library.library.cards) {
    const held = byDeck.get(card.deckId);
    if (held) held.push(card);
    else byDeck.set(card.deckId, [card]);
  }
  const wrong = await readWrong(analysis, library.library.cards);
  if ("failure" in wrong) return wrong;

  const today = studyDateOf(day.start, timeZone);
  const studied = new Set(
    [...analysis.studied.keys()].map((date) => new Date(date).toISOString().slice(0, 10)),
  );
  const first = [today, ...studied, ...goals.goals.keys()].sort()[0] ?? today;
  const days = dayStates(goals.goals, studied, first, today);
  return {
    cards: library.library.cards,
    read: {
      analysis,
      notes: new Map(
        library.library.decks.map((deck) => [
          deck.id,
          { deck, progress: deckProgress(byDeck.get(deck.id) ?? [], states) },
        ]),
      ),
      wrong: wrong.wrong,
      hasCards: cards.length > 0,
      today: Date.parse(today),
      streak: streakOf(days),
      bestStreak: bestStreakOf(days),
    },
  };
}

/** The stored goals of the signed-in user by study day. */
async function readGoals(
  supabase: Awaited<ReturnType<typeof createClient>>,
  userId: string,
): Promise<{ goals: Map<string, DayGoal> } | { failure: ServerFailure | "unreadable" }> {
  const read = await selectAll((from, to, counted) =>
    supabase
      .from("study_goals")
      .select("day, goal, finished, met", counted ? { count: "exact" } : {})
      .eq("user_id", userId)
      .order("day")
      .range(from, to)
      .abortSignal(AbortSignal.timeout(requestTimeoutMs)),
  );
  if ("failure" in read) return read;
  const rows = read.rows.map(parseGoal);
  const goals = rows.flatMap((row) => (row ? [row] : []));
  if (goals.length !== rows.length) return { failure: "unreadable" as const };
  return { goals: new Map(goals.map((goal) => [goal.day, goal])) };
}

/** The cards [analysis] names as often missed, in its order, with their content. */
async function readWrong(
  analysis: Analysis,
  cards: readonly { id: CardId; deckId: DeckId }[],
): Promise<{ wrong: AnalysisRead["wrong"] } | { failure: LibraryFailure }> {
  if (analysis.wrong.length === 0) return { wrong: [] };
  const deckOf = new Map(cards.map((card) => [card.id, card.deckId]));
  const decks = new Set(analysis.wrong.flatMap(({ cardId }) => deckOf.get(cardId) ?? []));
  const read = await readLibrary([...decks]);
  if ("failure" in read) return read;
  const content = new Map(read.library.cards.map((card) => [card.id, card]));
  return {
    wrong: analysis.wrong.flatMap(({ cardId, days }) => {
      const card = content.get(cardId);
      return card
        ? [
            {
              id: cardId,
              front: describeContent(card.front),
              back: describeContent(card.back),
              days,
            },
          ]
        : [];
    }),
  };
}

type CardAnswers = {
  records: NonNullable<ReturnType<typeof parseAnswers>>;
  answers: AnalysisAnswer[];
};

/** Every answer of the signed-in user by card, `study_analysis_answers`. */
async function readAnswers(
  supabase: Awaited<ReturnType<typeof createClient>>,
): Promise<{ cards: Map<CardId, CardAnswers> } | { failure: ServerFailure | "unreadable" }> {
  const read = await selectAll((from, to, counted) =>
    supabase
      .rpc("study_analysis_answers", {}, counted ? { count: "exact" } : {})
      .order("card_id")
      .range(from, to)
      .abortSignal(AbortSignal.timeout(requestTimeoutMs)),
  );
  if ("failure" in read) return read;
  const cards = new Map<CardId, CardAnswers>();
  for (const row of read.rows) {
    const cardId = field(row, "card_id");
    const records = parseAnswers(row);
    const durations = field(row, "durations");
    if (
      typeof cardId !== "string" ||
      !records ||
      !Array.isArray(durations) ||
      durations.length !== records.length
    ) {
      return { failure: "unreadable" };
    }
    const answers: AnalysisAnswer[] = [];
    for (const [index, { answer, at }] of records.entries()) {
      const durationMs: unknown = durations[index];
      if (typeof durationMs !== "number") return { failure: "unreadable" };
      answers.push({
        cardId: cardId as CardId,
        know: answer === "know",
        reviewedAt: Number(at) * 1000,
        durationMs,
      });
    }
    cards.set(cardId as CardId, { records, answers });
  }
  return { cards };
}

/** The state, the memory and the probability of recall at [now] the answers [records] give, or null. */
function memoryOf(records: CardAnswers["records"], models: ModelChange[], now: number) {
  const scheduled = scheduleOf(records, models);
  if ("error" in scheduled || !scheduled.schedule) return null;
  const recall = recallAt(scheduled.schedule.memory, now);
  if (!("recall" in recall)) return null;
  return {
    state: stateOf(scheduled.schedule),
    memory: scheduled.schedule.memory,
    recall: recall.recall,
  };
}
