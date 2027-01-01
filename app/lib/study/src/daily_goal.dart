import 'dart:math';

import '../../deck/deck.dart' show CardId;
import 'model.dart';
import 'queue.dart';
import 'rust/api/engine.dart' show Model;
import 'study_time.dart';

/// The minutes a goal is counted from until [ownGoalDays] study days are known.
const starterGoalMinutes = 5;

/// How many study days it takes before a goal turns to the user's own amount.
const ownGoalDays = 7;

/// How many study days it takes until a goal is the user's own alone, and how
/// many of the latest their usual amount is read from.
const usualGoalDays = 14;

/// The latest study days the least goal while new cards are left is read from.
const leastGoalDays = 7;

/// The fewest cards a goal comes down to while new cards are left.
const leastGoalCards = 5;

/// The reviews of a study day, across every deck, as it stood when it started:
/// those due before it ends; of them, those due before it started; and those
/// due within seven study days, the day's first, the overdue left out.
typedef DueCounts = ({int today, int overdue, int week});

/// The goal the app sets for a study day (ADR 0366, ADR 0371): how many
/// [cards], each once; how many of them are [reviews], the rest new; the whole
/// [minutes] they take, null where too few answers tell it; and whether the day
/// has [reviewsDue], without which one answer meets it.
typedef DailyGoal = ({int cards, int reviews, int? minutes, bool reviewsDue});

/// The fewest and most new cards a day past no twice the usual cards adds to its
/// reviews.
const _leastNewShare = 5;
const _mostNewShare = 15;

/// The [DueCounts] of the study day starting at [start], from the [states] of
/// the live cards: a card [answered] in it is one of the day's reviews where it
/// has a state [before] the day, which tells whether it was overdue or of the
/// week, and not at all without one, as a card started in it.
DueCounts dueCountsOf(
  Map<CardId, CardState> states, {
  required DateTime start,
  required Set<CardId> answered,
  required Map<CardId, CardState> before,
  UtcOffsetAt offsetAt = localOffsetAt,
}) {
  final end = studyDayEnd(start, offsetAt);
  var weekEnd = end;
  for (var day = 1; day < 7; day++) {
    weekEnd = studyDayEnd(weekEnd, offsetAt);
  }
  final unanswered = [
    for (final MapEntry(key: card, value: state) in states.entries)
      if (!answered.contains(card)) state,
  ];
  final today =
      before.length + unanswered.where((s) => s.due.isBefore(end)).length;
  var (overdue, week) = (0, 0);
  for (final CardState(:due) in [...unanswered, ...before.values]) {
    if (due.isBefore(start)) {
      overdue++;
    } else if (due.isBefore(weekEnd)) {
      week++;
    }
  }
  return (today: today, overdue: overdue, week: week);
}

/// The goal of the study day after [days], the study days of the window, oldest
/// first, with the reviews [due] and [unstarted] cards never answered.
/// [reachedAll] is whether each of the last [leastGoalDays] study days reached
/// its stored goal, one without a stored goal counting as reached. A goal [kept]
/// for the day already stands, for as many cards as the day still has.
DailyGoal dailyGoalOf(
  List<StudyDayTotal> days, {
  required DueCounts due,
  required int unstarted,
  required bool reachedAll,
  required Model model,
  int? kept,
}) {
  final pace = paceOf(days, model: model);
  final cards = kept == null
      ? _cardsOf(days, due, unstarted, reachedAll, pace)
      : min(kept, due.today + unstarted);
  // A goal past the reviews of the day's is filled with new cards, as far as
  // there are any.
  final reviews = max(
    min(
      cards,
      dayShares(due, usual: usualCards(days), unstarted: unstarted).reviews,
    ),
    cards - unstarted,
  );
  final answers = days.fold(
    0,
    (sum, day) => sum + day.reviews + day.firstAnswers,
  );
  return (
    cards: cards,
    reviews: reviews,
    minutes: days.length >= ownGoalDays && answers < paceMinimum
        ? null
        : pace.minutes(reviews: reviews, fresh: cards - reviews),
    reviewsDue: due.today > 0,
  );
}

