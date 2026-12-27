import type { ReactNode } from "react";

import type { Card, CardId } from "@/features/decks";

import type { Answer, AnswerWrite, SessionReview } from "./answer-write";
import { type CardStates, orderQueue, reinsert, type SelectedQueue } from "./queue";
import { type Random, seededRandom } from "./random";
import {
  type CountedDays,
  type CountedToday,
  type DayState,
  type StudiedDay,
  grassWith,
  streakOf,
} from "./study-days";
import { type DayGoal, goalWith, type SessionGoal, stillFinishes } from "./study-goals";
import { cappedMs, type Pace, sessionMinutes } from "./study-time";
import { todayOf } from "./today-list";
import { type GivenAnswer, type Model, repeatAt, WaitingCards } from "./waiting-cards";

/**
 * A card of the session: `decks`' card, its sides without the 칸 they read as, with each side as
 * the one line of text `decks` describes it as, a whole card's back as its revealed reading, and,
 * for a card holding a blank, its [WholeFaces]; and its front's length, as `decks`' `faceLength`
 * counts it, which sizes the current card (#635). The server adds these, since a client module
 * cannot import `decks`' entry point.
 */
export type StudyCard = Omit<Card, "cells"> & {
  text: { front: string; back: string };
  frontLength: number;
  whole?: WholeFaces;
  sides?: SideViews;
  sounds?: SoundViews;
};

/**
 * A card's sounds on each side, in order, each with its length and the signed address it plays
 * from, or null where the bucket signed none (ADR 0112).
 */
export type SoundViews = { front: Sound[]; back: Sound[] };

/** A sound a card holds: its media id, its length as `0:07`, and its signed address, if any. */
export type Sound = { media: string; length: string; url: string | null };

/**
 * A card with a senses block drawn as `decks` draws its sides, each label as its own span with
 * a narrow gap before the meaning (ADR 0075).
 */
export type SideViews = { front: ReactNode; back: ReactNode };

/**
 * A card holding a blank as `decks` draws it whole: what shows before the reveal as a screen
 * reader reads it, its blanks empty, and each 칸 in place before and after the reveal (ADR 0137).
 */
export type WholeFaces = { spokenFront: string; empty: ReactNode; filled: ReactNode };

/**
 * What a study page opens with, built on the server: the cards left in today's list, those the
 * queue rules selected and those answered "모른다" every time today, whether they are a backlog, the
 * cards past them, the stored state of each and of each card answered today, the start time,
 * which also seeds the session's random source, the study day, the user's pace, and what today
 * already holds. Times are milliseconds since the epoch.
 */
export type SessionPlan = {
  /** The server's time before it read the plan's data: an answer stored by then is in it. */
  startedAt: number;
  /** Whether the decks hold no card at all, which their screen then says. */
  cardless: boolean;
  /** Names the decks' cards and the daily minutes the plan was made from; no answer changes it. */
  version: string;
  /** The study day the session opened in, which today's list reads. */
  day: { start: number; end: number };
  queue: SelectedQueue<StudyCard>;
  /**
   * The cards answered "모른다" every time today that the queue rules did not select, which the
   * session puts back as a re-show does.
   */
  relearn: StudyCard[];
  /** The cards of the day's plan known today that the day may show again (ADR 0329). */
  known: StudyCard[];
  /** Every answer stored to each of the decks' cards answered today, in the order given. */
  history: Partial<Record<CardId, GivenAnswer[]>>;
  /** Whether a card of the day was done when the page opened, so the screen says it goes on. */
  resumed: boolean;
  /** The day's last answer stored before the page opened, to a card of the decks, if any. */
  earlier: EarlierAnswer | null;
  /**
   * The cards past today's, which a session opened with none left today takes: the due ones,
   * earliest due first, then the new ones, oldest first.
   */
  more: StudyCard[];
  /** The decks' cards answered today past the day's plan (`StudyDay.extra`), counted apart. */
  extra: CardId[];
  before: CardStates;
  /** The FSRS version the account runs, which sets when a card is shown again. */
  model: Model;
  pace: Pace;
  /** The day's goal over every deck, or null on a day whose goal is not kept (ADR 0331). */
  goal: SessionGoal | null;
  dailyMinutes: number;
  today: {
    /** The answers stored today for the decks' cards before the session opened. */
    answers: { cardId: CardId; answer: Answer; reviewedAt: number; durationMs: number }[];
    /**
     * The time today's stored answers took, in any deck, each up to `answerCapMs`, those to cards
     * past the day's plan left out.
     */
    studiedMs: number;
    /** Whether the day's goal was met before the session opened. */
    met: boolean;
    /** Study days in a row before today whose goal was met. */
    streakBefore: number;
    /** The study days before today that the streak's week shows, oldest first. */
    weekBefore: StudiedDay[];
    /** The grass on 홈 of the days before today. */
    grassBefore: number;
    /** Today's calendar date, at midnight UTC. */
    date: number;
  };
  /** What the decks the session leaves out hold of today. */
  elsewhere: {
    /** The cards answered today, and the time they were on screen. */
    cards: number;
    timeSpentMs: number;
    /** The cards left today, and the whole minutes they take. */
    left: { cards: number; minutes: number };
  };
  /**
   * Whether the day over every deck had cards left when the session opened and was not met, so a
   * session that leaves none meets it.
   */
  unfinished: boolean;
};

