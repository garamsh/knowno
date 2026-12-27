import Link from "next/link";
import type { ReactNode } from "react";

import {
  type ChatLine,
  ChatBubble,
  chatOffered,
  readOwner,
  ReadyBubble,
} from "@/features/assistant";
import {
  type Deck,
  FirstNoteButton,
  type LibraryFailure,
  ReadFailure,
  readDeckList,
} from "@/features/decks";
import {
  countDay,
  dateAfter,
  dayPlanOf,
  dayStateOf,
  grassBefore,
  grassWith,
  firstGoalDay,
  keepGoals,
  nextReviewOf,
  readToday,
  readyServerEngine,
  sessionMinutes,
  StreakDays,
  studyDateOf,
  studyHref,
  todayState,
} from "@/features/study";

import { Mascot, type MascotExpression } from "@/design/brand";
import { buttonClass } from "@/design/button";

import { EnterLink } from "./enter-link";
import { HomeGrass } from "@/design/home-grass";
import {
  homeFrame,
  homeGrass,
  homeGround,
  homeGroundRoom,
  homeMascot,
  homeMascotRoom,
  homeSky,
  homeWords,
} from "@/design/home-frame";
import { HomeScene } from "@/design/home-scene";
import { sceneClear } from "@/design/home-scene-clear";
import { ProfileButton, readInitial } from "./profile-button";
import { SkyThemeColor } from "@/design/sky-theme-color";

/** Noon of the study day starting at [start], which names its calendar date in any zone. */
const noon = (start: number) => start + 12 * 3_600_000;

/**
 * 홈, read on the server, as the phone draws it: one screen of the sky over the ground. In the sky
 * the app's name and the profile button, then the day's words, over a hill with the mascot on its
 * crest; on the ground the streak over the last seven study days and the one action. With cards
 * left, "오늘", their count and minutes and 시작 under the thinking mascot; in a backlog that
 * leaves no room for a new card, the backlog's words and 시작; with the day done, "오늘", "다 했어요" and the cards done today, or the
 * next review where none was due, under the sleepy mascot, and 학습하기; with notes but no card, how
 * to start, and no streak; with no note, how to start. A day that cannot be counted puts why in
 * the streak's place over 시작. With a failed read of the notes, why. From 1024 px the side
 * menu's lockup draws the app's name, so 홈's is read and not drawn.
 */
