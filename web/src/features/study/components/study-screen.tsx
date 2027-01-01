"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import {
  type MouseEvent,
  type ReactNode,
  useEffect,
  useLayoutEffect,
  useRef,
  useState,
  useSyncExternalStore,
} from "react";
import { v7 } from "uuid";

import { buttonClass } from "@/design/button";
import { EmptyState } from "@/design/empty-state";

import { answerSavedAt } from "../answer-saved";
import type { Answer, AnswerWrite } from "../answer-write";
import { engineLoaded, loadEngine } from "../engine";
import { useCoach } from "../hooks/use-coach";
import { useKeyboardLast } from "../hooks/use-keyboard-last";
import { opensElsewhere, useLeave } from "../hooks/use-leave";
import { shortcut, useStudyKeys } from "../hooks/use-study-keys";
import { saveAnswer } from "../save-answer";
import { type CardsPage, type SessionPlan, StudySession } from "../session";
import { WriteQueue } from "../write-queue";
import { AnswerButtons } from "./answer-buttons";
import { AnswerList } from "./answer-list";
import { CardDetail } from "./card-detail";
import { coachedHeight, currentHeight, previousHeight } from "./card-height";
import { CurrentCard } from "./current-card";
import { EndCard } from "./end-card";
import { FinishView } from "./finish-view";
import { GradedCard } from "./graded-card";
import { Hint } from "./key-hint";
import { HoldBack, LeaveConfirm } from "./leave-confirm";
import { PreviousPlaceholder } from "./previous-placeholder";
import { ShortcutHelp } from "./shortcut-help";
import { CoachCaption, CoachDemo, CoachSample, coachHighlight, coachSteps } from "./study-coach";
import { StudyHeader } from "./study-header";

/** Fewer cards than this queued, the next ones the page was not sent are asked for. */
const moreBelow = 20;

type NextCards = (held: string[]) => Promise<CardsPage | null>;

/**
 * Whether the page is used by touch: then the screen is the phone's, answered and changed by the
 * cards' swipes with no answer button drawn, and its coach names those swipes.
 */
function touchFirst(): boolean {
  return typeof window.matchMedia === "function" && window.matchMedia("(pointer: coarse)").matches;
}

/**
 * The study screen: the progress bar, and two cards, the card answered just before,
 * its front over its back, above the current card, which shows its front alone, with the two
 * answer buttons under them where the page is used by a pointer. A click on the previous card
 * opens it whole; a touch swipe on it, Z or "마지막 응답 바꾸기" changes its answer. On a wide screen this session's answers are
 * listed beside, each a button that changes it. Today's goal met, a backlog cleared and no card
 * left each stop the session with a card in the current one's place (`EndCard`);
 * ending it shows the finished screen (`FinishView`). Cards the page was not sent come from
 * [nextCards] before the queue runs out. Every action
 * shows at once; its write runs behind it, and a write that fails is shown with a retry while
 * its answer stays. Each action has a keyboard shortcut, listed by "단축키", and a visible
 * control. The close and Esc end a session with an answer, and otherwise leave, as the finished
 * screen's "완료" does, for [back], where the session was opened from. The router keeps the screen while the user is elsewhere and
 * hands it the page's later [plan] on return: the session goes on, unless that plan outdates it or
 * it had no card left to ask.
 */
export function StudyScreen({
  plan,
  loading,
  nextCards,
  back = "/",
}: {
  plan: SessionPlan;
  loading: ReactNode;
  nextCards: NextCards;
  back?: string;
}) {
  // The session places its cards through the engine's today's list, a synchronous call, so it
  // starts once the engine's module has loaded in the browser.
  const [engine, setEngine] = useState<"loading" | "ready" | "failed">(() =>
    engineLoaded() ? "ready" : "loading",
  );
  useEffect(() => {
    if (engine !== "loading") return;
    loadEngine().then(
      () => {
        setEngine("ready");
      },
      () => {
        setEngine("failed");
      },
    );
  }, [engine]);
  if (engine === "failed") {
    return (
      <main className="mx-auto flex min-h-dvh w-full max-w-3xl items-center justify-center px-gutter">
        <div role="alert" className="flex flex-col gap-3 rounded-row bg-surface p-4">
          <p className="text-dont-know-text">
            학습 화면을 불러오지 못했어요. 연결을 확인하고 다시 시도해 주세요.
          </p>
          <div className="flex flex-wrap gap-2">
            <button
              type="button"
              onClick={() => {
                setEngine("loading");
              }}
              className={buttonClass("primary")}
            >
              다시 시도
            </button>
            <Link href={back} className={buttonClass("tonal")}>
              그만하기
            </Link>
          </div>
        </div>
      </main>
    );
  }
  if (engine === "loading") return loading;
  return <CurrentSession latest={plan} nextCards={nextCards} back={back} />;
}

