import 'dart:async';
import 'dart:math';

import '../../deck/deck.dart' show CardId;
import 'model.dart';
import 'queue.dart';
import 'rust/api/engine.dart' show Answer, Model;
import 'scheduler.dart' show latestModel;
import 'study_repository.dart';

/// One study day's answers, each counted up to [answerCapMs]: the time and
/// number of the answers that were not their card's first, and of those that
/// were; the number of the day's review cards, those with an answer before the
/// day; and how many of those that were first, and of the review cards' first
/// answers of the day, were "Don't know". A card first answered in the day is a
/// new card, whose later answers in it are reviews too.
typedef StudyDayTotal = ({
  int reviewMs,
  int reviews,
  int firstMs,
  int firstAnswers,
  int reviewCards,
  int firstMisses,
  int reviewMisses,
});

/// How long one card is expected to take the user in a study day, every answer
/// to it counted, in milliseconds: a review card, and a new card on its first
/// day.
final class Pace {
  const Pace({required this.reviewMs, required this.firstMs});

  final int reviewMs;
  final int firstMs;

  /// The whole minutes [reviews] reviews and [fresh] new cards take, rounded
  /// up.
  int minutes({required int reviews, required int fresh}) =>
      ((reviews * reviewMs + fresh * firstMs) / 60000).ceil();

  @override
  bool operator ==(Object other) =>
      other is Pace && other.reviewMs == reviewMs && other.firstMs == firstMs;

  @override
  int get hashCode => Object.hash(reviewMs, firstMs);

  @override
  String toString() => 'Pace(review: $reviewMs ms, first: $firstMs ms)';
}

/// The mean of a kind over [days], the study days of the window, oldest first:
/// the sum of [sum] over the sum of [n], each day weighted
/// 0.5^(age / [paceHalfLife]); and the [count] of the kind, unweighted. The mean
/// is 0 with none.
({double mean, int count}) _weighted(
  List<StudyDayTotal> days,
  int Function(StudyDayTotal) sum,
  int Function(StudyDayTotal) n,
) {
  var total = 0.0;
  var number = 0.0;
  var count = 0;
  for (final (index, day) in days.indexed) {
    final weight = pow(0.5, (days.length - 1 - index) / paceHalfLife);
    total += weight * sum(day);
    number += weight * n(day);
    count += n(day);
  }
  return (mean: count == 0 ? 0 : total / number, count: count);
}

/// The user's own mean of a kind, as [_weighted] takes it, with [unknown]
/// counted as [paceMinimum] more of the kind.
double _own(
  List<StudyDayTotal> days,
  int Function(StudyDayTotal) sum,
  int Function(StudyDayTotal) n, {
  required double unknown,
}) {
  final (:mean, :count) = _weighted(days, sum, n);
  return (mean * count + unknown * paceMinimum) / (count + paceMinimum);
}

/// The time of one answer of a kind by ADR 0085, in whole milliseconds, at
/// least one, or [defaultAnswerMs] with fewer than [paceMinimum].
int _msPerAnswer(
  List<StudyDayTotal> days,
  int Function(StudyDayTotal) ms,
  int Function(StudyDayTotal) n,
) {
  final (:mean, :count) = _weighted(days, ms, n);
  return count < paceMinimum ? defaultAnswerMs : max(1, mean.round());
}

/// The user's [Pace] after [days], the study days of the window, oldest first,
/// scheduled by [model]: the answers a card of each kind is expected to take in
/// a day, by how often the user misses the kind's first and how the day shows a
/// card again (ADR 0329), at the time the user's own answers take (ADR 0335).
Pace paceOf(List<StudyDayTotal> days, {required Model model}) =>
    _paceBy(habitsOf(days), model);

/// How the user answers, from their own answers and the defaults they start at
/// (ADR 0335): the time of a card's first answer and of any later one, in
/// milliseconds, and the shares of new cards missed at their first answer and
/// of review cards at their first of a day.
typedef Habits = ({
  double firstMs,
  double laterMs,
  double newMisses,
  double reviewMisses,
});

