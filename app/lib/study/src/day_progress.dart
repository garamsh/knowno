import 'dart:math';

import '../../database/database.dart'
    show ReviewRow, ScheduleModelRow, StudyGoalRow;
import '../../deck/deck.dart'
    show CardId, DatedCard, DeckRepository, DeckSelection;
import 'daily_goal.dart';
import 'day_count.dart';
import 'exam_today.dart';
import 'failure.dart';
import 'model.dart' show CardState;
import 'queue.dart';
import 'scheduler.dart' show Scheduler, latestModel;
import 'study_goals.dart';
import 'study_repository.dart';
import 'study_time.dart';
import 'study_time_read.dart';
import 'time_goal.dart';

/// Today's goal over every deck (ADR 0366): how many cards it holds; how many
/// distinct cards were answered today, and how many of them answered "Know",
/// past the goal too (ADR 0389); how many cards are left on any deck; how many
/// reviews the day had due as it started, and those of them the goal holds; the reviews and
/// new cards the goal still holds, which a session takes first; whether the day
/// is met; the whole minutes the goal takes, null where too few answers tell
/// them; the picked study time, where today is counted from it (ADR 0381); and
/// its minutes wherever the time is open, an exam on or not, null where not.
typedef DayProgress = ({
  int goal,
  int finished,
  int drawn,
  int cards,
  int due,
  int reviews,
  ({int reviews, int fresh}) head,
  bool met,
  int? minutes,
  DayTime? time,
  int? studyMinutes,
});

/// The [DayProgress] of the study day holding [now], from what is stored,
/// writing nothing.
///
/// A goal stored for the day stands. Until one is, it is counted from the day
/// as it stood when it started, so answering does not move it. While an exam is
/// on, it is counted from its notes' cards ([examDayOf]).
///
/// A failed read throws the `DeckFailure` or `StudyFailure` that reports it.
Future<DayProgress> readDayProgress(
  DeckRepository decks,
  StudyRepository repository,
  Scheduler scheduler,
  DateTime now, [
  UtcOffsetAt offsetAt = localOffsetAt,
]) async {
  final start = studyDayStart(now, offsetAt);
  final every = DeckSelection.of([
    for (final deck in await decks.watchDecks().first) deck.id,
  ]);
  final (cards, states) = every == null
      ? (const <DatedCard>[], const <CardId, CardState>{})
      : await readDatedCards(every, decks, repository);
  final count = dayCountOf([
    for (final answer in await repository.answersSince(start))
      (card: answer.card, answer: answer.answer),
  ]);
  final answered = count.drawn;
  final before = await statesBefore(
    scheduler,
    repository,
    answered.toList(),
    start,
  );
  final goals = await repository.goals();
  final day = goalDay(studyDateOf(start, offsetAt));
  final stored = goals[day];
  final due = dueCountsOf(
    states,
    start: start,
    answered: answered,
    before: before,
    offsetAt: offsetAt,
  );
  final started = answered.length - before.length;
  // A card missed and since deleted cannot be finished any more.
  final live = {for (final card in cards) card.id};
  final gone = answered
      .difference(count.finished)
      .where((card) => !live.contains(card))
      .length;
  final days = await readStudyDays(repository, start, offsetAt);
  final unstarted = newCards(cards, states).length + started;
  final model = latestModel(await repository.scheduleModels());
  final kept = switch (stored) {
    StudyGoalRow(:final goal) when goal > 0 => goal,
    _ => null,
  };
  final exam = await readExamToday(repository, now, offsetAt);
  final picked = await readStudyTime(repository, now, offsetAt);
  final timed = exam == null ? picked : null;
  DailyGoal goal;
  final int goalDue;
  ({int reviews, int fresh}) head;
  DayTime? time;
  if (timed != null) {
    // The picked time's day (ADR 0381). A goal is stored only with an answer, so
    // a time picked before the day's first one counts it.
    final basis = (
      due: due,
      unstarted: unstarted,
      pace: paceOf(days, model: model),
    );
    final counted = timeDayOf(timed.chosen, basis);
    final cards = kept == null
        ? counted.reviews + counted.fresh
        : min(kept, due.today + unstarted);
    // Of a stored goal, the reviews due fill it first and new cards the rest.
    final reviews = kept == null
        ? counted.reviews
        : max(min(cards, due.today), cards - unstarted);
    final answers = days.fold(
      0,
      (sum, day) => sum + day.reviews + day.firstAnswers,
    );
    goal = (
      cards: cards,
      reviews: reviews,
      minutes: days.length >= ownGoalDays && answers < paceMinimum
          ? null
          : basis.pace.minutes(reviews: reviews, fresh: cards - reviews),
      reviewsDue: due.today > 0,
    );
    goalDue = due.today;
    head = (
      reviews: max(0, reviews - before.length),
      fresh: max(0, cards - reviews - started),
    );
    time = (
      chosen: timed.chosen,
      stretched: reviews * basis.pace.reviewMs > timed.chosen * 60000,
      basis: basis,
      ask: timeAskOf(
        timed.chosen,
        await readAskDays(
          repository,
          goals.values,
          since: timed.since,
          today: studyDateOf(start, offsetAt),
          offsetAt: offsetAt,
        ),
        due: due.today,
        limit: reviewLimitOf(timed.chosen, basis.pace),
      ),
    );
  } else if (exam == null) {
    goal = dailyGoalOf(
      days,
      due: due,
      unstarted: unstarted,
      reachedAll: await _reachedAll(
        repository,
        goals.values,
        before: day,
        offsetAt: offsetAt,
      ),
      model: model,
      kept: kept,
    );
    goalDue = due.today;
    head = (
      reviews: max(0, goal.reviews - before.length),
      fresh: max(0, goal.cards - goal.reviews - started),
    );
  } else {
    final counted = examDayOf(
      exam,
      chosen: await repository.liveCards(exam.deckIds),
      states: states,
      answered: answered,
      answeredBefore: await repository.latestAnswersBefore(
        answered.toList(),
        start,
      ),
      start: start,
      days: days,
      model: model,
      kept: kept,
      most: due.today + unstarted,
      offsetAt: offsetAt,
    );
    goal = counted.goal;
    goalDue = counted.due;
    head = counted.head;
  }
  final finished = count.finished.length;
  final most = due.today + unstarted - gone;
  if (goal.cards > most) {
    final reviews = min(goal.reviews, most);
    head = (
      reviews: max(0, reviews - before.length),
      fresh: max(0, most - reviews - started),
    );
    goal = (
      cards: most,
      reviews: reviews,
      minutes: goal.minutes,
      reviewsDue: goal.reviewsDue,
    );
  }
  return (
    goal: goal.cards,
    finished: finished,
    drawn: answered.length,
    cards: cards.length,
    due: goalDue,
    reviews: goal.reviews,
    head: head,
    met:
        (stored?.met ?? false) ||
        finished > 0 && (!goal.reviewsDue || finished >= goal.cards),
    minutes: goal.minutes,
    time: time,
    studyMinutes: picked?.chosen,
  );
}

