import 'dart:math';

import '../../deck/deck.dart';
import 'model.dart';
import 'study_repository.dart';

/// The daily study minutes while the user has set none (ADR 0085).
const defaultDailyMinutes = 20;

/// The fewest daily study minutes the user can set.
const minDailyMinutes = 5;

/// The most daily study minutes the user can set.
const maxDailyMinutes = 180;

/// The step the daily minutes' − and + move them by.
const dailyMinuteStep = 5;

/// How many of the latest study days before today the pace is read from.
const studyDayWindow = 30;

/// The half-life, in study days, of an answer's weight in the pace.
const paceHalfLife = 7;

/// The most of one answer's duration the pace counts, in milliseconds.
const answerCapMs = 30000;

/// How many answers each default below counts as beside the user's own, so it
/// gives way to them as they come (ADR 0335), and the fewest answers of a kind
/// for ADR 0085's pace of an answer.
const paceMinimum = 20;

/// The time one answer is taken to need before the user's own are known, in
/// milliseconds.
const defaultAnswerMs = 10000;

/// How many new cards in a hundred are taken to be missed at their first
/// answer before the user's own are known.
const defaultNewMissPercent = 24;

/// How many review cards in a hundred are taken to be missed at their first
/// answer of a day before the user's own are known.
const defaultReviewMissPercent = 10;

/// The recall, in percent, a missed card is shown again at: the engine's
/// `RESHOW_RECALL`.
const missedRecallPercent = 85;

/// The recall, in percent, a known card is shown again at: the engine's
/// desired retention.
const knownRecallPercent = 90;

/// How many study days, today the last, the reviews are averaged over to find
/// the time left for new cards.
const reviewAverageDays = 14;

/// How far past the daily minutes new cards may bring a day, in percent of them.
const dayCeilingPercent = 115;

/// How many review cards a day each new card a day is counted to bring later.
const reviewsPerNewCard = 4;

/// The local hour a study day starts at.
const studyDayStartHour = 4;

/// The fewest other cards shown before a "Don't know" card comes back.
const reshowGapMin = 3;

/// The most other cards shown before a "Don't know" card comes back.
const reshowGapMax = 5;

/// The cards of every deck in [decks], read through [cards], and the stored
/// state of each one reviewed.
///
/// A failed read throws the [DeckFailure] or `StudyFailure` that reports it.
Future<(List<Card>, Map<CardId, CardState>)> readCards(
  DeckSelection decks,
  DeckRepository cards,
  StudyRepository repository,
) async {
  final read = [for (final deck in decks.ids) ...await cards.listCards(deck)];
  final states = await repository.statesOf([for (final card in read) card.id]);
  return (read, states);
}

/// The cards of every deck in [decks] without their content, and the stored
/// state of each one reviewed: what a count over them reads.
///
/// A failed read throws the [DeckFailure] or `StudyFailure` that reports it.
Future<(List<DatedCard>, Map<CardId, CardState>)> readDatedCards(
  DeckSelection decks,
  DeckRepository cards,
  StudyRepository repository,
) async =>
    (await cards.listDatedCards(decks), await repository.statesIn(decks));

/// The decks are in backlog when more than this many days of reviews are due:
/// the due count against this multiple of [dailyLoad].
const backlogDays = 3;

/// How many consecutive cards of a backlog's order are shuffled together.
const backlogBucketSize = 10;

/// The offset from UTC of the device's time zone at [instant].
typedef UtcOffsetAt = Duration Function(DateTime instant);

/// The offset of the time zone the device is in now.
Duration localOffsetAt(DateTime instant) => instant.toLocal().timeZoneOffset;

/// When the study day holding [now] started: the latest [studyDayStartHour]
/// o'clock at or before it, in the time zone [offsetAt] gives.
DateTime studyDayStart(DateTime now, [UtcOffsetAt offsetAt = localOffsetAt]) {
  final wall = now.toUtc().add(offsetAt(now));
  final date = DateTime.utc(wall.year, wall.month, wall.day);
  return wall.hour < studyDayStartHour
      ? _startOn(DateTime.utc(date.year, date.month, date.day - 1), offsetAt)
      : _startOn(date, offsetAt);
}

/// The date of the study day starting at [dayStart], where the user was, as a
/// UTC midnight.
DateTime studyDateOf(
  DateTime dayStart, [
  UtcOffsetAt offsetAt = localOffsetAt,
]) {
  final wall = dayStart.toUtc().add(offsetAt(dayStart));
  return DateTime.utc(wall.year, wall.month, wall.day);
}