/// The user's [Habits] after [days], the study days of the window, oldest
/// first.
Habits habitsOf(List<StudyDayTotal> days) => (
  firstMs: _own(
    days,
    (day) => day.firstMs,
    (day) => day.firstAnswers,
    unknown: defaultAnswerMs.toDouble(),
  ),
  laterMs: _own(
    days,
    (day) => day.reviewMs,
    (day) => day.reviews,
    unknown: defaultAnswerMs.toDouble(),
  ),
  newMisses: _own(
    days,
    (day) => day.firstMisses,
    (day) => day.firstAnswers,
    unknown: defaultNewMissPercent / 100,
  ),
  reviewMisses: _own(
    days,
    (day) => day.reviewMisses,
    (day) => day.reviewCards,
    unknown: defaultReviewMissPercent / 100,
  ),
);

Pace _paceBy(Habits habits, Model model) {
  final (:firstMs, :laterMs, :newMisses, :reviewMisses) = habits;
  // A missed card is shown until it is known.
  const untilKnown = 100 / missedRecallPercent;
  // Under FSRS-7 a new card missed first comes once more within the day after
  // that, and is shown until it is known again when it is missed then.
  final onceMore = switch (model) {
    Model.fsrs7 => 1 + (100 - knownRecallPercent) / 100 * untilKnown,
    Model.fsrs6 => 0,
  };
  return Pace(
    reviewMs: (laterMs * (1 + reviewMisses * untilKnown)).round(),
    firstMs: (firstMs + laterMs * newMisses * (untilKnown + onceMore)).round(),
  );
}

/// What a study day's new cards and reviews are counted from, as the day stood
/// when it started, across every deck (ADR 0283, ADR 0289, ADR 0335).
final class DayLoad {
  /// The load of a day with [due] reviews due, after [days], the study days of
  /// the window, oldest first, scheduled by [model].
  factory DayLoad.of(
    List<StudyDayTotal> days, {
    required int due,
    required Model model,
  }) {
    final past = days.skip(max(0, days.length - (reviewAverageDays - 1)));
    return DayLoad._(
      due: due,
      pace: paceOf(days, model: model),
      pastDays: past.length,
      pastReviews: past.fold(0, (sum, day) => sum + day.reviewCards),
      answerMs: (
        review: _msPerAnswer(days, (day) => day.reviewMs, (day) => day.reviews),
        first: _msPerAnswer(
          days,
          (day) => day.firstMs,
          (day) => day.firstAnswers,
        ),
      ),
    );
  }

  const DayLoad._({
    required this.due,
    required this.pace,
    required this._pastDays,
    required this._pastReviews,
    required this._answerMs,
  });

  /// The reviews due in the day.
  final int due;

  /// The user's pace.
  final Pace pace;

  /// The number of the study days before the day that its reviews are averaged
  /// with, and the number of their review cards.
  final int _pastDays;
  final int _pastReviews;

  /// The time of one answer, a review and a first answer, which ADR 0085
  /// counted a day's new cards by.
  final ({int review, int first}) _answerMs;

  /// How many new cards the day takes at [minutes] a day, never below zero:
  /// the fewest of
  ///
  /// - those that fill the time the reviews leave, the reviews averaged over
  ///   the [reviewAverageDays] study days to this one, so that one heavy or
  ///   light day does not move the new cards;
  /// - those that keep the day within [dayCeilingPercent] of the minutes;
  /// - those whose reviews, [reviewsPerNewCard] a day for each, will fit in
  ///   the minutes with them;
  /// - those of ADR 0085's formula, so that a day finished by it stays
  ///   finished when a client starts counting by this one.
  int newCards(int minutes) {
    final day = minutes * Duration.millisecondsPerMinute;
    final reviews = due * pace.reviewMs;
    final averagedDays = _pastDays + 1;
    return max(
      0,
      [
        (day * averagedDays - (_pastReviews + due) * pace.reviewMs) ~/
            (averagedDays * pace.firstMs),
        (_ceilingMs(minutes) - reviews) ~/ pace.firstMs,
        day ~/ (pace.firstMs + reviewsPerNewCard * pace.reviewMs),
        (day - due * _answerMs.review) ~/ _answerMs.first,
      ].reduce(min),
    );
  }

  /// How many review cards the day takes at [minutes] a day, at least one: as
  /// many as keep it within [dayCeilingPercent] of the minutes.
  int reviews(int minutes) => max(1, _ceilingMs(minutes) ~/ pace.reviewMs);