int _cardsOf(
  List<StudyDayTotal> days,
  DueCounts due,
  int unstarted,
  bool reachedAll,
  Pace pace,
) {
  final starter = _starterCards(due.today, unstarted, pace);
  if (days.length < ownGoalDays) return starter;
  final least = unstarted == 0
      ? 0
      : _leastCards(days, starter: starter, reachedAll: reachedAll);
  final shares = dayShares(
    due,
    usual: _medianCards(days, usualGoalDays),
    unstarted: unstarted,
  );
  final theirs = shares.reviews + shares.fresh;
  // A goal moves to the user's own by an eighth a day.
  const steps = usualGoalDays - ownGoalDays + 1;
  final own = min(days.length - ownGoalDays + 1, steps);
  final from = unstarted == 0 ? starter : least;
  final moved = (from * (steps - own) + theirs * own + steps ~/ 2) ~/ steps;
  return min(max(moved, least), due.today + unstarted);
}

/// The cards [starterGoalMinutes] hold at [pace], reviews first.
int _starterCards(int due, int unstarted, Pace pace) {
  const time = starterGoalMinutes * Duration.millisecondsPerMinute;
  final reviews = min(due, time ~/ pace.reviewMs);
  final fresh = min(
    unstarted,
    (time - reviews * pace.reviewMs) ~/ pace.firstMs,
  );
  return reviews + fresh;
}

/// The fewest cards a goal holds while new cards are left: the [starter]'s, or
/// what the user does where that is less, moved up by an eighth of the starter's
/// once every one of the last days reached its goal.
int _leastCards(
  List<StudyDayTotal> days, {
  required int starter,
  required bool reachedAll,
}) {
  final does = _medianCards(days, leastGoalDays);
  final step = reachedAll ? (starter + 7) ~/ 8 : 0;
  return max(leastGoalCards, min(starter, does + step));
}

/// The cards the user usually answers a day, by [days], the study days of the
/// window, oldest first: null with none to tell it.
int? usualCards(List<StudyDayTotal> days) =>
    days.isEmpty ? null : _medianCards(days, usualGoalDays);

/// The reviews of a day's goal: the day's [due], or, past twice the [usual]
/// cards, the usual ones or what keeps the reviews waiting from growing: the
/// week's mean a day and a fourteenth of the overdue, up to twice the usual.
int reviewGoalOf(DueCounts due, {required int usual}) {
  if (due.today <= 2 * usual) return due.today;
  final keepsUp = (2 * due.week + due.overdue + 13) ~/ 14;
  return max(usual, min(2 * usual, keepsUp));
}

/// What the user's own goal holds: the reviews of [reviewGoalOf], every one due
/// with no [usual] to tell, and beside them the new cards, of the [unstarted]
/// ones: a fifth of the reviews, from [_leastNewShare] to [_mostNewShare], and
/// [_leastNewShare] past twice the usual cards.
({int reviews, int fresh}) dayShares(
  DueCounts due, {
  required int? usual,
  required int unstarted,
}) {
  final reviews = usual == null ? due.today : reviewGoalOf(due, usual: usual);
  final share = usual != null && due.today > 2 * usual
      ? _leastNewShare
      : min(_mostNewShare, max(_leastNewShare, (reviews + 4) ~/ 5));
  return (reviews: reviews, fresh: min(unstarted, share));
}

/// The median of the cards answered in each of the last [count] of [days], the
/// lower of two in the middle.
int _medianCards(List<StudyDayTotal> days, int count) {
  final cards = [
    for (final day in days.skip(max(0, days.length - count)))
      day.reviewCards + day.firstAnswers,
  ]..sort();
  return cards[(cards.length - 1) ~/ 2];
}