/// The state each of [cards] with an answer before [start] had then, computed
/// again from those answers: the stored state holds the day's answers too. A
/// card whose answers the engine refuses is taken as due at [start].
Future<Map<CardId, CardState>> statesBefore(
  Scheduler scheduler,
  StudyRepository repository,
  List<CardId> cards,
  DateTime start,
) async {
  final reviews = await repository.reviewsBefore(cards, start);
  if (reviews.isEmpty) return const {};
  final models = await repository.scheduleModels();
  return {
    for (final MapEntry(key: card, value: answers) in reviews.entries)
      card:
          await _stateOf(scheduler, answers, models) ??
          CardState(stability: 0, difficulty: 0, lastReview: start, due: start),
  };
}

Future<CardState?> _stateOf(
  Scheduler scheduler,
  List<ReviewRow> answers,
  List<ScheduleModelRow> models,
) async {
  try {
    return await scheduler.fold(answers, models);
  } on SchedulingFailure {
    return null;
  }
}

/// Whether each of the last [leastGoalDays] days [before] today with a stored
/// goal drew as many cards as it held; a day answered with none stored is not
/// among them. A day stored short of its goal is counted from its answers,
/// since what it finished leaves out the cards it only missed (ADR 0389).
Future<bool> _reachedAll(
  StudyRepository repository,
  Iterable<StudyGoalRow> goals, {
  required String before,
  required UtcOffsetAt offsetAt,
}) async {
  final days = [
    for (final row in goals)
      if (row.goal > 0 && row.day.compareTo(before) < 0) row,
  ]..sort((a, b) => b.day.compareTo(a.day));
  for (final row in days.take(leastGoalDays)) {
    if (row.finished >= row.goal) continue;
    final date = DateTime.parse('${row.day}T00:00:00Z');
    final drawn = {
      for (final answer in await repository.answersBetween(
        studyDayOn(date, offsetAt),
        studyDayOn(DateTime.utc(date.year, date.month, date.day + 1), offsetAt),
      ))
        answer.card,
    };
    if (drawn.length < row.goal) return false;
  }
  return true;
}
