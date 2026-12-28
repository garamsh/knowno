import '../../deck/deck.dart' show CardId, DatedCard;
import 'model.dart';
import 'queue.dart';
import 'rust/api/engine.dart' show Model;
import 'scheduler.dart';
import 'study_repository.dart';
import 'study_time.dart';
import 'today.dart';

/// How many days after today the count of the cards ahead covers.
const upcomingDays = 7;

/// How long after a study day's start its cards are taken to be studied: the
/// middle of the day.
const _studiedAfter = Duration(hours: 12);

/// A kind of card as the days ahead answer it: the share missed at the first
/// answer of a day, and the cards of it the days have taken so far.
final class _Kind {
  _Kind(this.misses);

  final double misses;
  var taken = 0;
}

/// The cards each of the [upcomingDays] study days after today is expected to
/// hold, tomorrow's first, across every deck (ADR 0356).
///
/// Each day is taken as finished: today with the cards it has [left], then every
/// day with the cards [dayAfter] gives it, which is how today's own are counted.
/// A card answered comes back when the engine schedules it, the user missing
/// the share of cards they have missed until now. No card is added.
///
/// [states] are the states of the live cards reviewed, [unstarted] the number
/// of those never answered, and [days] the study days of the window, oldest
/// first, today's the last where it [answered] any.
Future<List<int>> daysAhead(
  Scheduler scheduler, {
  required Map<CardId, CardState> states,
  required int unstarted,
  required ({Set<CardId> reviews, int fresh}) left,
  required List<StudyDayTotal> days,
  required bool answered,
  required int dailyMinutes,
  required Model model,
  required DateTime now,
  UtcOffsetAt offsetAt = localOffsetAt,
}) async {
  final habits = habitsOf(days);
  final reviews = _Kind(habits.reviewMisses);
  final news = _Kind(habits.newMisses);
  final studied = [...days];
  // The earliest due first, a tie going to the lower card id, as a day takes
  // them; a card studied ahead goes behind those already due then.
  final waiting = [
    for (final MapEntry(key: id, value: state)
        in (states.entries.toList()..sort((a, b) {
          final byDue = a.value.due.compareTo(b.value.due);
          return byDue != 0 ? byDue : a.key.value.compareTo(b.key.value);
        })))
      if (!left.reviews.contains(id)) state,
  ];

  /// Studies [taken] and [fresh] new cards at [at] in the day that ends at
  /// [end], and adds its total to [studied], to today's own with [more].
  Future<void> study(
    List<CardState> taken,
    int fresh, {
    required DateTime at,
    required DateTime end,
    bool more = false,
  }) async {
    if (taken.isEmpty && fresh == 0) return;
    Future<List<StudiedCard>> of(List<CardState?> cards, _Kind kind) async {
      if (cards.isEmpty) return const [];
      final after = await scheduler.studyAhead(
        cards,
        model,
        at: at,
        until: at.add(Duration(minutes: dailyMinutes)),
        dayEnd: end,
        misses: kind.misses,
        before: kind.taken,
      );
      kind.taken += cards.length;
      return after;
    }

    final reviewed = await of(taken, reviews);
    final started = await of(List.filled(fresh, null), news);
    final after = [...reviewed, ...started];
    final answers = after.fold(0, (sum, card) => sum + card.answers);
    int missed(List<StudiedCard> cards) =>
        cards.where((card) => card.missed).length;
    final total = (
      reviewMs: ((answers - fresh) * habits.laterMs).round(),
      reviews: answers - fresh,
      firstMs: (fresh * habits.firstMs).round(),
      firstAnswers: fresh,
      reviewCards: taken.length,
      firstMisses: missed(started),
      reviewMisses: missed(reviewed),
    );
    studied.add(more ? _sum(studied.removeLast(), total) : total);
    if (studied.length > studyDayWindow) studied.removeAt(0);
    waiting.addAll([for (final card in after) card.state]);
    // List.sort is not stable, so equal due times keep their order by position.
    final ordered = waiting.indexed.toList()
      ..sort((a, b) {
        final byDue = a.$2.due.compareTo(b.$2.due);
        return byDue != 0 ? byDue : a.$1.compareTo(b.$1);
      });
    waiting.setAll(0, [for (final (_, state) in ordered) state]);
  }

  var end = studyDayEnd(studyDayStart(now, offsetAt), offsetAt);
  await study(
    [
      for (final MapEntry(key: id, value: state) in states.entries)
        if (left.reviews.contains(id)) state,
    ],
    left.fresh,
    at: now,
    end: end,
    more: answered,
  );
  var unstartedLeft = unstarted - left.fresh;
  final counts = <int>[];
  while (counts.length < upcomingDays) {
    final start = end;
    end = studyDayEnd(start, offsetAt);
    final due = waiting.takeWhile((state) => state.due.isBefore(end)).length;
    final day = dayAfter(
      studied,
      due: due,
      unstarted: unstartedLeft,
      dailyMinutes: dailyMinutes,
      model: model,
    );
    counts.add(day.reviews + day.fresh);
    final taken = waiting.sublist(0, day.reviews);
    waiting.removeRange(0, day.reviews);
    unstartedLeft -= day.fresh;
    await study(taken, day.fresh, at: start.add(_studiedAfter), end: end);
  }
  return counts;
}

StudyDayTotal _sum(StudyDayTotal a, StudyDayTotal b) => (
  reviewMs: a.reviewMs + b.reviewMs,
  reviews: a.reviews + b.reviews,
  firstMs: a.firstMs + b.firstMs,
  firstAnswers: a.firstAnswers + b.firstAnswers,
  reviewCards: a.reviewCards + b.reviewCards,
  firstMisses: a.firstMisses + b.firstMisses,
  reviewMisses: a.reviewMisses + b.reviewMisses,
);

/// [daysAhead] at [now] of the live [cards] and their [states], every deck's,
/// from what [repository] stores.
///
/// A failed read throws the `StudyFailure` that reports it, and a refused card
/// the `SchedulingFailure`.
Future<List<int>> readDaysAhead(
  Scheduler scheduler,
  StudyRepository repository, {
  required List<DatedCard> cards,
  required Map<CardId, CardState> states,
  required DateTime now,
  UtcOffsetAt offsetAt = localOffsetAt,
}) async {
  final (:day, load: _, started: _, :dailyMinutes) = await readStudyDay(
    repository,
    now,
    offsetAt,
  );
  final answers = await repository.answersSince(day.start);
  final live = {for (final card in cards) card.id};
  final plan = dayPlanOf(cards, states, day, [
    for (final answer in answers)
      if (live.contains(answer.card))
        (card: answer.card, answer: answer.answer, at: answer.at),
  ]);
  final left = [...plan.selected.cards, ...plan.relearn];
  final reviews = {
    for (final card in left)
      if (states.containsKey(card.id)) card.id,
  };
  return daysAhead(
    scheduler,
    states: states,
    unstarted: newCards(cards, states).length,
    left: (reviews: reviews, fresh: left.length - reviews.length),
    days: await readStudyDays(repository, day.end, offsetAt),
    // An answer dated past the day, by a clock set wrong, is not in its total.
    answered: answers.any((answer) => answer.at.isBefore(day.end)),
    dailyMinutes: dailyMinutes,
    model: latestModel(await repository.scheduleModels()),
    now: now,
    offsetAt: offsetAt,
  );
}
