import 'dart:math';

import '../../deck/deck.dart' show CardId;
import 'daily_goal.dart';
import 'day_progress.dart' show statesBefore;
import 'exam_cards.dart';
import 'exam_today.dart';
import 'exam_goal.dart';
import 'model.dart';
import 'queue.dart';
import 'rust/api/engine.dart' show Model;
import 'scheduler.dart';
import 'study_order.dart';
import 'study_repository.dart';
import 'study_time.dart';
import 'study_time_read.dart';
import 'time_goal.dart';

/// How many days after today the count of the cards ahead covers.
const upcomingDays = 7;

/// How long after a study day's start its cards are taken to be studied: the
/// middle of the day.
const _studiedAfter = Duration(hours: 12);

/// The exam that is on as [daysAhead] reads it: the live reviewed cards of its
/// notes, how many of theirs are not started, and what its goal of today still
/// holds of its reviews and new cards.
typedef ExamAhead = ({
  ExamToday on,
  Set<CardId> cards,
  int unstarted,
  ({int reviews, int fresh}) head,
});

/// A card started has no id to be told by, so the order it was started in
/// stands for one.
CardId _newId(int order) => CardId('new ${'$order'.padLeft(6, '0')}');

/// The cards each of the [upcomingDays] study days after today is expected to
/// hold, tomorrow's first, across every deck (ADR 0366, ADR 0371).
///
/// Each day takes its goal's reviews ([dayShares]), the earliest due first, by
/// the usual of [days], which stands for the whole week, and leaves the rest to
/// the day after; with no day to tell the usual it takes them all. Beside them
/// it starts its goal's new cards while the [unstarted] ones last. Today is
/// finished first: the cards of [left] missed in it, then its others and its new
/// cards up to its goal. A card answered comes back when the engine schedules
/// it, the user missing the share of reviews they have missed until now. No card
/// is added.
///
/// With [studyMinutes], each day is the one that picked time makes
/// ([timeDayOf], ADR 0381).
///
/// While [exam] is on, today and each day before the exam's take the exam's goal
/// over the cards of its notes alone ([examGoalOf]), and the exam's day their due
/// ones (ADR 0376).
///
/// [states] are the states of the live cards reviewed, [left] those of them
/// today has left ([dueCards]), [before] the state each of those answered today
/// with an earlier answer had as the day started, [startedToday] the cards first
/// answered today, and [days] the study days of the window before today, oldest
/// first.
Future<List<int>> daysAhead(
  Scheduler scheduler, {
  required Map<CardId, CardState> states,
  required Set<CardId> left,
  required Map<CardId, CardState> before,
  required int startedToday,
  required int unstarted,
  required List<StudyDayTotal> days,
  required Model model,
  required DateTime now,
  UtcOffsetAt offsetAt = localOffsetAt,
  int? studyMinutes,
  ExamAhead? exam,
}) async {
  final misses = habitsOf(days).reviewMisses;
  final pace = paceOf(days, model: model);
  final usual = usualCards(days);
  final current = {...states};
  var studied = 0;
  var begun = 0;

  /// The cards due before [end], the earliest first, a tie going to the lower
  /// card id, so every client takes and misses the same ones.
  List<CardId> dueBy(DateTime end) =>
      [
        for (final MapEntry(key: id, value: state) in current.entries)
          if (state.due.isBefore(end)) id,
      ]..sort((a, b) {
        final byDue = current[a]!.due.compareTo(current[b]!.due);
        return byDue != 0 ? byDue : a.value.compareTo(b.value);
      });

  /// The goal of the study day that starts at [start], with [news] cards not
  /// started.
  ({int reviews, int fresh}) goalOf(
    DateTime start,
    Set<CardId> answered,
    Map<CardId, CardState> earlier,
    int news,
  ) {
    final due = dueCountsOf(
      current,
      start: start,
      answered: answered,
      before: earlier,
      offsetAt: offsetAt,
    );
    if (studyMinutes == null) {
      return dayShares(due, usual: usual, unstarted: news);
    }
    final day = timeDayOf(studyMinutes, (
      due: due,
      unstarted: news,
      pace: pace,
    ));
    return (reviews: day.reviews, fresh: day.fresh);
  }

  /// Studies [cards] and [fresh] new cards at [at], for as long as they take at
  /// the user's pace, in the day that ends at [end].
  Future<void> study(
    List<CardId> cards, {
    required int fresh,
    required DateTime at,
    required DateTime end,
  }) async {
    final taken = cards.length + fresh;
    if (taken == 0) return;
    final after = await scheduler.studyAhead(
      [
        for (final card in cards) current[card],
        for (var i = 0; i < fresh; i++) null,
      ],
      model,
      at: at,
      until: at.add(
        Duration(
          milliseconds: cards.length * pace.reviewMs + fresh * pace.firstMs,
        ),
      ),
      dayEnd: end,
      misses: misses,
      before: studied,
    );
    studied += taken;
    for (final (index, card) in cards.indexed) {
      current[card] = after[index].state;
    }
    for (final card in after.skip(cards.length)) {
      // A card started has no id to be told by, so the order it was started in
      // stands for one.
      current[_newId(++begun)] = card.state;
    }
  }

  final theirs = {...?exam?.cards};
  var theirNews = exam?.unstarted ?? 0;

  /// Studies as `study` does, the new cards started being of the exam's notes.
  Future<void> studyExam(
    List<CardId> cards, {
    required int fresh,
    required DateTime at,
    required DateTime end,
  }) async {
    final first = begun;
    await study(cards, fresh: fresh, at: at, end: end);
    for (var order = first + 1; order <= begun; order++) {
      theirs.add(_newId(order));
    }
    theirNews -= fresh;
  }

  var start = studyDayStart(now, offsetAt);
  var end = studyDayEnd(start, offsetAt);
  final answered = {
    for (final MapEntry(key: id, value: state) in states.entries)
      if (!state.lastReview.isBefore(start)) id,
  };
  final waiting = dueBy(end).where((id) => !answered.contains(id)).toList();
  var news = unstarted;

  /// The cards of the exam's notes due before the exam, [daysLeft] study days
  /// before it, in the day that ends at [end].
  Iterable<CardId> dueOfExam(int daysLeft, DateTime end) =>
      dueBy(daysLeft == 1 ? studyDayEnd(end, offsetAt) : end)
          .where(theirs.contains);

  final left0 = [
    for (final id in left)
      if (answered.contains(id)) id,
  ];
  if (exam != null) {
    final due = dueOfExam(
      exam.on.daysLeft,
      end,
    ).where((id) => !answered.contains(id)).take(exam.head.reviews).toList();
    news -= exam.head.fresh;
    await studyExam(
      [...left0, ...due],
      fresh: exam.head.fresh,
      at: now,
      end: end,
    );
  } else {
    final today = goalOf(start, answered, before, unstarted + startedToday);
    final freshToday = max(0, today.fresh - startedToday);
    news -= freshToday;
    await study(
      [...left0, ...waiting.take(max(0, today.reviews - before.length))],
      fresh: freshToday,
      at: now,
      end: end,
    );
  }
  final counts = <int>[];
  while (counts.length < upcomingDays) {
    start = end;
    end = studyDayEnd(start, offsetAt);
    final daysLeft = exam == null ? -1 : exam.on.daysLeft - counts.length - 1;
    if (exam != null && daysLeft >= 0) {
      final cards = examCardsOf(
        current.keys.where(theirs.contains),
        states: current,
        answeredToday: const {},
        answeredBefore: const {},
        start: start,
        offsetAt: offsetAt,
      );
      final goal = examGoalOf(
        days,
        daysLeft: daysLeft,
        savedDaysLeft: exam.on.savedDaysLeft,
        savedDays: exam.on.savedDays,
        cards: (unstarted: theirNews, started: cards.started),
        model: model,
      );
      final taken = dueOfExam(daysLeft, end).take(goal.reviews).toList();
      news -= goal.fresh;
      counts.add(taken.length + goal.fresh);
      await studyExam(
        taken,
        fresh: goal.fresh,
        at: start.add(_studiedAfter),
        end: end,
      );
      continue;
    }
    final goal = goalOf(start, const {}, const {}, news);
    final cards = dueBy(end).take(goal.reviews).toList();
    news -= goal.fresh;
    counts.add(cards.length + goal.fresh);
    await study(
      cards,
      fresh: goal.fresh,
      at: start.add(_studiedAfter),
      end: end,
    );
  }
  return counts;
}

