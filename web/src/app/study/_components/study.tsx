import { createHash } from "node:crypto";

import Link from "next/link";
import { notFound } from "next/navigation";

import { buttonClass } from "@/design/button";

import { type LibraryFailure, readDeckList, ReadFailure, readLibrary } from "@/features/decks";
import {
  dayCountOf,
  examOrderOf,
  knownCardsOf,
  firstGoalDay,
  keepGoals,
  readToday,
  readyServerEngine,
  repeatAt,
  statesOf,
  studyDateOf,
  studyDecks,
  StudyScreen,
  studyReturn,
  readDayProgress,
  readExamToday,
  readLatestAnswers,
  upcomingPage,
} from "@/features/study";

import { readMoreCards } from "./read-more";
import { studyCards } from "./study-cards";
import { StudySkeleton } from "./study-skeleton";

/**
 * Opens a session over the decks [searchParams] names: reads their cards, their states and
 * today's answers on the server, sends the first cards to study of them, and counts today's goal
 * over every deck. Decks that do not exist, and ids that name no deck, are left out; with none
 * left, the page is not found.
 */
export async function Study({
  searchParams,
}: {
  searchParams: Promise<Record<string, string | string[] | undefined>>;
}) {
  const { decks, from } = await searchParams;
  const named = studyDecks(decks);
  if (named.length === 0) notFound();
  const back = studyReturn(from, named);
  const [read, whole, today, stored] = await Promise.all([
    readLibrary(named),
    readDeckList(),
    readToday({ streak: true, week: true }),
    readLatestAnswers(),
  ]);
  if ("failure" in read) return <Failure failure={read.failure} back={back} />;
  if ("failure" in whole) return <Failure failure={whole.failure} back={back} />;
  if ("failure" in today) return <Failure failure={today.failure} back={back} />;
  if ("failure" in stored) return <Failure failure={stored.failure} back={back} />;
  if (!read.library.decks.some((deck) => named.includes(deck.id))) notFound();

  const cards = studyCards(read.library.cards);
  const { day, answers, history, states, readAt, model, timeZone } = today.today;
  // A signed address differs on every read of the same card.
  const version = createHash("sha256")
    .update(
      JSON.stringify(read.library.cards, (key, value: unknown) =>
        key === "url" ? undefined : value,
      ),
    )
    .digest("base64");
  const ids = new Set(cards.map((card) => card.id));
  const own = answers.filter((answer) => ids.has(answer.cardId));
  // Of the decks the session leaves out, for the day's goal over every deck.
  const elsewhere = dayCountOf(answers.filter((answer) => !ids.has(answer.cardId)));
  const engine = await readyServerEngine();
  if ("failure" in engine) return <Failure failure={engine.failure} back={back} />;
  // The day's goal is over every deck, whichever ones are studied (ADR 0331).
  const date = studyDateOf(day.start, timeZone);
  const exam = await readExamToday(today.today);
  const progress = readDayProgress(today.today, whole.library.cards, exam);
  // The day's own answers are read with its states, so they stand over those read beside them.
  const latest = new Map(stored.latest);
  for (const { cardId, answer, reviewedAt } of answers) {
    latest.set(cardId, { answer, at: reviewedAt });
  }
  const every = whole.library.cards.map(({ id }) => id);
  const knowing = knownCardsOf(every, { latest, due: states, start: day.start, end: day.end });
  const unknownAhead = every.filter((id) => (states[id]?.due ?? 0) >= day.end && !knowing.has(id));
  // A session over notes of the user's choosing keeps its own order, an exam or none.
  const ordering =
    exam && whole.library.decks.every(({ id }) => named.includes(id))
      ? examOrderOf(exam, day.end, timeZone)
      : null;
  const page = upcomingPage(
    cards,
    states,
    day,
    own,
    readAt,
    new Set(),
    progress.head.fresh,
    ordering,
  );
  const goals = await keepGoals(today.today, progress);
  if ("failure" in goals) return <Failure failure={goals.failure} back={back} />;
  // The cards known today that the day may show again; the page sends no other of them.
  const answered = new Set(own.map(({ cardId }) => cardId));
  const missed = new Set(page.missed.map((card) => card.id));
  const known = cards.filter(({ id }) => {
    if (!answered.has(id) || missed.has(id)) return false;
    const given = history[id] ?? [];
    return given.at(-1)?.answer === "dontKnow" || repeatAt(undefined, given, day, model) !== null;
  });
  // The day's last answer, shown in the previous card's place until the session's first.
  const last = own.reduce<(typeof own)[number] | undefined>(
    (latest, answer) => (latest && latest.reviewedAt > answer.reviewedAt ? latest : answer),
    undefined,
  );
  const lastCard = last && cards.find((card) => card.id === last.cardId);
  const queue = [...page.due, ...page.fresh];
  const lastAnswers = new Map(answers.map(({ cardId, answer }) => [cardId, answer]));
  const noteOnly =
    named.length === 1 &&
    whole.library.cards.some(({ id }) => !ids.has(id) && lastAnswers.get(id) !== "know");
  return (
    <StudyScreen
      // "이어서 학습" opens the page over other decks, a session of its own.
      key={named.join()}
      back={back}
      nextCards={readMoreCards.bind(null, named)}
      loading={<StudySkeleton />}
      plan={{
        startedAt: readAt,
        cardless: cards.length === 0,
        version,
        day: { start: day.start, end: day.end },
        queue: { cards: queue, fresh: page.fresh.length, backlog: page.backlog },
        more: page.early,
        unsent: page.unsent,
        unsentDue: page.unsentDue,
        relearn: page.missed,
        known,
        history: Object.fromEntries(own.map(({ cardId }) => [cardId, history[cardId]])),
        earlier: last && lastCard ? { card: lastCard, answer: last.answer } : null,
        // The state of every card the session may write, and of every card answered today.
        before: statesOf(states, [...queue, ...page.early, ...page.missed, ...known, ...own]),
        model,
        target: {
          cards: progress.goal,
          reviews: progress.reviews,
          reviewsDue: progress.due,
          head: progress.head,
        },
        ...(ordering && { examDecks: ordering.deckIds }),
        goalDay: date < firstGoalDay ? null : date,
        today: {
          answers: own.map(({ cardId, answer, reviewedAt, durationMs }) => ({
            cardId,
            answer,
            reviewedAt,
            durationMs,
          })),
          met: goals.kept.met,
        },
        elsewhere: { drawn: elsewhere.drawn.size, finished: elsewhere.finished.size },
        cards: whole.library.cards.length,
        knowing: { count: knowing.size, unknownAhead },
        ...(noteOnly && { note: named[0] }),
      }}
    />
  );
}

/**
 * The decks' read failure, with "그만하기" to [back], where the session was opened from, since no
 * shell surrounds the page.
 */
function Failure({ failure, back }: { failure: LibraryFailure; back: string }) {
  return (
    <main className="mx-auto flex min-h-dvh w-full max-w-3xl flex-col gap-4 px-gutter py-6">
      <ReadFailure failure={failure} />
      <Link href={back} className={`${buttonClass("secondary")} self-start`}>
        그만하기
      </Link>
    </main>
  );
}