export async function Today() {
  const [read, today, initial, owner] = await Promise.all([
    readDeckList(),
    readToday({ streak: true, week: true }),
    readInitial(),
    readOwner(),
  ]);
  if ("failure" in read) {
    return (
      <>
        <h1 className="text-title lg:sr-only">알아몰라</h1>
        <ReadFailure failure={read.failure} />
      </>
    );
  }
  const { decks, cards } = read.library;
  if (decks.length === 0) {
    return (
      <Home
        initial={initial}
        owner={owner}
        mascot="thinking"
        line="other"
        words={<Title>첫 노트를 만들어 볼까요?</Title>}
        actions={
          chatOffered ? (
            <Link href="/assistant" className={`${buttonClass("primary", "cta")} w-full`}>
              말랑이와 첫 노트 만들기
            </Link>
          ) : (
            <FirstNoteButton />
          )
        }
      />
    );
  }
  const href = studyHref(decks.map((deck) => deck.id));
  const counted = (failure: LibraryFailure) => (
    <Home
      initial={initial}
      owner={owner}
      mascot="thinking"
      line="other"
      words={
        <h2 id="hero-title" className="sr-only">
          오늘 할 카드
        </h2>
      }
      ground={
        <div className="w-full rounded-row bg-surface p-4">
          <ReadFailure failure={failure} />
        </div>
      }
      actions={<EnterLink href={href} label="시작" />}
    />
  );
  // With notes but no card in any, how to start rather than a finished day, and no streak.
  if (cards.length === 0) {
    return (
      <Home
        initial={initial}
        owner={owner}
        mascot="thinking"
        line="other"
        words={<Title>첫 카드를 만들어 볼까요?</Title>}
        actions={<AddCards decks={decks} />}
      />
    );
  }
  if ("failure" in today) return counted(today.failure);
  // Today's list places the cards, as the study page and the phone do, so the counts agree.
  const engine = await readyServerEngine();
  if ("failure" in engine) return counted(engine.failure);
  const { day, states, load, answers, timeZone, week } = today.today;
  const plan = dayPlanOf(cards, states, day, answers);
  const answered = answers.length > 0;
  const reads = await keepGoals(today.today, cards, plan);
  // A goal not kept now is kept by the next page that reads the day.
  const kept =
    "failure" in reads
      ? { goals: new Map<string, never>(), streakBefore: today.today.streakBefore, met: false }
      : reads.kept;
  const count = countDay(plan, states);
  const total = count.review + count.fresh;
  const date = studyDateOf(day.start, timeZone);
  const now = todayState(plan, answered, date >= firstGoalDay && kept.met);
  const streak = kept.streakBefore + (kept.met || now === "met" ? 1 : 0);
  const grass = grassWith(grassBefore(kept.goals, today.today.studied, date), now);
  const stored = Object.values(states).flatMap((state) => (state ? [state] : []));
  const streakDays = (
    <StreakDays
      streak={streak}
      week={week.map(({ date: at, cards: studied }, index) => ({
        date: at,
        state:
          index === week.length - 1
            ? now
            : dayStateOf(kept.goals.get(dateAfter(date, index + 1 - week.length)), studied > 0),
      }))}
    />
  );

  if (total === 0) {
    const studied = new Set(answers.map((answer) => answer.cardId)).size;
    const next = nextReviewOf(stored, day, timeZone);
    const nextDay =
      next &&
      (next.after === 1
        ? "내일"
        : new Intl.DateTimeFormat("ko-KR", { weekday: "long", timeZone }).format(
            noon(day.start) + next.after * 86_400_000,
          ));
    return (
      <Home
        initial={initial}
        owner={owner}
        mascot="sleepy"
        line="done"
        words={
          <>
            <Figure words>다 했어요</Figure>
            {/* The cards done today, or, where none was due, the next review. */}
            <Line>
              {studied > 0
                ? `${String(studied)}장`
                : next && nextDay
                  ? `다음 복습은 ${nextDay} · ${String(next.cards)}장, 약 ${String(sessionMinutes(next.cards, 0, load.pace))}분`
                  : "앞으로 7일 동안 복습할 카드가 없어요"}
            </Line>
          </>
        }
        ground={streakDays}
        grass={grass}
        actions={<EnterLink href={href} label="학습하기" variant="secondary" />}
      />
    );
  }

  return (
    <Home
      initial={initial}
      owner={owner}
      mascot="thinking"
      line="cards"
      words={
        // A backlog that fills the day; with new cards to take, the day's count.
        count.backlog && count.fresh === 0 ? (
          <>
            <Title>다시 시작하면 돼요</Title>
            <Line>밀린 복습 {total}장을 급한 것부터 해요. 새 카드는 잠시 쉬어요.</Line>
          </>
        ) : (
          <>
            <Figure>{total}장</Figure>
            <Line id="hero-time">
              약 {sessionMinutes(count.review, count.fresh, load.pace)}분이면 끝나요
            </Line>
          </>
        )
      }
      ground={streakDays}
      grass={grass}
      actions={<EnterLink href={href} label="시작" />}
    />
  );
}

/** The sky's heading in the title's size. */
function Title({ children }: { children: ReactNode }) {
  return (
    <h2 id="hero-title" {...sceneClear} className="text-title break-keep">
      {children}
    </h2>
  );
}

