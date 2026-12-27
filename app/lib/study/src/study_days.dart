import 'dart:math';

import '../../database/database.dart';
import '../../design/home_grass.dart' show fullGrass;
import 'queue.dart';
import 'study_goals.dart';
import 'study_repository.dart';

/// How a study day stands towards its goal (ADR 0331).
sealed class DayState {
  const DayState();
}

/// The day's goal was met. A day with an answer and no goal stored, as before
/// goals were and on an older build, is met too.
final class DayMet extends DayState {
  const DayMet();
}

/// [finished] of the day's [goal] cards were finished, short of it.
final class DayPartly extends DayState {
  const DayPartly({required this.finished, required this.goal})
    : assert(goal > 0, 'a day partly done held a card');

  final int finished;
  final int goal;

  /// The share finished, from 0 to 1.
  double get share => finished / goal;
}

/// The day held no card: it neither ends a streak nor adds to one.
final class DayRest extends DayState {
  const DayRest();
}

/// Cards waited in the day, and none was answered.
final class DayMissed extends DayState {
  const DayMissed();
}

/// How the day with the stored goal [row], or none, stands, [answered] or not.
DayState dayStateOf(StudyGoalRow? row, {required bool answered}) =>
    switch (row) {
      StudyGoalRow(met: true) => const DayMet(),
      StudyGoalRow(:final goal, :final finished) when goal > 0 => DayPartly(
        finished: finished,
        goal: goal,
      ),
      _ when answered => const DayMet(),
      StudyGoalRow() => const DayRest(),
      null => const DayMissed(),
    };

/// The state of each study day from [first] to [today], oldest first, from the
/// stored [goals] by day and the dates [answered] in, all UTC midnights. A
/// goal stored for a day after [today] is not read.
List<DayState> dayStates({
  required Map<String, StudyGoalRow> goals,
  required Set<DateTime> answered,
  required DateTime first,
  required DateTime today,
}) => [
  for (
    var date = first;
    !date.isAfter(today);
    date = DateTime.utc(date.year, date.month, date.day + 1)
  )
    dayStateOf(goals[goalDay(date)], answered: answered.contains(date)),
];

/// How many days in a row were met up to today, the last of [days]: counted
/// back from today where it is met, else from the day before, so a day not
/// finished yet ends nothing.
int streakOf(List<DayState> days) {
  var count = 0;
  for (final (index, day) in days.reversed.indexed) {
    switch (day) {
      case DayMet():
        count++;
      case DayRest():
        break;
      case DayPartly() || DayMissed():
        if (index > 0) return count;
    }
  }
  return count;
}

/// The most days in a row met in [days].
int bestStreakOf(List<DayState> days) {
  var best = 0;
  var run = 0;
  for (final day in days) {
    switch (day) {
      case DayMet():
        best = max(best, ++run);
      case DayRest():
        break;
      case DayPartly() || DayMissed():
        run = 0;
    }
  }
  return best;
}

/// How many days a day short of its goal takes from the grass on 홈.
const _grassLost = 3;

/// How many study days the grass is counted over, today's included: a year's.
const grassWindow = 365;

/// How many days the grass on 홈 has grown by over [days], oldest first and
/// all gone by, from 0 to [fullGrass] (ADR 0342): a day met adds one, one
/// short of its goal or missed takes [_grassLost], and one that held no card
/// changes nothing.
int grassOver(List<DayState> days) => days.fold(
  0,
  (grass, day) => switch (day) {
    DayMet() => min(fullGrass, grass + 1),
    DayRest() => grass,
    DayPartly() || DayMissed() => max(0, grass - _grassLost),
  },
);

/// The grass of [before], the days before today, with [today]: a day not over
/// yet takes nothing.
int grassWith(int before, DayState today) =>
    today is DayMet ? min(fullGrass, before + 1) : before;

/// The grass of the days before the one holding [now], over [grassWindow].
Future<int> readGrassBefore(
  StudyRepository repository,
  DateTime now, {
  UtcOffsetAt offsetAt = localOffsetAt,
}) async {
  final today = studyDateOf(studyDayStart(now, offsetAt), offsetAt);
  DateTime ago(int days) =>
      DateTime.utc(today.year, today.month, today.day - days);
  final first = ago(grassWindow - 1);
  return grassOver(
    dayStates(
      goals: await repository.goals(),
      answered: {
        for (final at in await repository.answerMinutesSince(
          studyDayOn(first, offsetAt),
        ))
          studyDateOf(studyDayStart(at, offsetAt), offsetAt),
      },
      first: first,
      today: ago(1),
    ),
  );
}

/// The states of the study days up to the one holding [now], oldest first and
/// today's last, back to the day that ends the streak and over [atLeast] days.
///
/// A day whose stored goal says how it stands costs no read; each other is one
/// probe of the latest answer before it ended, which also says of every day
/// between that answer and it that they hold none.
Future<List<DayState>> readRecentDays(
  StudyRepository repository,
  DateTime now, {
  UtcOffsetAt offsetAt = localOffsetAt,
  int atLeast = 1,
}) async {
  final goals = await repository.goals();
  final today = studyDateOf(studyDayStart(now, offsetAt), offsetAt);
  // The date of the latest answer read: null before the first read, and
  // [_none] once no earlier one is left.
  DateTime? latest;
  final days = <DayState>[];
  for (
    var date = today;
    ;
    date = DateTime.utc(date.year, date.month, date.day - 1)
  ) {
    final row = goals[goalDay(date)];
    final known = row != null && (row.met || row.goal > 0);
    if (!known && (latest == null || latest.isAfter(date))) {
      final end = studyDayEnd(studyDayOn(date, offsetAt), offsetAt);
      final at = await repository.latestAnswerBefore(end);
      latest = at == null
          ? _none
          : studyDateOf(studyDayStart(at, offsetAt), offsetAt);
    }
    final state = dayStateOf(row, answered: latest == date);
    days.add(state);
    final ended = days.length > 1 && (state is DayMissed || state is DayPartly);
    if (days.length >= atLeast && ended) return days.reversed.toList();
  }
}

/// A date before every study day.
final _none = DateTime.utc(0);
