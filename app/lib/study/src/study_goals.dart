import 'dart:math';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';

import '../../database/database.dart';
import 'queue.dart';
import 'study_repository.dart';

/// The first study day whose goal, counted from the daily minutes, is kept: one
/// that never comes, so none is, and a day with an answer counts as met
/// (ADR 0368). A seam: the tests move it.
@visibleForTesting
DateTime firstGoalDay = neverGoalDay;

/// The date [firstGoalDay] stands at while no goal is kept.
@visibleForTesting
final neverGoalDay = DateTime.utc(9999);

/// Whether the goal of the study day of [date] is kept.
bool keepsGoal(DateTime date) => !date.isBefore(firstGoalDay);

/// How long after its study day ended a session still finishes it: until 07:00.
const _finishedLate = Duration(hours: 3);

/// Whether an answer given at [now] still finishes the study day that ended at
/// [end], in a session opened in it.
bool stillFinishes(DateTime end, DateTime now) =>
    now.isBefore(end.add(_finishedLate));

/// How many study days back [settlePastGoals] counts the answers of a day that
/// two devices studied between them.
const _settledDays = 14;

/// What the study day of [date] asked of the user: how many cards its [goal]
/// held, how many of them are [finished], and whether the day is [met].
final class DayGoal {
  const DayGoal._({
    required this.date,
    required this.goal,
    required this.finished,
    required this.met,
  });

  /// The goal of a day with [done] cards of its plan done and [left] left.
  /// With an [answered] card a day with none left is met, even where the
  /// cards were deleted; without one it held no card.
  factory DayGoal({
    required DateTime date,
    required int done,
    required int left,
    required bool answered,
  }) => DayGoal._(
    date: date,
    goal: done + left,
    finished: done,
    met: answered && left == 0,
  );

  /// The day at the [goal] the app set (ADR 0366), with [finished] distinct
  /// cards answered in it. They are kept up to the goal: the databases of
  /// installed apps refuse a row with more.
  DayGoal.counted({
    required this.date,
    required this.goal,
    required int finished,
    required this.met,
  }) : finished = min(finished, goal);

  /// A day that held no card.
  const DayGoal.rest(this.date) : goal = 0, finished = 0, met = false;

  /// The day's date where the user was, as a UTC midnight.
  final DateTime date;
  final int goal;
  final int finished;
  final bool met;
}

/// [date] as `study_goals` keys it.
String goalDay(DateTime date) => date.toIso8601String().substring(0, 10);

/// The one row two copies of a day make, as the server's `save_day_goals`
/// merges them: the goal is the one [stored], the first the server or this
/// device took, unless it holds no card and the other does; the most finished
/// of either, up to that goal; and met once either is or they reach it. A copy
/// that adds nothing leaves the stored one as it is.
/// supabase/fixtures/study-goals/day-merge.json holds both to it.
StudyGoalRow mergeStudyGoals(StudyGoalRow stored, StudyGoalRow saved) {
  final goal = stored.goal > 0 ? stored.goal : saved.goal;
  final finished = min(goal, max(stored.finished, saved.finished));
  final met = stored.met || saved.met || goal > 0 && finished >= goal;
  if (goal == stored.goal && finished == stored.finished && met == stored.met) {
    return stored;
  }
  return stored.copyWith(
    goal: goal,
    finished: finished,
    met: met,
    updatedAt: saved.updatedAt.isAfter(stored.updatedAt)
        ? saved.updatedAt
        : stored.updatedAt,
  );
}

/// Stores [goal], edited [at] and left for sync to push, merged into the day's
/// row ([mergeStudyGoals]), so the first goal stored stands for the day. A day
/// before [firstGoalDay], and one the row says already, is not written.
Future<void> storeGoal(
  AppDatabase db,
  DayGoal goal, {
  required DateTime at,
}) async {
  if (!keepsGoal(goal.date)) return;
  final day = goalDay(goal.date);
  final stored = await (db.select(
    db.studyGoals,
  )..where((row) => row.day.equals(day))).getSingleOrNull();
  final saved = StudyGoalRow(
    day: day,
    goal: goal.goal,
    finished: goal.finished,
    met: goal.met,
    updatedAt: storedTime(at),
    dirty: true,
  );
  final row = stored == null ? saved : mergeStudyGoals(stored, saved);
  if (row == stored) return;
  await db
      .into(db.studyGoals)
      .insertOnConflictUpdate(row.copyWith(dirty: true));
}

