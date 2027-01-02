import Link from "next/link";
import type { ReactNode } from "react";

import { saveStudyTimeChoice } from "@/features/study/actions";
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
  daysUntil,
  GoalDay,
  GoalGrass,
  GoalScene,
  GoalStreak,
  keepGoals,
  readDayProgress,
  readExam,
  readExamToday,
  readToday,
  readyServerEngine,
  daysNow,
  studyDateOf,
  studyDayEnd,
  studyDayStart,
  studyHref,
  studyMinutesWords,
  StudyTimeAsk,
  StudyTimeGoal,
  timePreviewOf,
} from "@/features/study";

import { Mascot, type MascotExpression } from "@/design/brand";
import { buttonClass } from "@/design/button";

import { EnterLink } from "./enter-link";
import { ExamLines } from "./exam-lines";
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
import { sceneClear } from "@/design/home-scene-clear";
import { ProfileButton, readInitial } from "./profile-button";
import { studyTimeOf } from "./read-study-time";
import { SkyThemeColor } from "@/design/sky-theme-color";

/**
 * 홈, read on the server, as the phone draws it: one screen of the sky over the ground. In the sky
 * the app's name and the profile button, then the day's words, over a hill with the mascot on its
 * crest; on the ground the streak over the last seven study days and "공부하기". The words are
 * today's goal with about how long it takes, or once begun the cards studied, at the goal too; with
 * cards studied and no goal, their count; and on a day with no review due that it rests. With notes but no
 * card, how to start, and no streak; with no note, how to start. A day that cannot be counted puts
 * why in the streak's place over "공부하기". With a failed read of the notes, why. From 1024 px the
 * side menu's lockup draws the app's name, so 홈's is read and not drawn. Where the day is counted
 * from a study time (ADR 0381), a button over the day's words opens it in every state of a day with a card, and the
 * question of another is asked here.
 */
export async function Today() {
  const [read, today, initial, owner, exam] = await Promise.all([
    readDeckList(),
    readToday({ streak: true, week: true }),
    readInitial(),
    readOwner(),
    readExam(),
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
          <ReadFailure failure={failure} onSurface />
        </div>
      }
      actions={<EnterLink href={href} label="공부하기" />}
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
  const progress = readDayProgress(today.today, cards, await readExamToday(today.today));
  const { goal, finished, minutes } = progress;
  const reads = await keepGoals(today.today, progress);
  // A goal not kept now is kept by the next page that reads the day.
  const { streak, week, grass, grew } =
    "failure" in reads
      ? daysNow(today.today, new Map(), today.today.streakBefore, progress)
      : reads.kept.days;
  const reached = goal > 0 && finished >= goal;
  const { day, readAt, timeZone } = today.today;
  const examDays =
    exam && daysUntil(studyDateOf(studyDayStart(readAt, timeZone), timeZone), exam.date);

  // The day's time, for an account it is counted for; another's 홈 is as it was.
  const time = progress.time;
  const studyTime = await studyTimeOf(progress, today.today);
  const resting = goal === 0 && finished === 0;
  const about = time
    ? minutes !== null && `약 ${studyMinutesWords(minutes)}`
    : minutes !== null && `약 ${String(minutes)}분`;

  return (
    <GoalDay owner={owner} today={week.at(-1)} end={studyDayEnd(day.start, timeZone)} grew={grew}>
      <Home
        initial={initial}
        owner={owner}
        mascot={goal === 0 && finished === 0 ? "sleepy" : reached ? "happy" : "thinking"}
        line={reached ? "done" : "cards"}
        words={
          <>
            {/* First in every state, so the sheet it opened stays as the day changes under it. */}
            {studyTime && (
              <StudyTimeGoal
                time={studyTime}
                // Further from a sentence, whose line box holds less of the gap than a figure's.
                raised={resting}
                // With no goal to name, the time picked, or, while an exam sets the day and the
                // sheet shows no time, exam mode.
                label={
                  goal > 0
                    ? "오늘의 목표"
                    : time
                      ? `하루 ${studyMinutesWords(studyTime.minutes)}`
                      : "시험 모드"
                }
              />
            )}
            {resting ? (
              <Title>
                오늘은 복습할 <br />
                카드가 없어요
              </Title>
            ) : (
              <Figure
                label={goal > 0 ? "오늘의 목표" : "오늘 공부한 카드"}
                labelled={studyTime !== null}
                // Under the button, as far from it as from the line under the figure.
                className={studyTime ? "translate-y-1" : ""}
              >
                {goal > 0 ? goal : finished}장
              </Figure>
            )}
            {/* Drawn up by what the figure is drawn down; a short screen's gaps are even without. */}
            <div
              className={
                studyTime && !resting
                  ? "flex -translate-y-1 flex-col items-center low:translate-y-0"
                  : "contents"
              }
            >
              <ExamLines days={examDays}>
                {resting ? (
                  <Line>쉬어도 연속은 이어져요</Line>
                ) : goal === 0 ? (
                  // The heading has said it to a screen reader.
                  studyTime && <Line hidden>오늘 공부한 카드</Line>
                ) : (
                  // Its line's place is kept where the time cannot be told.
                  <Line id="hero-time">
                    {finished > 0 ? (
                      `${String(finished)}장 공부했어요`
                    ) : time?.stretched && about ? (
                      // Where it takes two lines, it breaks after the comma.
                      <>
                        복습할 카드가 많아요, <span className="whitespace-nowrap">{about}</span>
                      </>
                    ) : (
                      about
                    )}
                  </Line>
                )}
              </ExamLines>
            </div>
          </>
        }
        ground={<GoalStreak streak={streak} week={week} />}
        grass={grass}
        actions={
          <>
            <EnterLink href={href} label="공부하기" />
            {time?.ask && owner !== null && (
              <StudyTimeAsk
                owner={owner}
                way={time.ask.way}
                current={time.chosen}
                minutes={time.ask.minutes}
                cards={timePreviewOf(time.ask.minutes, time.basis).cards}
                save={saveStudyTimeChoice}
              />
            )}
          </>
        }
      />
    </GoalDay>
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

/** The sky's heading: [label] over a count, a large figure; [labelled] where the label is drawn apart. */
function Figure({
  label,
  labelled = false,
  className = "",
  children,
}: {
  label: string;
  labelled?: boolean;
  className?: string;
  children: ReactNode;
}) {
  return (
    <h2 id="hero-title" {...sceneClear} className="flex flex-col items-center">
      <span className={labelled ? "sr-only" : "text-label"}>{label}</span>{" "}
      <span className={`font-display text-hero-figure whitespace-nowrap tabular-nums ${className}`}>
        {children}
      </span>
    </h2>
  );
}

/** The sky's line under its heading. */
function Line({ id, hidden, children }: { id?: string; hidden?: boolean; children: ReactNode }) {
  return (
    <p id={id} aria-hidden={hidden} {...sceneClear} className="min-h-6 text-body-strong break-keep">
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
      href={decks.length === 1 && only ? `/decks/${encodeURIComponent(only.id)}#adding` : "/decks"}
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
      <Mascot plays expression={mascot} className={homeMascot} />
    </span>
  );
  return (
    <div className={homeFrame}>
      <SkyThemeColor />
      <section aria-labelledby="hero-title" className={homeSky}>
        <GoalScene grass={grass} />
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
        <GoalGrass days={grass} className={homeGrass} />
        <div className={homeGround}>
          <div className="flex flex-1 items-center justify-center">{ground}</div>
          {actions}
        </div>
      </div>
    </div>
  );
}
