import '../../deck/deck.dart';
import 'model.dart';
import 'queue.dart';

/// The probability of recall below which a card is fading (곧 잊음).
const fadingRecall = 0.8;

/// How many study days [studyDayCounts] covers: twelve weeks.
const heatmapDays = 84;

/// The cards answered on a study day, and the calendar [date] it starts on,
/// at midnight UTC.
typedef StudyDayCount = ({DateTime date, int cards});

/// The distinct cards answered on each of the last [heatmapDays] study days,
/// oldest first, the last being today's, in the time zone [offsetAt] gives.
List<StudyDayCount> studyDayCounts(
  Iterable<StoredAnswer> answers,
  DateTime now, {
  UtcOffsetAt offsetAt = localOffsetAt,
}) {
  final cards = <DateTime, Set<CardId>>{};
  for (final answer in answers) {
    cards
        .putIfAbsent(studyDayStart(answer.at, offsetAt), () => {})
        .add(answer.card);
  }
  final days = [studyDayStart(now, offsetAt)];
  while (days.length < heatmapDays) {
    days.add(studyDayBefore(days.last, offsetAt));
  }
  return [
    for (final day in days.reversed)
      if (day.toUtc().add(offsetAt(day)) case final wall)
        (
          date: DateTime.utc(wall.year, wall.month, wall.day),
          cards: cards[day]?.length ?? 0,
        ),
  ];
}

/// How many levels a heatmap cell is drawn at, a day without a card included.
const heatLevels = 4;

/// The level a study day with [cards] is drawn at, when the busiest day of
/// the heatmap holds [most]: 0 without a card, then 1 to 3 by which third of
/// 1 to [most] it falls in.
int heatLevel(int cards, int most) =>
    cards <= 0 ? 0 : (3 * cards / most).ceil().clamp(1, heatLevels - 1);

/// The most study days in a row that hold one of [answers], in the time zone
/// [offsetAt] gives.
int bestStreak(
  Iterable<DateTime> answers, {
  UtcOffsetAt offsetAt = localOffsetAt,
}) {
  final days = {for (final at in answers) studyDayStart(at, offsetAt)}.toList()
    ..sort();
  var best = 0;
  var run = 0;
  DateTime? previous;
  for (final day in days) {
    run = previous != null && studyDayEnd(previous, offsetAt) == day
        ? run + 1
        : 1;
    if (run > best) best = run;
    previous = day;
  }
  return best;
}