/// The calendar date, at midnight UTC, of the study day holding an instant, in
/// the time zone [offsetAt] gives. A day's start and end are worked out once
/// and every instant between them takes its date, so dating a long history
/// costs one time-zone calculation a day studied, not one an answer.
DateTime Function(DateTime) studyDates([UtcOffsetAt offsetAt = localOffsetAt]) {
  // The days worked out, in the order of their starts.
  final days = <({DateTime start, DateTime end, DateTime date})>[];
  return (instant) {
    // The first day starting after the instant: the one before it is the only
    // one to hold it.
    var low = 0;
    var high = days.length;
    while (low < high) {
      final middle = (low + high) >> 1;
      if (days[middle].start.isAfter(instant)) {
        high = middle;
      } else {
        low = middle + 1;
      }
    }
    if (low > 0 && instant.isBefore(days[low - 1].end)) {
      return days[low - 1].date;
    }
    final start = studyDayStart(instant, offsetAt);
    final date = studyDateOf(start, offsetAt);
    days.insert(low, (
      start: start,
      end: studyDayEnd(start, offsetAt),
      date: date,
    ));
    return date;
  };
}

/// When the study day of [date] starts, in the time zone [offsetAt] gives.
DateTime studyDayOn(DateTime date, [UtcOffsetAt offsetAt = localOffsetAt]) =>
    _startOn(date, offsetAt);

/// The [studyDayStartHour] o'clock of the calendar [date] in the time zone
/// [offsetAt] gives, read again at the instant it names so that a change of
/// offset between [date]'s midnight and then is applied.
DateTime _startOn(DateTime date, UtcOffsetAt offsetAt) {
  final wall = DateTime.utc(date.year, date.month, date.day, studyDayStartHour);
  return wall.subtract(offsetAt(wall.subtract(offsetAt(wall))));
}

/// When the study day starting at [dayStart] ends: the start of the next one,
/// in the time zone [offsetAt] gives.
DateTime studyDayEnd(
  DateTime dayStart, [
  UtcOffsetAt offsetAt = localOffsetAt,
]) {
  final wall = dayStart.toUtc().add(offsetAt(dayStart));
  return _startOn(DateTime.utc(wall.year, wall.month, wall.day + 1), offsetAt);
}

/// Today's study day as the queue reads it.
final class StudyDay {
  const StudyDay({
    required this.start,
    required this.end,
    required this.newCardsLeft,
    required this.extra,
    this.waiting = const {},
  });

  /// The study day holding [now], which takes [newCards] new cards, and in
  /// which the user first answered each card of [firstAnswers] at its time,
  /// across every deck, in the order given. The day's new cards are those
  /// first answered in it in the order answered, up to [newCards]; any first
  /// answered after them is [extra] (ADR 0087), with the [extraReviews].
  factory StudyDay.at(
    DateTime now, {
    required Map<CardId, DateTime> firstAnswers,
    required int newCards,
    Iterable<CardId> extraReviews = const [],
    Set<CardId> waiting = const {},
    UtcOffsetAt offsetAt = localOffsetAt,
  }) {
    final start = studyDayStart(now, offsetAt);
    final end = studyDayEnd(start, offsetAt);
    final taken =
        [
          for (final (index, MapEntry(key: card, value: at))
              in firstAnswers.entries.indexed)
            if (!at.isBefore(start) && at.isBefore(end))
              (card: card, at: at, index: index),
        ]..sort((a, b) {
          // Answers at the same instant keep the order they were given in.
          final byTime = a.at.compareTo(b.at);
          return byTime != 0 ? byTime : a.index.compareTo(b.index);
        });
    return StudyDay(
      start: start,
      end: end,
      newCardsLeft: max(0, newCards - taken.length),
      extra: {
        for (final first in taken.skip(newCards)) first.card,
        ...extraReviews,
      },
      waiting: waiting,
    );
  }

  final DateTime start;

  /// When the next study day starts.
  final DateTime end;

  /// How many new cards the day still takes: its new cards less the cards
  /// first answered in it, never below zero.
  final int newCardsLeft;

  /// The cards answered in the day past its new cards and its reviews: studied
  /// on past the day's plan, they are counted apart from it, never in its goal.
  final Set<CardId> extra;

  /// The due cards the day has no room for, across every deck. They keep their
  /// due time, so a later day takes them before any due after them (ADR 0289).
  final Set<CardId> waiting;

  /// Whether a card due at [due] is due by the end of this day.
  bool holds(DateTime due) => due.isBefore(end);
}

/// The cards a session studies, as [selectQueue] selects them.
final class SelectedQueue<C extends DatedCard> {
  const SelectedQueue(
    this.cards, {
    required this.fresh,
    required this.backlog,
    this.waiting = const [],
  });

  /// The due cards the day takes, then as many new ones as it has left, oldest
  /// first. In a backlog the due cards come earliest due first.
  final List<C> cards;

  /// How many of [cards], the last ones, are new.
  final int fresh;