/**
 * How many cards a session opened with, and the whole minutes they take at the user's pace, as
 * the today card counts them.
 */
export type SessionSize = { cards: number; minutes: number; resumed: boolean };

/**
 * The day's last answer from an earlier session: shown in the previous card's place until the
 * session's first answer, and not changed from there.
 */
export type EarlierAnswer = { card: StudyCard; answer: Answer };

/** An answer given in this session, shown in the stack above the current card. */
export type PreviousAnswer = {
  /** Where the answer stands among the session's answers, first at 0; what `toggle` takes. */
  position: number;
  card: StudyCard;
  answer: Answer;
  /** Whether the answer differs from the one first given. */
  changed: boolean;
};

/**
 * What a session finished, which its finished screen tells (ADR 0343): `goal`, the day's goal over
 * every deck; `decks`, its own decks alone, with cards of others left today; or `extra`, cards past
 * the day's goal.
 */
export type SessionFinish = {
  kind: "goal" | "decks" | "extra";
  /**
   * The cards answered, each once however often, and the time they were on screen: the whole
   * day's over every deck where it finished the goal, and the session's own otherwise.
   */
  cards: number;
  timeSpentMs: number;
  /** The streak and its week, today's last; null while the server has yet to count them. */
  days: CountedDays | null;
  /**
   * The cards left today, and the whole minutes they take. After an answer given once the day the
   * session opened in was over, they are the new day's over every deck; null as [days] is.
   */
  left: { cards: number; minutes: number } | null;
  /**
   * How far today's goal was done when the session opened, from 0 to 1, where the session's own
   * answers then met it, and null otherwise, as after an answer given once that day was over.
   */
  metFrom: number | null;
};

/**
 * What the screen shows: the current card; what the session finished once no card is left to
 * show; or nothing to study when no card is left to take and none was answered today.
 */
export type SessionView = {
  /** Oldest first. */
  previous: PreviousAnswer[];
  /**
   * The day's cards with an "안다" today, in this session or an earlier one, of the day's cards: those answered today within the day's plan before the session opened, and
   * the queue it opened with.
   */
  done: number;
  total: number;
  /**
   * The cards answered today past the day's plan, in this session or an earlier one, counted
   * apart so the day's count never grows with them.
   */
  extra: number;
  /** Before the session's first answer, the day's last answer from an earlier session. */
  earlier: EarlierAnswer | null;
} & (
  | {
      kind: "studying";
      current: StudyCard;
      /** Whether another card is left after it: one in the queue, or one of the day's not known. */
      more: boolean;
    }
  | {
      kind: "complete";
      finish: SessionFinish;
    }
  | { kind: "empty" }
);

/** An answer given in this session and the review that records it. */
type Answered = { card: StudyCard; answer: Answer; first: Answer; review: SessionReview };

/**
 * One study session, by the queue rules of study.md. It shows the cards left today, then what
 * it finished. A session that opens with no card left today takes the cards past today's, due
 * before new, each answer recorded as any other. Every random choice, the queue's order, each re-show gap and each answer's
 * fuzz factor, comes from one source seeded with the start time. An answer or a toggle changes
 * the session at once and returns what to write, if anything.
 */