/// [daysAhead] at [now] of the live cards' [states], every deck's, and the
/// [unstarted] cards beside them, from what [repository] stores.
///
/// A failed read throws the `StudyFailure` that reports it, and a refused card
/// the `SchedulingFailure`.
Future<List<int>> readDaysAhead(
  Scheduler scheduler,
  StudyRepository repository, {
  required Map<CardId, CardState> states,
  required int unstarted,
  required DateTime now,
  UtcOffsetAt offsetAt = localOffsetAt,
  ExamAhead? exam,
}) async {
  final start = studyDayStart(now, offsetAt);
  final answers = [
    for (final answer in await repository.answersSince(start))
      if (states.containsKey(answer.card))
        (card: answer.card, answer: answer.answer, at: answer.at),
  ];
  final answered = {for (final answer in answers) answer.card};
  final before = await statesBefore(
    scheduler,
    repository,
    answered.toList(),
    start,
  );
  return daysAhead(
    scheduler,
    states: states,
    left: dueCards(
      states.keys,
      states,
      answers,
      StudyDay(
        start: start,
        end: studyDayEnd(start, offsetAt),
        newCardsLeft: 0,
        extra: const {},
      ),
    ),
    before: before,
    startedToday: answered.length - before.length,
    unstarted: unstarted,
    days: await readStudyDays(repository, start, offsetAt),
    model: latestModel(await repository.scheduleModels()),
    now: now,
    offsetAt: offsetAt,
    studyMinutes: (await readStudyTime(repository, now, offsetAt))?.chosen,
    exam: exam,
  );
}