  /// The due cards that wait for a later day ([StudyDay.waiting]), earliest
  /// due first.
  final List<C> waiting;

  /// Whether the decks are in backlog.
  final bool backlog;
}

/// The reviews a day [states] ask for at their current intervals: the sum,
/// over every reviewed card, of one over its interval in days, at least one.
double dailyLoad(Iterable<CardState> states) {
  var load = 0.0;
  for (final state in states) {
    final days =
        state.due.difference(state.lastReview).inSeconds /
        Duration.secondsPerDay;
    load += 1 / max(days, 1);
  }
  return load;
}

/// The cards a session in [day] studies, from [cards] and the stored [states]
/// of those reviewed. A card is due when it falls due before [day] ends.
///
/// It takes every due card but those [StudyDay.waiting], then as many cards
/// with no state as [day] has left, oldest first by creation time. The cards
/// are in backlog when more than [backlogDays] of [dailyLoad] are due, waiting
/// or not: the due cards then come earliest due first, ties in the order read.
SelectedQueue<C> selectQueue<C extends DatedCard>(
  List<C> cards,
  Map<CardId, CardState> states,
  StudyDay day,
) {
  final due = <({int position, C card, DateTime due})>[];
  final reviewed = <CardState>[];
  for (final (position, card) in cards.indexed) {
    final state = states[card.id];
    if (state == null) continue;
    reviewed.add(state);
    if (day.holds(state.due)) {
      due.add((position: position, card: card, due: state.due));
    }
  }
  final earliest = List.of(due)
    ..sort((a, b) {
      // List.sort is not stable, so equal due times keep the order read.
      final byDue = a.due.compareTo(b.due);
      return byDue != 0 ? byDue : a.position.compareTo(b.position);
    });
  final backlog = due.length > backlogDays * dailyLoad(reviewed);
  final fresh = newCards(cards, states).take(day.newCardsLeft).toList();
  return SelectedQueue(
    [
      for (final entry in backlog ? earliest : due)
        if (!day.waiting.contains(entry.card.id)) entry.card,
      ...fresh,
    ],
    fresh: fresh.length,
    backlog: backlog,
    waiting: [
      for (final entry in earliest)
        if (day.waiting.contains(entry.card.id)) entry.card,
    ],
  );
}

/// The cards of [cards] with no stored state in [states], oldest first by
/// creation time, ties in the order read: the order the day's new cards are
/// taken in, and those past them.
List<C> newCards<C extends DatedCard>(
  List<C> cards,
  Map<CardId, CardState> states,
) {
  final fresh = [
    for (final (position, card) in cards.indexed)
      if (!states.containsKey(card.id)) (position: position, card: card),
  ];
  fresh.sort((a, b) {
    final byAge = a.card.createdAt.compareTo(b.card.createdAt);
    return byAge != 0 ? byAge : a.position.compareTo(b.position);
  });
  return [for (final entry in fresh) entry.card];
}

/// The cards a session opens with, in an order drawn from [random]: [queue]'s
/// due cards, then its new ones, oldest first, so a card due comes before every
/// new one (ADR 0290). The session puts the cards still on "Don't know" back
/// itself.
///
/// Every order of the due cards is equally likely, but in backlog, where each
/// run of [backlogBucketSize] consecutive ones is shuffled in its place, so
/// earlier due cards still come first. Each draw picks the card for the next
/// place from those of its run not yet placed, the first of them on a draw of
/// 0, so an all-zero [random] keeps [queue]'s order.
List<C> orderQueue<C extends DatedCard>(SelectedQueue<C> queue, Random random) {
  final ordered = List.of(queue.cards);
  final due = ordered.length - queue.fresh;
  final run = queue.backlog ? backlogBucketSize : max(due, 1);
  for (var start = 0; start < due; start += run) {
    final end = min(start + run, due);
    for (var place = start; place < end - 1; place++) {
      final pick = place + random.nextInt(end - place);
      final card = ordered[pick];
      ordered[pick] = ordered[place];
      ordered[place] = card;
    }
  }
  return ordered;
}

/// Puts [card] back into [queue], the cards still to show with the next one
/// first, so that a gap drawn from [random] between [reshowGapMin] and
/// [reshowGapMax] other cards come before it, or as many as remain.
void reinsert(List<Card> queue, Card card, Random random) {
  final gap = reshowGapMin + random.nextInt(reshowGapMax - reshowGapMin + 1);
  queue.insert(min(gap, queue.length), card);
}

/// The start of the study day before the one starting at [dayStart].
DateTime studyDayBefore(DateTime dayStart, UtcOffsetAt offsetAt) =>
    studyDayStart(dayStart.subtract(const Duration(seconds: 1)), offsetAt);