export class StudySession {
  private readonly random: Random;
  /** The card on screen, then the cards still to show. */
  private readonly queue: StudyCard[];
  /**
   * The cards answered today that wait to be shown again, apart from `queue`, under FSRS-7; under
   * FSRS-6 a missed card waits in `queue`.
   */
  private readonly waiting = new WaitingCards<StudyCard>();
  /** The day's cards, each once: answered today within the day's plan before the session, or queued. */
  private readonly dayCards: Set<CardId>;
  /** The cards past the day's plan, each once: answered past it before the session, or taken since. */
  private readonly extraCards: Set<CardId>;
  /** The session's size when it opened. */
  readonly size: SessionSize;
  private readonly answers: Answered[] = [];
  private shownAt: number;
  /** When the page was last hidden while the card on screen waited, or null while it is visible. */
  private pausedAt: number | null = null;
  /** The time hidden since the card on screen was shown, up to `pausedAt`. */
  private awayMs = 0;
  /** Whether the day's goal was met at any time. */
  private met = false;
  /** What the server counted after the day was over, null until it has; undefined before. */
  private daysNow: CountedToday | null | undefined;
  /** How far the day's goal was done when the session opened, from 0 to 1. */
  private readonly openedAt: number;
  private snapshot: SessionView;

  constructor(
    private readonly plan: SessionPlan,
    private readonly clock: () => number,
    private readonly newId: () => string,
  ) {
    this.random = seededRandom(plan.startedAt);
    this.queue = orderQueue(plan.queue, this.random);
    const left = [...this.queue, ...plan.relearn];
    this.extraCards = new Set(plan.extra);
    this.dayCards = new Set([
      ...plan.today.answers.flatMap(({ cardId }) => (this.extraCards.has(cardId) ? [] : [cardId])),
      ...left.map((card) => card.id),
    ]);
    const fresh = left.filter((card) => !plan.before[card.id]).length;
    this.size = {
      cards: left.length,
      minutes: sessionMinutes(left.length - fresh, fresh, plan.pace),
      resumed: plan.resumed,
    };
    for (const card of [...plan.relearn, ...plan.known]) this.putBack(card);
    this.bringWaiting(plan.startedAt);
    // Opening the page with no card left today is the choice to go on.
    if (this.queue.length === 0) {
      this.queue.push(...plan.more);
      for (const card of plan.more) this.extraCards.add(card.id);
    }
    this.shownAt = plan.startedAt;
    this.snapshot = this.build();
    const opened = plan.goal && goalWith(plan.goal, this.snapshot.done);
    this.openedAt = opened && opened.goal > 0 ? opened.finished / opened.goal : 0;
  }

  /** What the screen shows now; the same object until the session changes. */
  view(): SessionView {
    return this.snapshot;
  }

  /**
   * Whether [latest], the same decks' plan read later, was made from other cards or minutes, or
   * holds an answer given elsewhere since. The session's own answers do not outdate it.
   */
  outdatedBy(latest: SessionPlan): boolean {
    const key = (cardId: CardId, reviewedAt: number) => `${cardId} ${String(reviewedAt)}`;
    const known = new Set([
      ...this.plan.today.answers.map(({ cardId, reviewedAt }) => key(cardId, reviewedAt)),
      ...this.answers.map(({ card, review }) => key(card.id, review.reviewedAt)),
    ]);
    return (
      latest.version !== this.plan.version ||
      latest.today.answers.some(({ cardId, reviewedAt }) => !known.has(key(cardId, reviewedAt)))
    );
  }

  /** Answers the card on screen, shows the next, and returns the write that records it. */
  answer(answer: Answer): AnswerWrite | null {
    const card = this.queue[0];
    if (!card) return null;
    const now = this.clock();
    this.queue.shift();
    const review: SessionReview = {
      id: this.newId(),
      answer,
      reviewedAt: now,
      durationMs: this.onScreen(now),
      fuzzFactor: this.random.nextDouble(),
    };
    this.answers.push({ card, answer, first: answer, review });
    this.putBack(card);
    this.bringWaiting(now);
    this.show(now);
    this.changedAt(now);
    return { cardId: card.id, review, change: "answer", editedAt: now, ...this.dayGoal(now) };
  }

  /**
   * The day's goal as the session's answers leave it, for the write that changed it at [now]. Once
   * an answer finishes the day no more (`stillFinishes`) there is none, and the server counts the
   * day the answer is given in.
   */
  private dayGoal(now: number): { goal?: DayGoal; dayOver?: boolean } {
    const { goal, day } = this.plan;
    return {
      ...(goal && stillFinishes(day.end, now) && { goal: goalWith(goal, this.snapshot.done) }),
      ...(now >= day.end && { dayOver: true }),
    };
  }

  /**
   * Builds the view an answer or a toggle at [now] leaves; once the day is over, its streak and week
   * wait for the server's count.
   */
  private changedAt(now: number): void {
    if (now >= this.plan.day.end) this.daysNow = null;
    this.snapshot = this.build();
  }