/** The session on screen, started again from [latest] once that outdates the plan it opened with. */
function CurrentSession({
  latest,
  nextCards,
  back,
}: {
  latest: SessionPlan;
  nextCards: NextCards;
  back: string;
}) {
  const [plan, setPlan] = useState(latest);
  return (
    <Session
      key={plan.startedAt}
      plan={plan}
      latest={latest}
      adopt={setPlan}
      nextCards={nextCards}
      back={back}
    />
  );
}

/** The study screen over a session that has started, the engine loaded. */
function Session({
  plan,
  latest,
  adopt,
  nextCards,
  back,
}: {
  plan: SessionPlan;
  latest: SessionPlan;
  adopt: (plan: SessionPlan) => void;
  nextCards: NextCards;
  back: string;
}) {
  const router = useRouter();
  const [session] = useState(() => new StudySession(plan, Date.now, () => v7()));
  const [view, setView] = useState(() => session.view());
  const [writes] = useState(
    () =>
      new WriteQueue(async (write) => {
        const result = await saveAnswer(write);
        if (result.saved && result.days) {
          session.counted(result.days);
          setView(session.view());
        }
        return result;
      }),
  );
  /** Whether the page is used by touch, read once as the session starts. */
  const [touch] = useState(touchFirst);
  const [helpOpen, setHelpOpen] = useState(false);
  const keyboard = useKeyboardLast();
  /** Whether the previous card is open whole. */
  const [detailOpen, setDetailOpen] = useState(false);
  const previousButton = useRef<HTMLButtonElement>(null);
  const helpButton = useRef<HTMLButtonElement>(null);
  const closeLink = useRef<HTMLAnchorElement>(null);
  const status = useSyncExternalStore(writes.subscribe, writes.getStatus, writes.getStatus);
  const { leaving, holdsBack, exit, exitBack, stay, go } = useLeave(writes, status.pending > 0);
  const [coach, setCoach] = useCoach(view.kind);
  // A new session drops this one's answers, so it waits until they are saved and starts from a
  // plan read after that; and until a dialog the user reads is closed.
  const waiting = status.pending > 0 || helpOpen || detailOpen;
  /** When the page's latest plan was read. */
  const readAt = useRef(latest.startedAt);
  /**
   * The same as the user left a session with no card to ask, or went on from it; null while they
   * have not. The router hides a page left, which ends its effects, and "이어서 학습" may lead to
   * this very address.
   */
  const leftAt = useRef<number | null>(null);
  const over = view.kind === "complete" || view.kind === "allSeen" || view.kind === "empty";
  useLayoutEffect(() => {
    readAt.current = latest.startedAt;
  }, [latest]);
  useLayoutEffect(() => {
    if (!over) return;
    return () => {
      leftAt.current = readAt.current;
    };
  }, [over]);
  useLayoutEffect(() => {
    const returned = leftAt.current !== null && leftAt.current !== latest.startedAt;
    if (waiting || !(returned || session.outdatedBy(latest))) return;
    const saved = answerSavedAt();
    if (saved !== null && saved > latest.startedAt) router.refresh();
    else adopt(latest);
  }, [waiting, session, latest, adopt, router]);
  const [moreFailed, setMoreFailed] = useState(false);
  const fetching = useRef(false);
  useEffect(() => {
    const { ids, queued, unsent } = session.held();
    if (moreFailed || fetching.current || unsent === 0 || queued >= moreBelow) return;
    fetching.current = true;
    nextCards(ids)
      .then(
        (page) => {
          if (!page) {
            setMoreFailed(true);
            return;
          }
          session.add(page);
          setView(session.view());
        },
        () => {
          setMoreFailed(true);
        },
      )
      .finally(() => {
        fetching.current = false;
      });
  }, [view, moreFailed, session, nextCards]);
  /** Applies an action and queues its write. */
  function apply(write: AnswerWrite | null) {
    setView(session.view());
    if (write) writes.push(write);
  }
  /** Answers the current card, which ends the coach. */
  function answer(choice: Answer) {
    setCoach(null);
    apply(session.answer(choice));
  }
  function toggle(position: number) {
    apply(session.toggle(position));
  }
  function redecide(position: number, choice: Answer) {
    apply(session.redecide(position, choice));
  }
  function toggleLast() {
    apply(session.toggleLast());
  }
  /** Stays on the page, which goes on with what it shows. */
  function stayHere() {
    leftAt.current = null;
    stay();
  }
  function leave() {
    closeLink.current?.click();
  }
  function goOn() {
    session.goOn();
    setView(session.view());
  }
  /** Ends a session with an answer, which shows what it studied; any other leaves. */
  function close(event: MouseEvent<HTMLAnchorElement>) {
    if (view.kind !== "complete" && !opensElsewhere(event) && session.end()) {
      event.preventDefault();
      setView(session.view());
    } else exit(event, back);
  }
  function closeHelp() {
    setHelpOpen(false);
    helpButton.current?.focus();
  }
  function closeDetail() {
    setDetailOpen(false);
    previousButton.current?.focus();
  }

  useStudyKeys((event) => {
    if (leaving !== null) {
      if (event.key === "Escape") {
        event.preventDefault();
        stayHere();
      }
      return;
    }
    if (helpOpen) {
      if (event.key === "Escape" || event.key === "?") {
        event.preventDefault();
        closeHelp();
      }
      return;
    }
    if (detailOpen) {
      if (event.key === "Escape") {
        event.preventDefault();
        closeDetail();
      }
      return;
    }
    if (view.kind === "complete") {
      if (event.key === "Escape") {
        event.preventDefault();
        leave();
      }
      return;
    }
    const action = shortcut(event, view.kind === "studying", view.previous.length > 0);
    if (!action) return;
    event.preventDefault();
    switch (action) {
      case "help":
        setHelpOpen(true);
        break;
      case "leave":
        leave();
        break;
      case "know":
      case "dontKnow":
        answer(action);
        break;
      case "toggleLast":
        toggleLast();
        break;
    }
  });

  // An answer counts only the time the page is visible.
  useEffect(() => {
    const listener = () => {
      if (document.visibilityState === "hidden") session.pause();
      else session.resume();
    };
    listener();
    document.addEventListener("visibilitychange", listener);
    return () => {
      document.removeEventListener("visibilitychange", listener);
    };
  }, [session]);

  /** Whether a card says the session stopped, filling the screen under the previous card. */
  const stopped = view.kind === "reached" || view.kind === "cleared" || view.kind === "allSeen";
  const newest = view.previous.at(-1);
  /** The card the previous card's place shows, which a click opens whole. */
  const shown = newest ?? view.earlier;
  const demo = coach === "know" || coach === "dontKnow" ? coach : null;
  // By touch the caption takes the answers' row, so the cards keep their height.
  const coached = view.kind === "studying" && coach !== null && !touch;
  // Keyed by the answers given, so each answer shows the next card as a new one, at rest,
  // rather than easing it in from where a swipe let go.
  const currentCard = view.kind === "studying" && (
    <CurrentCard
      key={view.previous.length}
      card={view.current}
      height={coached ? coachedHeight : currentHeight}
      onAnswer={answer}
      next={view.more && !demo}
    />
  );
  const current: ReactNode =
    view.kind === "studying" ? (
      demo ? (
        <CoachDemo answer={demo} touch={touch} next={view.more}>
          {currentCard}
        </CoachDemo>
      ) : (
        currentCard
      )
    ) : null;

  const failure = status.failure !== null && (
    <div role="alert" className="flex flex-col gap-3 rounded-row bg-surface p-4">
      <p className="text-dont-know-text">{status.failure}</p>
      <button
        type="button"
        onClick={() => {
          writes.retry();
        }}
        className={`${buttonClass("primary")} self-start`}
      >
        다시 시도
      </button>
    </div>
  );
  // Before the dialog, so that its entry lies under the dialog's.
  const leaveGuard = (
    <>
      {holdsBack && <HoldBack onBack={exitBack} />}
      {leaving !== null && (
        <LeaveConfirm
          count={status.pending}
          onStay={stayHere}
          onLeave={() => {
            go(leaving);
          }}
        />
      )}
    </>
  );
  if (view.kind === "complete") {
    return (
      <>
        <FinishView finish={view.finish} back={back} exit={exit} doneLink={closeLink}>
          {failure}
        </FinishView>
        {leaveGuard}
      </>
    );
  }
  return (
    <main className="mx-auto flex min-h-dvh w-full max-w-6xl flex-col gap-3 px-gutter pb-6">
      <StudyHeader
        back={back}
        close={close}
        closeLink={closeLink}
        view={view}
        helpButton={helpButton}
        openHelp={() => {
          setHelpOpen(true);
        }}
        coach={coach}
        touch={touch}
      />

      {failure}

      {view.kind === "empty" ? (
        <EmptyState
          first
          title="아직 카드가 없어요"
          action={{
            label: "닫기",
            href: back,
            onClick: (event) => {
              exit(event, back);
            },
          }}
        />
      ) : (
        <div
          className={`flex flex-wrap items-start justify-center gap-7 ${stopped ? "flex-1" : ""}`}
        >
          <section
            aria-label="카드"
            className={`flex min-w-0 flex-[999_1_520px] flex-col items-center gap-5 ${stopped ? "self-stretch" : ""}`}
          >
            <>
              {/* The previous card's place and the current card, with room under it for what shows
                  of the next one. The place holds the coach's sample in its last step; otherwise the card answered
                  last, or the day's last card from an earlier session, or while studying an
                  outline. */}
              <div
                className={`grid w-full max-w-study grid-cols-1 gap-5 ${stopped ? "flex-1 grid-rows-[auto_1fr]" : "mb-5"}`}
              >
                {/* One row the place's height, so a long card fits its face to it, stepping and
                    scrolling inside its border, rather than growing an auto row the place cuts; one column the place's width,
                    so a long word breaks rather than widening it. */}
                <div
                  className={`grid grid-cols-1 grid-rows-1 overflow-hidden ${coached ? coachedHeight : previousHeight} motion-safe:transition-opacity ${demo ? "opacity-45" : ""}`}
                >
                  {coach === "redecide" ? (
                    <CoachSample touch={touch} />
                  ) : newest ? (
                    <GradedCard
                      key={newest.position}
                      answer={newest}
                      openRef={previousButton}
                      onOpen={() => {
                        setDetailOpen(true);
                      }}
                      onRedecide={(choice) => {
                        redecide(newest.position, choice);
                      }}
                    />
                  ) : view.earlier ? (
                    <GradedCard
                      answer={view.earlier}
                      label="지난번 마지막 카드"
                      openRef={previousButton}
                      onOpen={() => {
                        setDetailOpen(true);
                      }}
                    />
                  ) : (
                    <PreviousPlaceholder />
                  )}
                </div>
                {current}
                {(view.kind === "reached" ||
                  view.kind === "cleared" ||
                  view.kind === "allSeen") && (
                  <EndCard
                    // The goal's card is one card, with cards left and with none.
                    key={view.kind === "allSeen" && view.reached ? "reached" : view.kind}
                    stop={view.kind === "allSeen" && view.reached ? "reached" : view.kind}
                    left={view.kind !== "allSeen"}
                    saved={status.pending === 0}
                    keyboard={keyboard}
                    goOn={goOn}
                    enough={(event) => {
                      if (!opensElsewhere(event)) leftAt.current = latest.startedAt;
                      exit(event, "/");
                    }}
                    done={() => {
                      leave();
                    }}
                  />
                )}
                {view.kind === "loading" && (
                  <div
                    role="status"
                    className={`flex flex-col items-center justify-center gap-3 rounded-card bg-surface p-5 text-center shadow-row ${currentHeight}`}
                  >
                    {moreFailed ? (
                      <>
                        <p className="text-dont-know-text">다음 카드를 불러오지 못했어요</p>
                        <button
                          type="button"
                          onClick={() => {
                            setMoreFailed(false);
                          }}
                          className={buttonClass("primary")}
                        >
                          다시 시도
                        </button>
                      </>
                    ) : (
                      <p>다음 카드를 불러오고 있어요</p>
                    )}
                  </div>
                )}
              </div>
              {!stopped && (
                <div className="flex w-full max-w-study flex-col gap-3">
                  {coach && view.kind === "studying" && (
                    <CoachCaption
                      step={coach}
                      touch={touch}
                      onPrevious={() => {
                        setCoach(coachSteps[coachSteps.indexOf(coach) - 1] ?? coach);
                      }}
                      onNext={() => {
                        setCoach(coachSteps[coachSteps.indexOf(coach) + 1] ?? null);
                      }}
                    />
                  )}
                  {/* By touch the caption takes the controls' row, as on the phone; with a
                        pointer the controls stay under it, and its step marks the one it names. */}
                  {view.kind === "studying" && !(coach && touch) && (
                    <AnswerButtons
                      touch={touch}
                      highlight={coach}
                      onAnswer={answer}
                      onGuide={() => {
                        setCoach("know");
                      }}
                    />
                  )}
                </div>
              )}
              {/* Under the cards it acts on, in their column. By touch the previous card's swipe
                  changes it, as on the phone, so the button is left to screen readers; with a
                  pointer the coach's last step shows it before any answer. */}
              {(view.previous.length > 0 || (coach === "redecide" && !touch)) && (
                <button
                  type="button"
                  onClick={toggleLast}
                  aria-keyshortcuts="Z"
                  className={
                    touch
                      ? "sr-only"
                      : `${buttonClass("text", "header")} ${coach === "redecide" ? coachHighlight : ""}`
                  }
                >
                  마지막 응답 바꾸기 <Hint>Z</Hint>
                </button>
              )}
            </>
          </section>

          {view.previous.length > 0 && <AnswerList answers={view.previous} onToggle={toggle} />}
        </div>
      )}

      {leaveGuard}
      {helpOpen && <ShortcutHelp onClose={closeHelp} />}
      {detailOpen && shown && <CardDetail answer={shown} onClose={closeDetail} />}
    </main>
  );
}