  int _ceilingMs(int minutes) =>
      minutes * Duration.millisecondsPerMinute * dayCeilingPercent ~/ 100;
}

/// The review and the new cards the study day after [days] is expected to take at
/// [dailyMinutes] a day, and their whole minutes, rounded up: of [due] reviews due before it ends
/// and [unstarted] cards never answered, across every deck. [days] are the study
/// days of the window, oldest first, today's the last, scheduled by [model].
({int reviews, int fresh, int minutes}) dayAfter(
  List<StudyDayTotal> days, {
  required int due,
  required int unstarted,
  required int dailyMinutes,
  required Model model,
}) {
  final load = DayLoad.of(days, due: due, model: model);
  final reviews = min(due, load.reviews(dailyMinutes));
  final fresh = min(unstarted, load.newCards(dailyMinutes));
  return (
    reviews: reviews,
    fresh: fresh,
    minutes: load.pace.minutes(reviews: reviews, fresh: fresh),
  );
}

/// How many study days after today the last of [remaining] never-reviewed
/// cards is first answered, when today takes [today] more of them and every
/// later day [perDay]: 0 when today takes them all; null when they are never
/// all taken, with [perDay] zero and more left than today takes.
int? daysToStartAll({
  required int remaining,
  required int today,
  required int perDay,
}) {
  if (remaining <= today) return 0;
  if (perDay <= 0) return null;
  return (remaining - today + perDay - 1) ~/ perDay;
}

/// [answers] by study day in the zone [offsetAt] gives, oldest first, each
/// answer counted up to [answerCapMs]. A day without an answer has no total.
List<StudyDayTotal> totalsOf(
  Iterable<TimedAnswer> answers, [
  UtcOffsetAt offsetAt = localOffsetAt,
]) {
  final byDay = <DateTime, List<TimedAnswer>>{};
  for (final answer in answers) {
    (byDay[studyDayStart(answer.at, offsetAt)] ??= []).add(answer);
  }
  final starts = byDay.keys.toList()..sort();
  return [for (final start in starts) _totalOf(byDay[start]!, start)];
}

/// [duration] in milliseconds, up to [answerCapMs].
int cappedMs(Duration duration) => min(duration.inMilliseconds, answerCapMs);

/// The total of [answers], those of the study day starting at [start], oldest
/// first.
StudyDayTotal _totalOf(List<TimedAnswer> answers, DateTime start) {
  int msOf(Iterable<TimedAnswer> some) =>
      some.fold(0, (sum, answer) => sum + cappedMs(answer.duration));
  final first = answers.where((answer) => !answer.firstAt.isBefore(answer.at));
  final later = answers.where((answer) => answer.firstAt.isBefore(answer.at));
  final ofReviewCards = <CardId, Answer>{};
  for (final answer in answers) {
    if (answer.firstAt.isBefore(start)) {
      ofReviewCards.putIfAbsent(answer.card, () => answer.answer);
    }
  }
  return (
    reviewMs: msOf(later),
    reviews: later.length,
    firstMs: msOf(first),
    firstAnswers: first.length,
    reviewCards: ofReviewCards.length,
    firstMisses: first
        .where((answer) => answer.answer == Answer.dontKnow)
        .length,
    reviewMisses: ofReviewCards.values
        .where((answer) => answer == Answer.dontKnow)
        .length,
  );
}

/// The totals of the latest [studyDayWindow] study days before [before], the
/// start of a study day, oldest first, read through [repository]: a walk back
/// one study day at a time to the window's first, then its answers.
///
/// A failed read throws the `StudyFailure` that reports it.
Future<List<StudyDayTotal>> readStudyDays(
  StudyRepository repository,
  DateTime before, [
  UtcOffsetAt offsetAt = localOffsetAt,
]) async {
  DateTime? first;
  var end = before;
  for (var day = 0; day < studyDayWindow; day++) {
    final latest = await repository.latestAnswerBefore(end);
    if (latest == null) break;
    first = end = studyDayStart(latest, offsetAt);
  }
  if (first == null) return const [];
  return totalsOf(await repository.answersBetween(first, before), offsetAt);
}

