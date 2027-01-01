import '../../database/database.dart' show StudyGoalRow;
import '../../deck/deck.dart' show CardId;
import 'exam_mode.dart' show examModeOpensAt;
import 'queue.dart';
import 'study_goals.dart';
import 'study_repository.dart';
import 'time_goal.dart';

// The picked study time a day is counted from (ADR 0381), as
// web/src/features/study/read-study-time.ts reads it.

/// The date after which a user who picked no time has their days counted for an
/// ask.
final _unpickedSince = DateTime.utc(2027, 1, 11);

/// How many of the days studied an ask reads at most.
const _askDays = 14;

/// The picked study time, and the date after which the days studied are counted
/// for an ask of it.
typedef StudyTime = ({int chosen, DateTime since});

/// The [StudyTime] that counts the study day holding [now], or null where the
/// time does not count days yet: it opens as exam mode does.
///
/// A failed read throws the `StudyFailure` that reports it.
Future<StudyTime?> readStudyTime(
  StudyRepository repository,
  DateTime now, [
  UtcOffsetAt offsetAt = localOffsetAt,
]) async {
  if (now.isBefore(examModeOpensAt) && !(await repository.exam()).openEarly) {
    return null;
  }
  final chosen = await repository.studyTimeChoice();
  final pickedAt = await repository.studyTimeChosenAt();
  return (
    chosen: chosen ?? defaultStudyMinutes,
    since: pickedAt == null
        ? _unpickedSince
        : studyDateOf(studyDayStart(pickedAt, offsetAt), offsetAt),
  );
}

/// The days studied after [since] and before the study day of [today], oldest
/// first, as an ask reads them from what is stored, [goals] by their day.
Future<List<AskDay>> readAskDays(
  StudyRepository repository,
  Iterable<StudyGoalRow> goals, {
  required DateTime since,
  required DateTime today,
  UtcOffsetAt offsetAt = localOffsetAt,
}) async {
  final kept = [
    for (final row in goals)
      if (row.goal > 0 &&
          row.day.compareTo(goalDay(since)) > 0 &&
          row.day.compareTo(goalDay(today)) < 0)
        row,
  ]..sort((a, b) => a.day.compareTo(b.day));
  if (kept.isEmpty) return const [];
  final latest = kept.sublist(
    kept.length > _askDays ? kept.length - _askDays : 0,
  );
  // The goal's row keeps no more cards than the goal, so those answered are
  // counted apart.
  final cards = <String, Set<CardId>>{};
  final from = DateTime.parse('${latest.first.day}T00:00:00Z');
  for (final answer in await repository.answersSince(
    studyDayOn(from, offsetAt),
  )) {
    final day = goalDay(
      studyDateOf(studyDayStart(answer.at, offsetAt), offsetAt),
    );
    (cards[day] ??= {}).add(answer.card);
  }
  return [
    for (final row in latest)
      if (cards[row.day] case final answered?)
        (cards: answered.length, goal: row.goal, met: row.met),
  ];
}
