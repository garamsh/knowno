import 'dart:math';

import 'daily_goal.dart' show ownGoalDays, usualCards;
import 'rust/api/engine.dart' show Model;
import 'study_time.dart';

// The counts of exam mode (ADR 0372), as web/src/features/study/exam-goal.ts
// counts them. Both are tested on supabase/fixtures/study-day/exam.json.

/// The fewest and most minutes a day suggested from the user's usual time.
const examLeastMinutes = 20;
const examMostMinutes = 60;

/// The answers a new card takes until the exam, by the study days left, from
/// simulation.
const _answersByDays = [
  (3, 1.36),
  (5, 1.67),
  (7, 2.0),
  (10, 2.6),
  (14, 2.8),
  (21, 3.2),
  (30, 3.5),
  (45, 4.2),
  (60, 4.7),
  (90, 5.4),
  (120, 5.8),
  (180, 6.7),
];

/// A reviewed card of the chosen decks as the study day started: how many study
/// days until it is due, below zero when overdue; and the study days from its
/// last review to its due day.
typedef ExamCard = ({int dueIn, int interval});

/// The cards of the chosen decks as the study day started.
typedef ExamCards = ({int unstarted, List<ExamCard> started});

/// What an exam asks of the days until it.
final class ExamPlan {
  const ExamPlan({
    required this.daysLeft,
    required this.perDay,
    required this.minutes,
    required this.covers,
    required this.total,
    required this.perDayForAll,
    required this.shortOfTime,
  });

  /// The study days from today to the day before the exam.
  final int daysLeft;

  /// The cards a day to show: what seeing every card takes on average, or, short
  /// of time, the most suggested.
  final int perDay;

  /// The whole minutes [perDay] cards take, rounded up.
  final int minutes;

  /// The cards that can be seen by the exam.
  final int covers;

  /// The cards of the chosen decks.
  final int total;

  /// The cards a day it takes on average to see every card.
  final int perDayForAll;

  /// Whether [perDayForAll] is past what is suggested.
  final bool shortOfTime;
}

/// The cards an exam gives a study day.
typedef ExamDay = ({int reviews, int fresh});

/// The answers a new card takes with [daysLeft] study days left.
double examNewCardAnswers(int daysLeft) {
  var (before, answers) = _answersByDays.first;
  if (daysLeft <= before) return answers;
  for (final (days, next) in _answersByDays.skip(1)) {
    if (daysLeft <= days) {
      return answers + (next - answers) * (daysLeft - before) / (days - before);
    }
    (before, answers) = (days, next);
  }
  return answers;
}

/// The answers a reviewed [card], due before the exam [daysLeft] study days
/// away, takes until it.
double _startedAnswers(ExamCard card, int daysLeft) {
  final left = daysLeft - max(card.dueIn, 0);
  return 1 + 1.1 * log(1 + left / (max(card.interval, 0) + 5)) / ln2;
}

/// The plan of an exam [daysLeft] study days away over [cards], for a user who
/// studied [days], the study days of the window, oldest first, scheduled by
/// [model].
ExamPlan examPlanOf(
  List<StudyDayTotal> days, {
  required int daysLeft,
  required ExamCards cards,
  required Model model,
}) {
  final pace = paceOf(days, model: model);
  final cardMs = (pace.reviewMs + pace.firstMs) ~/ 2;
  final total = cards.unstarted + cards.started.length;
  int minutesOf(int count) => (count * cardMs / 60000).ceil();

  if (daysLeft <= 0) {
    final due = cards.started.where((card) => card.dueIn <= 0).length;
    return ExamPlan(
      daysLeft: 0,
      perDay: due,
      minutes: minutesOf(due),
      covers: total,
      total: total,
      perDayForAll: due,
      shortOfTime: false,
    );
  }

  final suggested = _suggestedCards(days, cardMs);
  final newAnswers = examNewCardAnswers(daysLeft);
  final need = _needPerDay(cards, daysLeft);
  final short = need > suggested;
  final perDayForAll = need.ceil();
  final perDay = short ? suggested : perDayForAll;
  return ExamPlan(
    daysLeft: daysLeft,
    perDay: perDay,
    minutes: minutesOf(perDay),
    covers: short
        ? min(total, (suggested * daysLeft / newAnswers * 0.9).floor())
        : total,
    total: total,
    perDayForAll: perDayForAll,
    shortOfTime: short,
  );
}

/// The cards of the study day [daysLeft] study days before an exam last saved
/// [savedDaysLeft] days before it, over [cards], for a user who studied [days],
/// scheduled by [model].
ExamDay examGoalOf(
  List<StudyDayTotal> days, {
  required int daysLeft,
  required int savedDaysLeft,
  required ExamCards cards,
  required Model model,
}) {
  // On the last study day the cards due on the exam's day are taken too.
  final last = daysLeft == 1 ? 1 : 0;
  final due = cards.started.where((card) => card.dueIn <= last).length;
  if (daysLeft <= 0) return (reviews: due, fresh: 0);

  final pace = paceOf(days, model: model);
  final suggested = _suggestedCards(days, (pace.reviewMs + pace.firstMs) ~/ 2);
  final need = _needPerDay(cards, daysLeft);
  final ceiling = need > suggested
      ? suggested
      : max(suggested, (1.5 * need).ceil());

  var reviews = due;
  if (due > ceiling) {
    final overdue = cards.started.where((card) => card.dueIn < 0).length;
    final over = min(5, (daysLeft / 3).ceil());
    reviews = min(due, max(ceiling, due - overdue + (overdue / over).ceil()));
  }

  // The last days before the exam are for reviews alone.
  final reviewOnly = savedDaysLeft < 10
      ? max(0, min(1, savedDaysLeft - 1))
      : (savedDaysLeft / 5).round().clamp(3, 28);
  final share = daysLeft > reviewOnly
      ? (cards.unstarted / (daysLeft - reviewOnly)).ceil()
      : 0;
  return (reviews: reviews, fresh: min(share, max(0, ceiling - reviews)));
}

/// The cards a day suggested to a user of [days] whose card takes [cardMs]:
/// twice the usual time, kept from [examLeastMinutes] to [examMostMinutes], or
/// the usual time past that.
int _suggestedCards(List<StudyDayTotal> days, int cardMs) {
  const least = examLeastMinutes * Duration.millisecondsPerMinute;
  const most = examMostMinutes * Duration.millisecondsPerMinute;
  var time = least;
  if (days.length >= ownGoalDays) {
    final usual = usualCards(days)! * cardMs;
    time = usual > most ? usual : (2 * usual).clamp(least, most);
  }
  return max(1, time ~/ cardMs);
}

/// The answers a day it takes to see every card of [cards] in [daysLeft] study
/// days, at least one left.
double _needPerDay(ExamCards cards, int daysLeft) {
  final last = daysLeft == 1 ? 1 : 0;
  var answers = cards.unstarted * examNewCardAnswers(daysLeft);
  for (final card in cards.started) {
    if (card.dueIn < daysLeft + last) {
      answers += _startedAnswers(card, daysLeft);
    }
  }
  return answers / daysLeft;
}