/// Settles the study days up to the one holding [now], from what the device
/// holds, and what a pull has just brought:
///
/// - a day not met, of the last [_settledDays] and today, is counted again from
///   the distinct cards answered in it, since two devices may have studied it
///   between them, and becomes met where they reach its goal;
/// - each day since the last with an answer or a goal is stored as one that
///   held no card, up to the first with a review due, which was missed. A new
///   card waiting misses no day. No memory changes without an answer, so each
///   such day is counted from the memories as they stand.
Future<void> settlePastGoals(
  AppDatabase db, {
  required DateTime now,
  UtcOffsetAt offsetAt = localOffsetAt,
}) async {
  final today = studyDateOf(studyDayStart(now, offsetAt), offsetAt);
  if (today.isBefore(firstGoalDay)) return;
  await _countSharedDays(db, today, now, offsetAt);
  await _storeRestDays(db, today, now, offsetAt);
}

DateTime _next(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day + 1);

Future<void> _countSharedDays(
  AppDatabase db,
  DateTime today,
  DateTime now,
  UtcOffsetAt offsetAt,
) async {
  final from = DateTime.utc(today.year, today.month, today.day - _settledDays);
  final open =
      await (db.select(db.studyGoals)..where(
            (row) =>
                row.met.not() &
                row.goal.isBiggerThanValue(0) &
                row.day.isBetweenValues(goalDay(from), goalDay(today)),
          ))
          .get();
  for (final row in open) {
    final date = DateTime.parse('${row.day}T00:00:00Z');
    // Counted where it is stored, so a day cleared since is not stored again.
    await db.transaction(() async {
      final answered = await db
          .customSelect(
            'SELECT count(DISTINCT card_id) AS cards FROM reviews '
            'WHERE reviewed_at >= ? AND reviewed_at < ?',
            variables: [
              Variable<DateTime>(storedTime(studyDayOn(date, offsetAt))),
              Variable<DateTime>(storedTime(studyDayOn(_next(date), offsetAt))),
            ],
            readsFrom: {db.reviews},
          )
          .getSingle();
      final finished = answered.read<int>('cards');
      await storeGoal(
        db,
        DayGoal.counted(
          date: date,
          goal: row.goal,
          finished: finished,
          met: finished >= row.goal,
        ),
        at: now,
      );
    });
  }
}

Future<void> _storeRestDays(
  AppDatabase db,
  DateTime today,
  DateTime now,
  UtcOffsetAt offsetAt,
) async {
  final study = StudyRepository(
    db,
    newId: () => throw StateError('settling a day records no review'),
  );
  final answered = await study.latestAnswerBefore(now);
  final kept = await db
      .customSelect(
        'SELECT max(day) AS day FROM study_goals WHERE day < ?',
        variables: [Variable.withString(goalDay(today))],
        readsFrom: {db.studyGoals},
      )
      .getSingle();
  final last = [
    if (answered != null)
      studyDateOf(studyDayStart(answered, offsetAt), offsetAt),
    if (kept.readNullable<String>('day') case final day?)
      DateTime.parse('${day}T00:00:00Z'),
  ].fold<DateTime?>(null, (a, b) => a == null || b.isAfter(a) ? b : a);
  // Before the first answer there is no streak to keep.
  if (last == null) return;
  var date = _next(last);
  if (date.isBefore(firstGoalDay)) date = firstGoalDay;
  if (!date.isBefore(today)) return;

  final dues = [
    for (final state in (await study.allStates()).values) state.due,
  ];
  for (; date.isBefore(today); date = _next(date)) {
    final end = studyDayOn(_next(date), offsetAt);
    if (dues.any((due) => due.isBefore(end))) return;
    await db.transaction(() async {
      // Signing out may have cleared the days this one follows since.
      final follows = await db
          .customSelect(
            'SELECT EXISTS (SELECT 1 FROM reviews) '
            'OR EXISTS (SELECT 1 FROM study_goals) AS follows',
            readsFrom: {db.reviews, db.studyGoals},
          )
          .getSingle();
      if (!follows.read<bool>('follows')) return;
      await storeGoal(db, DayGoal.rest(date), at: now);
    });
  }
}

/// How the goal of the study day a session opened in stands as the session
/// goes on: the day's plan over every deck as it was when the session opened,
/// and what the session has done since.
final class SessionGoal {
  const SessionGoal({
    required this._date,
    required this._done,
    required this._total,
  });

  final DateTime _date;

  /// The cards of the day's plan over every deck, and those of them done,
  /// less the ones the session's own decks had done when it opened.
  final int _total;
  final int _done;

  /// The day's goal with [done] cards done of the session's own.
  DayGoal at(int done) {
    final finished = max(0, min(_total, _done + done));
    return DayGoal(
      date: _date,
      done: finished,
      left: _total - finished,
      answered: true,
    );
  }
}
