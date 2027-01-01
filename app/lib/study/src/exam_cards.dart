import '../../deck/deck.dart' show CardId;
import 'exam_goal.dart';
import 'model.dart';
import 'queue.dart' show UtcOffsetAt, localOffsetAt, studyDateOf, studyDayStart;

// The chosen notes' cards as an exam counts them (ADR 0372), as
// web/src/features/study/exam-cards.ts reads them.

/// The study days from the study day starting at [start] to [date], a UTC
/// midnight holding a date alone.
int examDaysLeft(
  DateTime date,
  DateTime start, [
  UtcOffsetAt offsetAt = localOffsetAt,
]) => date.difference(studyDateOf(start, offsetAt)).inDays;

/// The live cards [cards] as the study day starting at [start] started: by
/// [states], each reviewed card's stored state; [answeredToday], the cards
/// answered in the day; and [answeredBefore], the latest answer before the day
/// to each of those that has one. Answering during the day does not change
/// them: a card answered in it that had an answer before is due today, and one
/// that had none is not started.
ExamCards examCardsOf(
  Iterable<CardId> cards, {
  required Map<CardId, CardState> states,
  required Set<CardId> answeredToday,
  required Map<CardId, DateTime> answeredBefore,
  required DateTime start,
  UtcOffsetAt offsetAt = localOffsetAt,
}) {
  DateTime dateOf(DateTime instant) =>
      studyDateOf(studyDayStart(instant, offsetAt), offsetAt);
  final today = studyDateOf(start, offsetAt);
  var unstarted = 0;
  final started = <ExamCard>[];
  for (final card in cards) {
    final answered = answeredToday.contains(card);
    final before = answered ? answeredBefore[card] : null;
    if (before != null) {
      started.add((
        dueIn: 0,
        interval: today.difference(dateOf(before)).inDays,
      ));
    } else if (states[card] case final state? when !answered) {
      final due = dateOf(state.due);
      started.add((
        dueIn: due.difference(today).inDays,
        interval: due.difference(dateOf(state.lastReview)).inDays,
      ));
    } else {
      unstarted++;
    }
  }
  return (unstarted: unstarted, started: started);
}