  /** Takes the [days] the server counted once an answer given after the day was stored. */
  counted(days: CountedToday): void {
    this.daysNow = days;
    this.snapshot = this.build();
  }

  /**
   * Stops the clock of the card on screen while the page is hidden, so an answer's duration
   * counts only the time the page was visible.
   */
  pause(): void {
    this.pausedAt ??= this.clock();
  }

  /** Starts the clock of the card on screen again as the page is shown. */
  resume(): void {
    if (this.pausedAt !== null) this.awayMs += this.clock() - this.pausedAt;
    this.pausedAt = null;
  }

  /**
   * Puts [card] back after its last answer when the day shows it again: at the time the engine sets,
   * or, missed under FSRS-6, after a gap of other cards. A card studied past the day's plan is not
   * shown again once known.
   */
  private putBack(card: StudyCard): void {
    const history = this.plan.history[card.id];
    const answers = [
      ...(history ?? []),
      ...this.answers
        .filter((answered) => answered.card.id === card.id)
        .map(({ answer, review }) => ({ answer, at: review.reviewedAt })),
    ];
    const last = answers.at(-1);
    if (!last) return;
    const missed = last.answer === "dontKnow";
    if (!missed && this.extraCards.has(card.id)) return;
    const before = history ? undefined : this.plan.before[card.id];
    const repeat = repeatAt(before, answers, this.plan.day, this.plan.model);
    if (!repeat) {
      if (missed) reinsert(this.queue, card, this.random);
      return;
    }
    const answered = this.answers.findLastIndex((given) => given.card.id === card.id) + 1;
    this.waiting.add({ card, missed, answeredAt: last.at, repeat, answered });
  }

  /** Brings the waiting card to show at [now], if one is, ahead of the queue. */
  private bringWaiting(now: number): void {
    const card = this.waiting.next(now, {
      answered: this.answers.length,
      nothingElse: this.queue.length === 0,
      timeLeft: this.studiedMs() < this.plan.dailyMinutes * 60_000,
    });
    if (card) this.queue.unshift(card);
  }

  /** The time the day's answers took, each up to `answerCapMs`, past the day's plan left out. */
  private studiedMs(): number {
    return this.answers
      .filter(({ card }) => !this.extraCards.has(card.id))
      .reduce((sum, { review }) => sum + cappedMs(review.durationMs), this.plan.today.studiedMs);
  }

  /** Starts the clock of the next card shown, at [now]. */
  private show(now: number): void {
    this.shownAt = now;
    this.awayMs = 0;
    if (this.pausedAt !== null) this.pausedAt = now;
  }

  /** The time the card on screen has been shown at [now] with the page visible. */
  private onScreen(now: number): number {
    const away = this.awayMs + (this.pausedAt === null ? 0 : now - this.pausedAt);
    return Math.max(0, now - this.shownAt - away);
  }

  /**
   * Toggles the answer at [position] between "안다" and "모른다" and returns the write that
   * reschedules its card. A toggle to "모른다" of a card's last answer puts the card back as an
   * answer would, which ends the finish again; one to "안다" puts it back for the time that
   * answer sets, if that is in the day. A card already on screen again stays there.
   */
  toggle(position: number): AnswerWrite | null {
    const answered = this.answers[position];
    if (!answered) return null;
    const { card } = answered;
    const answer: Answer = answered.answer === "know" ? "dontKnow" : "know";
    answered.answer = answer;
    answered.review = { ...answered.review, answer };
    const isLast = !this.answers.slice(position + 1).some((later) => later.card.id === card.id);
    const now = this.clock();
    this.toggleQueued(card, answer, isLast, now);
    this.changedAt(now);
    return {
      cardId: card.id,
      review: answered.review,
      change: "toggle",
      editedAt: now,
      ...this.dayGoal(now),
    };
  }

  /**
   * Changes the answer at [position] to [answer], as `toggle` does, and returns what to write;
   * an answer that already stands as [answer] is left as it is.
   */
  redecide(position: number, answer: Answer): AnswerWrite | null {
    const answered = this.answers[position];
    if (!answered || answered.answer === answer) return null;
    return this.toggle(position);
  }

  /** Toggles the session's last answer. */
  toggleLast(): AnswerWrite | null {
    return this.toggle(this.answers.length - 1);
  }

