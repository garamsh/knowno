import type { ReactNode } from "react";

import type { Card, CardId } from "@/features/decks";

import type { Answer, AnswerWrite, SessionReview } from "./answer-write";
import { type DayCount, dayCountOf, holdsMissed } from "./day-count";
import { examOrder, goalOrder } from "./study-order";
import { type CardStates, orderQueue, reinsert, type SelectedQueue } from "./queue";
import { type Random, seededRandom } from "./random";
import { countsToday } from "./study-days";
import { countedGoal, type DayGoal, stillFinishes } from "./study-goals";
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
 * What a study page opens with, built on the server: the first cards to study of those left, the
 * cards still on "모른다", the stored state of each and of each card answered today, the start
 * time, which also seeds the session's random source, the study day, today's goal and what today
 * already holds. Times are milliseconds since the epoch.
 */
export type SessionPlan = {
  /** The server's time before it read the plan's data: an answer stored by then is in it. */
  startedAt: number;
  /** Whether the decks hold no card at all, which their screen then says. */
  cardless: boolean;
  /** Names the decks' cards the plan was made from; no answer changes it. */
  version: string;
  /** The study day the session opened in, which today's list reads. */
  day: { start: number; end: number };
  /** The due cards not answered today, then the new ones. */
  queue: SelectedQueue<StudyCard>;
  /** The cards to study once no card is due or new, the likeliest forgotten first. */
  more: StudyCard[];
  /** How many cards the page was not sent, and how many of those are due. */
  unsent: number;
  unsentDue: number;
  /** The cards answered "모른다" every time today, which the session puts back as a re-show does. */
  relearn: StudyCard[];
  /** The cards known today that the day may show again (ADR 0329). */
  known: StudyCard[];
  /** Every answer stored to each of the decks' cards answered today, in the order given. */
  history: Partial<Record<CardId, GivenAnswer[]>>;
  /** The day's last answer stored before the page opened, to a card of the decks, if any. */
  earlier: EarlierAnswer | null;
  before: CardStates;
  /** The FSRS version the account runs, which sets when a card is shown again. */
  model: Model;
  /**
   * Today's goal over every deck, the reviews it holds and those due today, and the reviews and
   * new cards it still holds, which the session takes first (`readDayProgress`).
   */
  target: {
    cards: number;
    reviews: number;
    reviewsDue: number;
    head: { reviews: number; fresh: number };
  };
  /** The notes of the exam that orders the session, absent where none does (`examOrder`). */
  examDecks?: readonly string[];
  /** The date whose goal the session's answers keep, or null on a day whose goal is not kept. */
  goalDay: string | null;
  today: {
    /** The answers stored today for the decks' cards before the session opened. */
    answers: { cardId: CardId; answer: Answer; reviewedAt: number; durationMs: number }[];
    /** Whether the day's goal was met before the session opened. */
    met: boolean;
  };
  /**
   * How many distinct cards were answered today in the decks the session leaves out, and how many
   * of them answered "안다".
   */
  elsewhere: { drawn: number; finished: number };
  /** How many cards every deck holds. */
  cards: number;
  /**
   * How many of them the user knew as the page opened (`knownCardsOf`), and those due after the
   * day whose latest answer is not "안다": every other card due after it counts as known.
   */
  knowing: { count: number; unknownAhead: CardId[] };
  /**
   * The one note of a session opened while another held a card left to take: one not answered
   * today, or answered "모른다".
   */
  note?: string;
};

/** The next cards of a plan that was not sent them all, due ones first. */
export type CardsPage = {
  /** The due cards, which come before every card not due. */
  due: StudyCard[];
  /** The new cards, then those studied early. */
  rest: StudyCard[];
  before: CardStates;
  unsent: number;
  unsentDue: number;
};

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
 * What the screen shows: the current card; `reached`, once, as the session's answers meet today's
 * goal; `cleared`, once, as a backlogged day's due cards are all answered; `loading` while the
 * next cards are yet to be sent; `allSeen` once no card is left to study, with `reached` where the
 * answer that left none also met today's goal; or nothing, for decks with no card.
 */
