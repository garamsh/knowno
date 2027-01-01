import 'dart:math';

import '../../deck/deck.dart' show CardId, DeckId;
import 'daily_goal.dart';
import 'exam_cards.dart';
import 'exam_goal.dart';
import 'exam_mode.dart' show examModeOpensAt;
import 'model.dart';
import 'queue.dart';
import 'rust/api/engine.dart' show Model;
import 'study_repository.dart';
import 'study_time.dart';

// A study day while an exam is on (ADR 0376), counted apart from the ordinary
// goal of daily_goal.dart, as web/src/features/study/exam-today.ts counts it.

/// The exam that is on as a study day counts it: its notes; the study days left
/// to its day, and those left as it was saved; and the study days of the window
/// before the day it was saved.
typedef ExamToday = ({
  Set<DeckId> deckIds,
  int daysLeft,
  int savedDaysLeft,
  List<StudyDayTotal> savedDays,
});

/// The exam that is on in the study day holding [now], from what is stored, or
/// null where none is: one saved, whose day has not passed and which has a live
/// note, of an account whose plan was last said to be above Free, exam mode
/// being open.
///
/// A failed read throws the `StudyFailure` that reports it.
Future<ExamToday?> readExamToday(
  StudyRepository repository,
  DateTime now, [
  UtcOffsetAt offsetAt = localOffsetAt,
]) async {
  final stored = await repository.exam();
  final row = stored.row;
  final day = row?.examDate;
  if (row == null || day == null || !stored.plus) return null;
  if (now.isBefore(examModeOpensAt) && !stored.openEarly) return null;
  final date = DateTime.parse('${day}T00:00:00Z');
  final start = studyDayStart(now, offsetAt);
  final daysLeft = examDaysLeft(date, start, offsetAt);
  if (daysLeft < 0) return null;
  final decks = await repository.liveDecks({
    for (final id in row.deckIds.split(',')) DeckId(id),
  });
  if (decks.isEmpty) return null;
  final saved = studyDayStart(row.updatedAt, offsetAt);
  return (
    deckIds: decks,
    daysLeft: daysLeft,
    savedDaysLeft: examDaysLeft(date, saved, offsetAt),
    savedDays: await readStudyDays(
      repository,
      saved.isBefore(start) ? saved : start,
      offsetAt,
    ),
  );
}

/// What [exam] makes of the day that starts at [start]: its goal over the live
/// cards [chosen] of the exam's notes, the reviews of theirs due, and the reviews
/// and new cards of theirs the goal still holds. [answered] are the cards
/// answered in the day, and [answeredBefore] the latest answer before it to each
/// of those that has one. A goal [kept] for the day already stands, for [most]
/// cards at the most, those the day has over every note.
({DailyGoal goal, int due, ({int reviews, int fresh}) head}) examDayOf(
  ExamToday exam, {
  required List<CardId> chosen,
  required Map<CardId, CardState> states,
  required Set<CardId> answered,
  required Map<CardId, DateTime> answeredBefore,
  required DateTime start,
  required List<StudyDayTotal> days,
  required Model model,
  required int most,
  int? kept,
  UtcOffsetAt offsetAt = localOffsetAt,
}) {
  final cards = examCardsOf(
    chosen,
    states: states,
    answeredToday: answered,
    answeredBefore: answeredBefore,
    start: start,
    offsetAt: offsetAt,
  );
  final day = examGoalOf(
    days,
    daysLeft: exam.daysLeft,
    savedDaysLeft: exam.savedDaysLeft,
    savedDays: exam.savedDays,
    cards: cards,
    model: model,
  );
  final due = examDueCount(cards, exam.daysLeft);
  final goal = kept == null ? day.reviews + day.fresh : min(kept, most);
  // A goal past the reviews of the day's is filled with new cards, as far as
  // there are any.
  final reviews = max(min(goal, day.reviews), goal - cards.unstarted);
  final today = chosen.where(answered.contains);
  final reviewed = today.where(answeredBefore.containsKey).length;
  final started = today.length - reviewed;
  final total = days.fold(
    0,
    (sum, day) => sum + day.reviews + day.firstAnswers,
  );
  return (
    goal: (
      cards: goal,
      reviews: reviews,
      minutes: days.length >= ownGoalDays && total < paceMinimum
          ? null
          : paceOf(
              days,
              model: model,
            ).minutes(reviews: reviews, fresh: goal - reviews),
      reviewsDue: due > 0,
    ),
    due: due,
    head: (
      reviews: max(0, reviews - reviewed),
      fresh: max(0, goal - reviews - started),
    ),
  );
}

/// Until when the cards of [exam]'s notes count as due in the day that ends at
/// [end]: on the last study day, until the exam's day ends.
DateTime examDueBy(
  ExamToday exam,
  DateTime end, [
  UtcOffsetAt offsetAt = localOffsetAt,
]) => exam.daysLeft == 1 ? studyDayEnd(end, offsetAt) : end;