  /** Moves [card] to where its answers now leave it, after a toggle of its last one to [answer] when [isLast]. */
  private toggleQueued(card: StudyCard, answer: Answer, isLast: boolean, now: number): void {
    if (this.queue[0]?.id === card.id) return;
    if (!isLast) {
      if (this.waiting.remove(card.id)) this.putBack(card);
      return;
    }
    const queued = this.queue.findIndex((other) => other.id === card.id);
    if (answer === "dontKnow" && queued !== -1) return;
    if (queued !== -1) this.queue.splice(queued, 1);
    this.waiting.remove(card.id);
    const ended = this.queue.length === 0;
    this.putBack(card);
    if (!ended || answer === "know") return;
    this.bringWaiting(now);
    this.show(now);
  }

  /** What the session finished, with [done] of its decks' cards of the day done. */
  private finish(done: number): SessionFinish {
    const { today, elsewhere, goal, day, unfinished } = this.plan;
    const own = this.answers.map(({ card, review }) => ({
      cardId: card.id,
      durationMs: review.durationMs,
    }));
    const left = this.daysNow === undefined ? elsewhere.left : (this.daysNow?.left ?? null);
    // Its own cards are done, whatever the day has left.
    const kind =
      left === null || left.cards > 0 ? "decks" : unfinished || own.length === 0 ? "goal" : "extra";
    // A session with no answer of its own has the day's to tell.
    const answers = kind === "goal" || own.length === 0 ? [...today.answers, ...own] : own;
    const others = kind === "goal" ? elsewhere : { cards: 0, timeSpentMs: 0 };
    const at = goal && goalWith(goal, done);
    const state: DayState =
      this.met || !at ? "met" : at.goal > 0 ? { finished: at.finished, goal: at.goal } : "rest";
    // Past the day's end it can no longer be met.
    const before = this.met || this.clock() < day.end ? today.streakBefore : 0;
    const grass = grassWith(today.grassBefore, state);
    return {
      kind,
      cards: others.cards + new Set(answers.map(({ cardId }) => cardId)).size,
      timeSpentMs: answers.reduce((sum, { durationMs }) => sum + durationMs, others.timeSpentMs),
      // After an answer given once the day was over, the server counts them.
      days:
        this.daysNow === undefined
          ? {
              streak: before + streakOf([state]),
              week: [...today.weekBefore, { date: today.date, state }],
              grass,
              grew: grass > today.grassBefore,
            }
          : this.daysNow,
      left,
      metFrom:
        this.daysNow === undefined && this.met && !today.met && own.length > 0
          ? this.openedAt
          : null,
    };
  }

  private build(): SessionView {
    const previous = this.answers.map((answered, position) => ({
      position,
      card: answered.card,
      answer: answered.answer,
      changed: answered.answer !== answered.first,
    }));
    const places = todayOf(
      this.dayCards,
      this.plan.before,
      [
        ...this.plan.today.answers,
        // The session's own answers count in the day it opened in, whatever their time, so a
        // session open across 04:00 goes on counting.
        ...this.answers.map(({ card, review }) => ({
          cardId: card.id,
          answer: review.answer,
          reviewedAt: Math.max(
            this.plan.day.start,
            Math.min(review.reviewedAt, this.plan.day.end - 1000),
          ),
        })),
      ],
      this.plan.day,
    );
    const done = [...places.values()].filter((place) => place === "done").length;
    // A day once met stays so, and one whose goal is not kept is met by its first answer. An answer
    // too long after the day meets it no more.
    this.met ||=
      this.plan.today.met ||
      (this.answers.length > 0 &&
        stillFinishes(this.plan.day.end, this.clock()) &&
        (!this.plan.goal || goalWith(this.plan.goal, done).met));
    const earlier = this.answers.length === 0 ? this.plan.earlier : null;
    const answered = new Set([
      ...this.plan.today.answers.map(({ cardId }) => cardId),
      ...this.answers.map(({ card }) => card.id),
    ]);
    const extra = [...this.extraCards].filter((id) => answered.has(id)).length;
    const counts = { previous, done, total: this.dayCards.size, extra, earlier };
    const current = this.queue[0];
    if (current) {
      const more =
        this.queue.length > 1 ||
        [...places].some(([id, place]) => place !== "done" && id !== current.id);
      return { ...counts, kind: "studying", current, more };
    }
    if (this.plan.today.answers.length === 0 && this.answers.length === 0) {
      return { ...counts, kind: "empty" };
    }
    return { ...counts, kind: "complete", finish: this.finish(done) };
  }
}
