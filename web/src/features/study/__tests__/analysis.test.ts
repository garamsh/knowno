import { readFileSync } from "node:fs";
import path from "node:path";

import { describe, expect, it } from "vitest";

import type { CardId } from "@/features/decks";

import { analyse, type AnalysisAnswer, type AnalysisCard } from "../analysis";
import type { CardProgress } from "../overview";

type Case = {
  name: string;
  now: string;
  /** Asia/Seoul where absent. */
  timeZone?: string;
  cards: {
    id: string;
    count?: number;
    deck: string;
    progress: CardProgress;
    recall?: number;
    due?: string;
  }[];
  series: { card: string; from: string; answers: string }[];
  answers: { card: string; at: string; know: boolean; seconds: number }[];
  expect: { studied: Record<string, unknown> };
};

const file = path.join(
  import.meta.dirname,
  "../../../../../supabase/fixtures/study-day/analysis.json",
);
const { cases } = JSON.parse(readFileSync(file, "utf8")) as { cases: Case[] };

const day = 86_400_000;
const date = (at: number) => new Date(at).toISOString().slice(0, 10);
const seoulDate = (at: number) => date(at + 9 * 3_600_000);

function cardsOf(spec: Case): AnalysisCard[] {
  return spec.cards.flatMap((card) =>
    Array.from({ length: card.count ?? 1 }, (_, index) => ({
      id: (card.count === undefined ? card.id : `${card.id}-${String(index + 1)}`) as CardId,
      deckId: card.deck,
      progress: card.progress,
      ...(card.recall === undefined ? {} : { recall: card.recall }),
      ...(card.due === undefined ? {} : { due: Date.parse(card.due) }),
    })),
  );
}

function answersOf(spec: Case): AnalysisAnswer[] {
  const series = spec.series.flatMap(({ card, from, answers }) =>
    Array.from(answers).flatMap((letter, index) =>
      letter === "."
        ? []
        : [
            {
              cardId: card as CardId,
              know: letter === "k",
              reviewedAt: Date.parse(`${from}T12:00:00+09:00`) + index * day,
              durationMs: 5000,
            },
          ],
    ),
  );
  return [
    ...series,
    ...spec.answers.map(({ card, at, know, seconds }) => ({
      cardId: card as CardId,
      know,
      reviewedAt: Date.parse(at),
      durationMs: seconds * 1000,
    })),
  ];
}

describe("the 분석 page's numbers, from the fixture the app is tested on", () => {
  it.each(cases)("$name", (spec) => {
    const analysis = analyse(
      cardsOf(spec),
      answersOf(spec),
      Date.parse(spec.now),
      spec.timeZone ?? "Asia/Seoul",
    );
    const { suggestion } = analysis;

    expect({
      stuck: analysis.stuck.map(({ deckId, reviews, known }) => ({ deck: deckId, reviews, known })),
      judged: analysis.judged,
      wrong: analysis.wrong.map(({ cardId, days, last }) => ({
        card: cardId,
        days,
        last: seoulDate(last),
      })),
      remembered: analysis.remembered,
      reviewed: analysis.reviewed,
      mastered: analysis.mastered,
      learning: analysis.learning,
      fresh: analysis.fresh,
      fading: analysis.fading,
      upcoming: analysis.upcoming.map((entry) => entry.cards),
      studied: Object.fromEntries(
        Object.keys(spec.expect.studied).flatMap((key) => {
          const entry = analysis.studied.get(Date.parse(`${key}T00:00:00Z`));
          return entry ? [[key, { cards: entry.cards, seconds: entry.timeMs / 1000 }]] : [];
        }),
      ),
      weekSeconds: analysis.weekTimeMs / 1000,
      lastWeekSeconds: analysis.lastWeekTimeMs === null ? null : analysis.lastWeekTimeMs / 1000,
      firstAnswer: analysis.firstAnswer === null ? null : date(analysis.firstAnswer),
      firstWeek: analysis.firstWeek,
      suggestion: suggestion && {
        stuck: suggestion.stuck,
        busy: suggestion.busy === null ? null : date(suggestion.busy),
      },
    }).toEqual(spec.expect);
  });
});
