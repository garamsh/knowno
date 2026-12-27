import { createHash } from "node:crypto";

import Link from "next/link";
import { notFound } from "next/navigation";

import { buttonClass } from "@/design/button";

import {
  audioLength,
  audioOf,
  type Content,
  describeContent,
  faceLength,
  holdsBlank,
  type LibraryFailure,
  readDeckList,
  ReadFailure,
  readLibrary,
  SideText,
  spokenCells,
  WholeCells,
} from "@/features/decks";
import {
  type CardStates,
  countDay,
  dateAfter,
  dayPlanOf,
  dayStateOf,
  grassBefore,
  firstGoalDay,
  keepGoals,
  leftOf,
  newCards,
  readToday,
  readyServerEngine,
  repeatAt,
  sessionMinutes,
  studyDateOf,
  studyDecks,
  studyHref,
  StudyScreen,
  studyReturn,
} from "@/features/study";

import { StudySkeleton } from "./study-skeleton";

/**
 * Opens a session over the decks [searchParams] names: reads their cards, their states and
 * today's answers on the server and selects the cards left today, through today's list, and the
 * new cards past them, and counts what the other decks hold of today, which the finished screen
 * tells.
 * Decks that do not exist, and ids that name no deck, are left out; with none left, the page is
 * not found.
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
  const [read, whole, today] = await Promise.all([
    readLibrary(named),
    readDeckList(),
    readToday({ streak: true, week: true }),
  ]);
  if ("failure" in read) return <Failure failure={read.failure} back={back} />;
  if ("failure" in whole) return <Failure failure={whole.failure} back={back} />;
  if ("failure" in today) return <Failure failure={today.failure} back={back} />;
  if (!read.library.decks.some((deck) => named.includes(deck.id))) notFound();

  // Each sound plays from the address the read signed (ADR 0112, ADR 0163).
  const sounds = (blocks: Content[]) =>
    audioOf(blocks).map((sound) => ({
      media: sound.media,
      length: audioLength(sound.durationMs),
      url: sound.url ?? null,
    }));

  // Each side's text, and a whole card's faces, for the client, which cannot import decks' entry
  // point.
  const cards = read.library.cards.map(({ cells, ...card }) => ({
    ...card,
    frontLength: faceLength(card.front),
    text: {
      front: describeContent(card.front),
      back: holdsBlank(cells) ? spokenCells(cells, true) : describeContent(card.back),
    },
    ...(holdsBlank(cells) && {
      whole: {
        spokenFront: spokenCells(cells, false),
        empty: <WholeCells cells={cells} revealed={false} studied />,
        filled: <WholeCells cells={cells} revealed studied />,
      },
    }),
    // A senses block's labels and a photo with no box are drawn as decks draws a side.
    ...([...card.front, ...card.back].some(
      (block) => block.kind === "senses" || block.kind === "image",
    ) && {
      sides: {
        front: <SideText blocks={card.front} photos />,
        back: <SideText blocks={card.back} photos />,
      },
    }),
    ...(audioOf([...card.front, ...card.back]).length > 0 && {
      sounds: { front: sounds(card.front), back: sounds(card.back) },
    }),
  }));
  const {
    day,
    answers,
    history,
    studiedMs,
    states,
    readAt,
    load,
    dailyMinutes,
    model,
    week,
    studied,
  } = today.today;
  // A signed address differs on every read of the same card.
  const version = createHash("sha256")
    .update(
      JSON.stringify([dailyMinutes, read.library.cards], (key, value: unknown) =>
        key === "url" ? undefined : value,
      ),
    )
    .digest("base64");
  const ids = new Set(cards.map((card) => card.id));
  const own = answers.filter((answer) => ids.has(answer.cardId));
  // Today's list keeps a card answered "모른다" every time today, which its state no longer makes due.
  const engine = await readyServerEngine();
  if ("failure" in engine) return <Failure failure={engine.failure} back={back} />;
  const plan = dayPlanOf(cards, states, day, own);
  // The day's goal is over every deck, whichever ones are studied (ADR 0331).
  const date = studyDateOf(day.start, today.today.timeZone);
  const every = dayPlanOf(whole.library.cards, states, day, answers);
  const goals = await keepGoals(today.today, whole.library.cards, every);
  if ("failure" in goals) return <Failure failure={goals.failure} back={back} />;
  // What the other decks hold of today.
  const others = answers.filter((answer) => !ids.has(answer.cardId));
  const left = Math.max(0, leftOf(every) - leftOf(plan));
  const fresh = Math.max(0, countDay(every, states).fresh - countDay(plan, states).fresh);
  const taken = new Set([...plan.selected.cards, ...plan.relearn].map((card) => card.id));
  // The cards done today that the day may show again; the page sends no other of them.
  const known = cards.filter(({ id }) => {
    const given = history[id] ?? [];
    return (
      plan.done.has(id) &&
      (given.at(-1)?.answer === "dontKnow" || repeatAt(undefined, given, day, model) !== null)
    );
  });
  const more = [
    ...plan.selected.waiting,
    ...newCards(cards, states).filter((card) => !taken.has(card.id)),
  ];
  // The day's last answer, shown in the previous card's place until the session's first.
  const last = own.reduce<(typeof own)[number] | undefined>(
    (latest, answer) => (latest && latest.reviewedAt > answer.reviewedAt ? latest : answer),
    undefined,
  );
  const lastCard = last && cards.find((card) => card.id === last.cardId);
  // The state of every card the session may write, and of every card answered today, which the
  // session's count reads.
  const before: CardStates = {};
  const written = [...taken, ...more.map(({ id }) => id), ...own.map(({ cardId }) => cardId)];
  for (const id of written) {
    const state = states[id];
    if (state) before[id] = state;
  }
  return (
    <StudyScreen
      // "이어서 학습" opens the page over other decks, a session of its own.
      key={named.join()}
      back={back}
      every={studyHref(whole.library.decks.map((deck) => deck.id))}
      loading={<StudySkeleton />}
      plan={{
        startedAt: readAt,
        version,
        day: { start: day.start, end: day.end },
        queue: {
          cards: plan.selected.cards,
          fresh: plan.selected.fresh,
          backlog: plan.selected.backlog,
        },
        relearn: plan.relearn,
        known,
        history: Object.fromEntries(own.map(({ cardId }) => [cardId, history[cardId]])),
        resumed: plan.done.size > 0,
        earlier: last && lastCard ? { card: lastCard, answer: last.answer } : null,
        more,
        extra: [...plan.extra],
        before,
        model,
        pace: load.pace,
        dailyMinutes,
        goal:
          date < firstGoalDay
            ? null
            : {
                day: date,
                done: every.done.size - plan.done.size,
                total: every.done.size + leftOf(every),
              },
        today: {
          answers: own.map(({ cardId, answer, reviewedAt, durationMs }) => ({
            cardId,
            answer,
            reviewedAt,
            durationMs,
          })),
          studiedMs,
          met: goals.kept.met,
          streakBefore: goals.kept.streakBefore,
          weekBefore: week.slice(0, -1).map(({ date: at, cards }, index) => ({
            date: at,
            state: dayStateOf(
              goals.kept.goals.get(dateAfter(date, index + 1 - week.length)),
              cards > 0,
            ),
          })),
          grassBefore: grassBefore(goals.kept.goals, studied, date),
          date: Date.parse(date),
        },
        elsewhere: {
          cards: new Set(others.map(({ cardId }) => cardId)).size,
          timeSpentMs: others.reduce((sum, { durationMs }) => sum + durationMs, 0),
          left: { cards: left, minutes: sessionMinutes(left - fresh, fresh, load.pace) },
        },
        unfinished: leftOf(every) > 0 && !(date >= firstGoalDay && goals.kept.met),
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