/// What [readStudyDay] reads.
typedef StudyDayRead = ({
  StudyDay day,
  DayLoad load,
  int started,
  int dailyMinutes,
});

/// Today's [StudyDay] at [now], its [load] as it stood when it started, the
/// cards [started] in it, first answered in it, and the [dailyMinutes] it
/// takes, read through [repository] from the stored reviews, card states, daily
/// study minutes and scheduling model, across every deck.
///
/// The day's new cards are its [DayLoad]'s, so answering during
/// the day does not change them: its due reviews are the cards due before it
/// ends that were not answered in it, and the cards answered in it that had an
/// answer before it. It takes [DayLoad.reviews] of those, the ones answered in
/// it first and then the earliest due; the rest are [StudyDay.waiting]. A
/// change of the minutes applies at once.
///
/// A failed read throws the `StudyFailure` that reports it.
Future<StudyDayRead> readStudyDay(
  StudyRepository repository,
  DateTime now, [
  UtcOffsetAt offsetAt = localOffsetAt,
]) async {
  final start = studyDayStart(now, offsetAt);
  final end = studyDayEnd(start, offsetAt);
  final days = await readStudyDays(repository, start, offsetAt);
  final firstToday = <CardId, DateTime>{};
  for (final answer in await repository.answersSince(start)) {
    firstToday.putIfAbsent(answer.card, () => answer.at);
  }
  final earlier = await repository.latestAnswersBefore(
    firstToday.keys.toList(),
    start,
  );
  final due =
      [
        for (final MapEntry(key: card, value: state)
            in (await repository.allStates()).entries)
          if (!firstToday.containsKey(card) && state.due.isBefore(end))
            (card: card, due: state.due),
      ]..sort((a, b) {
        // Every client breaks a tie by the card's id.
        final byDue = a.due.compareTo(b.due);
        return byDue != 0 ? byDue : a.card.value.compareTo(b.card.value);
      });
  final reviewed = firstToday.keys.where(earlier.containsKey).toList();
  final load = DayLoad.of(
    days,
    due: reviewed.length + due.length,
    model: latestModel(await repository.scheduleModels()),
  );
  final firstAnswers = {
    for (final MapEntry(key: card, value: at) in firstToday.entries)
      if (!earlier.containsKey(card)) card: at,
  };
  final minutes = await repository.dailyMinutes() ?? defaultDailyMinutes;
  final reviews = load.reviews(minutes);
  final day = StudyDay.at(
    now,
    firstAnswers: firstAnswers,
    newCards: load.newCards(minutes),
    extraReviews: reviewed.skip(reviews),
    waiting: {
      for (final entry in due.skip(max(0, reviews - reviewed.length)))
        entry.card,
    },
    offsetAt: offsetAt,
  );
  return (
    day: day,
    load: load,
    started: firstAnswers.length,
    dailyMinutes: minutes,
  );
}

/// Reads the study day once for every count that shows it, since it is the same
/// for every deck and read from every reviewed card: the 노트 tab counts each
/// deck it draws. The day read is kept until a row it comes from is written or
/// another study day starts.
class StudyDayReader {
  StudyDayReader(this._repository, this._clock, this._offsetAt) {
    _changes = _repository.dayChanges.listen((_) => _kept = null);
  }

  final StudyRepository _repository;
  final DateTime Function() _clock;
  final UtcOffsetAt _offsetAt;
  late final StreamSubscription<void> _changes;

  ({DateTime start, DateTime end, Future<StudyDayRead> read})? _kept;

  /// Today's study day, holding every answer given before the call.
  ///
  /// A failed read throws the `StudyFailure` that reports it, and is not kept.
  Future<StudyDayRead> read() async {
    await _repository.written;
    final now = _clock();
    final start = studyDayStart(now, _offsetAt);
    final end = studyDayEnd(start, _offsetAt);
    if (_kept case final kept? when kept.start == start && kept.end == end) {
      return kept.read;
    }
    final kept = (
      start: start,
      end: end,
      read: readStudyDay(_repository, now, _offsetAt),
    );
    _kept = kept;
    try {
      return await kept.read;
    } on Object {
      if (identical(_kept?.read, kept.read)) _kept = null;
      rethrow;
    }
  }

  void close() => unawaited(_changes.cancel());
}