export type SessionView = {
  /** Oldest first. */
  previous: PreviousAnswer[];
  /** The day's cards with an "안다" today, which the kept goal counts. */
  done: number;
  /** The cards answered "안다" today over every deck, each once (ADR 0389). */
  finished: number;
  /** Today's goal; 0 on a day with no review due. */
  target: number;
  /** The cards every deck holds, which the day past its goal counts towards. */
  cards: number;
  /** The cards the user knows now, which the day past its goal counts. */
  known: number;
  /** Before the session's first answer, the day's last answer from an earlier session. */
  earlier: EarlierAnswer | null;
} & (
  | {
      kind: "studying";
      current: StudyCard;
      /** Whether another card is left after it. */
      more: boolean;
    }
  | { kind: "reached" }
  | { kind: "cleared" }
  | { kind: "loading" }
  /** `note` where only that note ran out, and the last answer did not meet the goal. */
  | { kind: "allSeen"; reached: boolean; note?: string }
  | { kind: "empty" }
);

/** An answer given in this session and the review that records it. */
type Answered = { card: StudyCard; answer: Answer; first: Answer; review: SessionReview };

/**
 * One study session with no quota for the day: the due cards, then the new ones, then those
 * studied early, a card missed shown again by the rules of study.md. It tells once that today's
 * goal is met, and goes on until no card is left. Once the day has drawn its goal's cards without
 * finishing it, only the cards still missed are shown (ADR 0389). Every random choice, the queue's
 * order, each re-show gap and each answer's fuzz factor, comes from one source seeded with the
 * start time. An answer or a toggle changes the session at once and returns what to write, if
 * anything.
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
  /** The day's cards: answered today before the session, or due or new when it opened. */
  private readonly dayCards: Set<CardId>;
  /** The due cards not yet answered in the session. */
  private readonly due: Set<CardId>;
  /** Every card the session holds or has held, which a later page repeats none of. */
  private readonly cards: Set<CardId>;
  private readonly states: CardStates;
  private unsent: number;
  private unsentDue: number;
  /** The new cards of the day's goal, and how many reviews a later page may still put before them. */
  private readonly share: Set<CardId>;
  private reviewsAhead: number;
  private readonly answers: Answered[] = [];
  /** The notice the screen holds over the next card until `goOn`. */
  private notice: "reached" | "cleared" | null = null;
  /** Whether the day's goal was reached, before the session or in it, which holds it no more. */
  private filled: boolean;
  private cleared = false;
  /** Whether each card answered in the session is known now, and how many cards are. */
  private readonly knows = new Map<CardId, boolean>();
  private known: number;
  private readonly unknownAhead: ReadonlySet<CardId>;
  private shownAt: number;
  /** When the page was last hidden while the card on screen waited, or null while it is visible. */
  private pausedAt: number | null = null;
  /** The time hidden since the card on screen was shown, up to `pausedAt`. */
  private awayMs = 0;
  /** Whether the day's goal was met at any time. */
  private met = false;
  private snapshot: SessionView;

  constructor(
    private readonly plan: SessionPlan,
    private readonly clock: () => number,
    private readonly newId: () => string,
  ) {
    this.random = seededRandom(plan.startedAt);
    const ordered = orderQueue(plan.queue, this.random);
    const { head } = plan.target;
    const { examDecks } = plan;
    const chosen = (card: StudyCard) => !examDecks || examDecks.includes(card.deckId);
    this.queue = [
      ...(examDecks
        ? examOrder(ordered, plan.queue.fresh, head, chosen)
        : goalOrder(ordered, plan.queue.fresh, head)),
      ...plan.more,
    ];
    const due = ordered.length - plan.queue.fresh;
    const news = ordered.slice(due).filter(chosen);
    this.share = new Set(news.slice(0, head.fresh).map(({ id }) => id));
    this.reviewsAhead = Math.max(0, head.reviews - ordered.slice(0, due).filter(chosen).length);
    this.states = { ...plan.before };
    this.known = plan.knowing.count;
    this.unknownAhead = new Set(plan.knowing.unknownAhead);
    this.unsent = plan.unsent;
    this.unsentDue = plan.unsentDue;
    this.due = new Set(
      plan.queue.cards.slice(0, plan.queue.cards.length - plan.queue.fresh).map(({ id }) => id),
    );
    this.cards = new Set([...this.queue, ...plan.relearn, ...plan.known].map(({ id }) => id));
    this.dayCards = new Set([
      ...plan.today.answers.map(({ cardId }) => cardId),
      ...[...ordered, ...plan.relearn].map((card) => card.id),
    ]);
    for (const card of [...plan.relearn, ...plan.known]) this.putBack(card);
    const { cards, reviewsDue } = plan.target;
    // A day with no review due is met by one card, short of its goal.
    this.filled =
      (cards > 0 && this.count().finished >= cards) || (reviewsDue > 0 && plan.today.met);
    // A backlog is cleared once every review is known, those missed earlier today too.
    const { finished } = dayCountOf(plan.today.answers);
    for (const { id } of plan.relearn) if (!finished.has(id)) this.due.add(id);
    this.bringWaiting(plan.startedAt);
    this.shownAt = plan.startedAt;
    this.snapshot = this.build();
  }

  /** What the screen shows now; the same object until the session changes. */
  view(): SessionView {
    return this.snapshot;
  }

  /**
   * Whether [latest], the same decks' plan read later, was made from other cards, or holds an
   * answer given elsewhere since. The session's own answers do not outdate it.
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
    if (!card || this.notice) return null;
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
    const knownDue = answer === "know" && this.due.delete(card.id);
    this.answerKnown(card.id, answer);
    this.putBack(card);
    this.bringWaiting(now);
    this.notice = this.noticeAfter(knownDue);
    this.show(now);
    this.snapshot = this.build();
    return { cardId: card.id, review, change: "answer", editedAt: now, ...this.dayGoal(now) };
  }

  /** Stops for the goal's card where the answers just reached it, once. */
  private reachGoal(): boolean {
    const { cards } = this.plan.target;
    if (this.filled || cards === 0 || this.count().finished < cards) return false;
    this.filled = true;
    return true;
  }

  /**
   * The notice an answer brings, each once: today's goal met, or the last due card of a
   * backlogged day known with other cards still to come.
   */
  private noticeAfter(knownDue: boolean): "reached" | "cleared" | null {
    const { reviews, reviewsDue } = this.plan.target;
    if (this.reachGoal()) return "reached";
    const left = this.due.size + this.unsentDue;
    const more = this.queue.length + this.unsent > 0;
    if (reviewsDue > reviews && !this.cleared && knownDue && left === 0 && more) {
      this.cleared = true;
      return "cleared";
    }
    return null;
  }

  /** Goes on from a notice to the next card. */
  goOn(): void {
    if (!this.notice) return;
    const now = this.clock();
    this.notice = null;
    this.bringWaiting(now);
    this.show(now);
    this.snapshot = this.build();
  }

  /** Takes the next cards the page was not sent. */
  add({ due, rest, before, unsent, unsentDue }: CardsPage): void {
    const fresh = (card: StudyCard) => !this.cards.has(card.id);
    const added = due.filter(fresh);
    const others = rest.filter(fresh);
    const waited = this.queue.length === 0;
    // The reviews the goal still holds go before its new cards, where those are still to show.
    // A session held to its missed cards has drawn the goal's, and keeps its card on screen.
    const at =
      this.heldMissed().size > 0 ? -1 : this.queue.findIndex((card) => this.share.has(card.id));
    const ahead = at === -1 ? [] : added.slice(0, this.reviewsAhead);
    this.queue.splice(Math.max(at, 0), 0, ...ahead);
    this.reviewsAhead -= ahead.length;
    this.queue.push(...added.slice(ahead.length), ...others);
    for (const card of added) this.due.add(card.id);
    for (const card of [...added, ...others]) this.cards.add(card.id);
    Object.assign(this.states, before);
    this.unsent = unsent;
    this.unsentDue = unsentDue;
    if (waited) this.show(this.clock());
    this.snapshot = this.build();
  }

  /** The ids of every card the session holds or has held, and how many cards are queued. */
  held(): { ids: CardId[]; queued: number; unsent: number } {
    return { ids: [...this.cards], queued: this.queue.length, unsent: this.unsent };
  }

  /** Whether the session holds an answer of its own. */
  get answered(): boolean {
    return this.answers.length > 0;
  }

  /** The cards of the session's decks answered today, as its answers now stand. */
  private dayCount(): DayCount {
    return dayCountOf([
      ...this.plan.today.answers,
      ...this.answers.map(({ card, answer }) => ({ cardId: card.id, answer })),
    ]);
  }

  /** How many cards were drawn and finished today over every deck. */
  private count(): { drawn: number; finished: number } {
    const { drawn, finished } = this.dayCount();
    const { elsewhere } = this.plan;
    return { drawn: elsewhere.drawn + drawn.size, finished: elsewhere.finished + finished.size };
  }

  /**
   * The cards the session holds to, once the day has drawn its goal's cards without finishing it:
   * those still missed. Empty while it takes its cards as ever, which it also does with no missed
   * card of its own.
   */
  private heldMissed(): Set<CardId> {
    const goal = this.plan.target.cards;
    if (!holdsMissed({ ...this.count(), goal, filled: this.filled })) return new Set();
    const { drawn, finished } = this.dayCount();
    return new Set(
      [...this.queue, ...this.waiting.missed].flatMap(({ id }) =>
        drawn.has(id) && !finished.has(id) ? [id] : [],
      ),
    );
  }

  /**
   * The day's goal as the session's answers leave it, for the write that changed it at [now]. Once
   * an answer finishes the day no more (`stillFinishes`) there is none, and the server counts the
   * day the answer is given in.
   */
  private dayGoal(now: number): { goal?: DayGoal; dayOver?: boolean } {
    const { goalDay, day, target } = this.plan;
    return {
      ...(goalDay &&
        stillFinishes(day.end, now) && {
          goal: countedGoal(goalDay, target.cards, this.snapshot.finished, this.met),
        }),
      ...(now >= day.end && { dayOver: true }),
    };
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

  /** Counts [card] by [answer], now its latest. */
  private answerKnown(card: CardId, answer: Answer): void {
    const knows = answer === "know";
    if (knows !== (this.knows.get(card) ?? this.knewAtOpen(card))) this.known += knows ? 1 : -1;
    this.knows.set(card, knows);
  }

  /** Whether `plan.knowing` counts [card]. */
  private knewAtOpen(card: CardId): boolean {
    const today = this.plan.history[card]?.at(-1);
    if (today) return today.answer === "know";
    const due = this.plan.before[card]?.due ?? this.states[card]?.due;
    return due !== undefined && due >= this.plan.day.end && !this.unknownAhead.has(card);
  }

  /**
   * Puts [card] back after its last answer when the day shows it again: at the time the engine sets,
   * or, missed under FSRS-6, after a gap of other cards.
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
    const before = history ? undefined : this.states[card.id];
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
    const held = this.heldMissed();
    const card = this.waiting.next(now, {
      answered: this.answers.length,
      nothingElse:
        held.size === 0
          ? this.queue.length + this.unsent === 0
          : !this.queue.some(({ id }) => held.has(id)),
      missedOnly: held.size > 0,
    });
    if (card) {
      this.queue.unshift(card);
    } else if (held.size > 0) {
      const at = this.queue.findIndex(({ id }) => held.has(id));
      if (at > 0) this.queue.unshift(...this.queue.splice(at, 1));
    }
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
    if (isLast) this.answerKnown(card.id, answer);
    this.toggleQueued(card, answer, isLast, now);
    if (this.reachGoal()) this.notice = "reached";
    this.snapshot = this.build();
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
    // Under a stop's card the next one is not on screen yet, so it moves as any other.
    if (!this.notice && this.queue[0]?.id === card.id) return;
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
    const { finished } = this.count();
    // A day once met stays so. An answer too long after the day meets it no more.
    this.met ||=
      this.plan.today.met ||
      (this.answers.length > 0 &&
        stillFinishes(this.plan.day.end, this.clock()) &&
        countsToday(
          finished,
          // A day with no review due is met by any answer.
          this.plan.target.reviewsDue === 0 ? 1 : this.plan.target.cards,
        ));
    const counts = {
      previous,
      done,
      finished,
      target: this.plan.target.cards,
      cards: this.plan.cards,
      known: Math.min(this.known, this.plan.cards),
      earlier: this.answers.length === 0 ? this.plan.earlier : null,
    };
    if (this.plan.cardless) return { ...counts, kind: "empty" };
    const current = this.queue[0];
    // A stop goes on to a card; with none left to go on to, it is the session's end.
    if (this.notice && (current || this.unsent > 0)) return { ...counts, kind: this.notice };
    if (current) {
      // A card missed waits apart from the queue, and comes once no other is left.
      const more =
        this.queue.length + this.unsent > 1 ||
        [...places].some(([id, place]) => place !== "done" && id !== current.id);
      return { ...counts, kind: "studying", current, more };
    }
    if (this.unsent > 0) return { ...counts, kind: "loading" };
    const reached = this.notice === "reached";
    return { ...counts, kind: "allSeen", reached, ...(!reached && { note: this.plan.note }) };
  }
}