/** The sky's heading: "오늘" over today's count, a large figure, or [words] in its place, that the day is done. */
function Figure({ words = false, children }: { words?: boolean; children: ReactNode }) {
  return (
    <h2 id="hero-title" {...sceneClear} className="flex flex-col items-center">
      <span className="text-label">오늘</span>{" "}
      <span
        className={`font-display tabular-nums break-keep ${words ? "text-hero-words" : "text-hero-figure"}`}
      >
        {children}
      </span>
    </h2>
  );
}

/** The sky's line under its heading. */
function Line({ id, children }: { id?: string; children: ReactNode }) {
  return (
    <p id={id} {...sceneClear} className="text-body-strong break-keep">
      {children}
    </p>
  );
}

/**
 * With notes but no card, the one way to cards: with one note, "카드 추가", which opens it with its
 * 카드 추가 sheet up; with several, "노트에서 카드 추가", which opens the 노트 page (ADR 0165).
 */
function AddCards({ decks }: { decks: Deck[] }) {
  const [only] = decks;
  return (
    <Link
      href={
        decks.length === 1 && only ? `/decks/${encodeURIComponent(only.id)}?adding=1` : "/decks"
      }
      className={`${buttonClass("primary", "cta")} w-full`}
    >
      {decks.length === 1 ? "카드 추가" : "노트에서 카드 추가"}
    </Link>
  );
}

/**
 * 홈's one screen (`home-frame.ts`): the sky, under "알아몰라" and, below 1024 px, the profile
 * button with the account's [initial], holding [words] over the scene (`home-scene.tsx`), the
 * [mascot] in that expression on its crest, and, where the web offers the chat, the link to it with
 * what it has ready for [owner], the account signed in, over its head, or the day's offer of [line];
 * on the ground, [grass] days grown, [ground], the streak or why the day cannot be read, centred
 * over the [actions].
 */
function Home({
  initial,
  owner,
  mascot,
  line,
  words,
  ground,
  grass = 0,
  actions,
}: {
  initial: string | null;
  owner: string | null;
  mascot: MascotExpression;
  line: ChatLine;
  words: ReactNode;
  ground?: ReactNode;
  grass?: number;
  actions: ReactNode;
}) {
  // A block, so that what the scene keeps clear of is the mascot's whole box.
  const figure = (
    <span {...sceneClear} className="block">
      <Mascot expression={mascot} className={homeMascot} />
    </span>
  );
  return (
    <div className={homeFrame}>
      <SkyThemeColor />
      <section aria-labelledby="hero-title" className={homeSky}>
        <HomeScene grass={grass} />
        <div className="flex items-center justify-between gap-3 lg:sr-only">
          <h1 {...sceneClear} className="text-title">
            알아몰라
          </h1>
          <span {...sceneClear} className="lg:hidden">
            <ProfileButton initial={initial} onHero />
          </span>
        </div>
        <div className={homeWords}>{words}</div>
        <div className={homeMascotRoom}>
          {chatOffered ? (
            // The mascot is 말랑이, the assistant's entry on 홈 (#722), its bubble over its head.
            <Link
              href="/assistant"
              className="relative flex flex-col items-center gap-1 rounded-row focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-on-hero"
            >
              <span className="sr-only">말랑이와 대화하기</span>
              <ReadyBubble
                owner={owner}
                className="rounded-row bg-surface px-3 py-2 text-center text-secondary break-keep text-ink"
              />
              <ChatBubble
                line={line}
                owner={owner}
                className="absolute bottom-full left-1/2 mb-1 w-max max-w-64 -translate-x-1/2 rounded-row bg-surface px-3 py-2 text-center text-secondary break-keep text-ink"
              />
              {figure}
            </Link>
          ) : (
            figure
          )}
        </div>
      </section>
      <div className={homeGroundRoom}>
        <HomeGrass days={grass} className={homeGrass} />
        <div className={homeGround}>
          <div className="flex flex-1 items-center justify-center">{ground}</div>
          {actions}
        </div>
      </div>
    </div>
  );
}
