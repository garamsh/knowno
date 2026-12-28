import 'dart:math';

import '../../deck/deck.dart';
import 'model.dart';
import 'queue.dart';

/// The interval from which a reviewed card counts as mastered (익힘).
const masteredInterval = Duration(days: 21);

/// How far a card has come.
enum CardProgress {
  /// Reviewed, with a current interval of at least [masteredInterval] (익힘).
  mastered,

  /// Reviewed, with a shorter interval (학습 중).
  learning,

  /// Never reviewed (새 카드).
  fresh,
}

/// The progress of a card whose stored state is [state], null when it was
/// never reviewed. The current interval is the time from its last review to
/// its due time.
CardProgress progressOf(CardState? state) => switch (state) {
  null => CardProgress.fresh,
  CardState(:final lastReview, :final due)
      when due.difference(lastReview) >= masteredInterval =>
    CardProgress.mastered,
  CardState() => CardProgress.learning,
};

/// The least of a cover that is painted once a card was studied, and the most
/// before every card is mastered.
const leastPainted = 0.08;
const mostPainted = 0.92;

/// How far a card whose stored state is [state] has come to
/// [CardProgress.mastered], from 0 to 1: its current interval, as [progressOf]
/// reads it, of [masteredInterval].
double _masteredShare(CardState? state) => state == null
    ? 0
    : (state.due.difference(state.lastReview).inMicroseconds /
              masteredInterval.inMicroseconds)
          .clamp(0.0, 1.0);

/// How many of a selection's cards are mastered, learning and new.
final class DeckProgress {
  const DeckProgress({
    required this.mastered,
    required this.learning,
    required this.fresh,
    required this.painted,
  });

  /// The progress of every one of [cards], from the stored [states] of those
  /// reviewed.
  factory DeckProgress.of(
    Iterable<DatedCard> cards,
    Map<CardId, CardState> states,
  ) {
    var mastered = 0;
    var learning = 0;
    var fresh = 0;
    var shares = 0.0;
    for (final card in cards) {
      final state = states[card.id];
      shares += _masteredShare(state);
      switch (progressOf(state)) {
        case CardProgress.mastered:
          mastered++;
        case CardProgress.learning:
          learning++;
        case CardProgress.fresh:
          fresh++;
      }
    }
    final total = mastered + learning + fresh;
    return DeckProgress(
      mastered: mastered,
      learning: learning,
      fresh: fresh,
      painted: switch (total) {
        _ when fresh == total => 0,
        _ when mastered == total => 1,
        _ => (shares / total).clamp(leastPainted, mostPainted),
      },
    );
  }

  final int mastered;
  final int learning;
  final int fresh;

  /// How much of the note's cover is painted, from 0 to 1: the mean of how far
  /// each card has come to mastered, none for no card studied, all for every
  /// card mastered, and else between [leastPainted] and [mostPainted]
  /// (ADR 0325).
  final double painted;

  int get total => mastered + learning + fresh;
}

/// How many study days the next review looks ahead over, today included.
const chartDays = 7;

/// The first study day after [day], within [chartDays] of it, on which one of
/// the stored [states] falls due, in the time zone [offsetAt] gives: how many
/// days after [day] it is, and how many cards that day takes of those that fall
/// due in it, [reviews] at most ([DayLoad.reviews]); null when none does.
({int after, int cards})? nextReviewOf(
  Iterable<CardState> states,
  StudyDay day, {
  required int reviews,
  UtcOffsetAt offsetAt = localOffsetAt,
}) {
  final ends = <DateTime>[day.end];
  while (ends.length < chartDays) {
    ends.add(studyDayEnd(ends.last, offsetAt));
  }
  final counts = List.filled(chartDays, 0);
  for (final state in states) {
    // A card due before the day ends, today's or overdue, is on no later day.
    final index = ends.indexWhere(state.due.isBefore);
    if (index > 0) counts[index]++;
  }
  for (var after = 1; after < chartDays; after++) {
    if (counts[after] > 0) {
      return (after: after, cards: min(counts[after], reviews));
    }
  }
  return null;
}
