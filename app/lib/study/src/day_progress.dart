import '../../database/database.dart' show StudyGoalRow;
import '../../deck/deck.dart'
    show CardId, DatedCard, DeckRepository, DeckSelection;
import 'daily_goal.dart';
import 'model.dart' show CardState;
import 'queue.dart';
import 'scheduler.dart' show latestModel;
import 'study_goals.dart';
import 'study_repository.dart';
import 'study_time.dart';

/// Today's goal over every deck (ADR 0366): how many cards it holds; how many
/// distinct cards were answered today, past the goal too; how many reviews the
/// day had due as it started; whether the day is met; and the whole minutes the goal takes, null where too few answers tell
/// them.
typedef DayProgress = ({
  int goal,
  int finished,
  int due,
  bool met,
  int? minutes,
});

/// The [DayProgress] of the study day holding [now], from what is stored,
/// writing nothing.
///
/// A goal stored for the day stands. Until one is, it is counted from the day
/// as it stood when it started, so answering does not move it.
///
/// A failed read throws the `DeckFailure` or `StudyFailure` that reports it.
Future<DayProgress> readDayProgress(
  DeckRepository decks,
  StudyRepository repository,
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
  final answered = {
    for (final answer in await repository.answersSince(start)) answer.card,
  };
  final earlier = await repository.latestAnswersBefore(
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
    reviewed: earlier.length,
    offsetAt: offsetAt,
  );
  final goal = dailyGoalOf(
    await readStudyDays(repository, start, offsetAt),
    due: due,
    unstarted:
        newCards(cards, states).length + answered.length - earlier.length,
    reachedAll: _reachedAll(goals.values, before: day),
    model: latestModel(await repository.scheduleModels()),
    kept: switch (stored) {
      StudyGoalRow(:final goal) when goal > 0 => goal,
      _ => null,
    },
  );
  final finished = answered.length;
  return (
    goal: goal.cards,
    finished: finished,
    due: due.today,
    met:
        (stored?.met ?? false) ||
        finished > 0 && (!goal.reviewsDue || finished >= goal.cards),
    minutes: goal.minutes,
  );
}

/// Whether each of the last [leastGoalDays] days [before] today with a stored
/// goal reached it; a day answered with none stored is not among them.
bool _reachedAll(Iterable<StudyGoalRow> goals, {required String before}) {
  final days = [
    for (final row in goals)
      if (row.goal > 0 && row.day.compareTo(before) < 0) row,
  ]..sort((a, b) => b.day.compareTo(a.day));
  return days.take(leastGoalDays).every((row) => row.finished >= row.goal);
}
