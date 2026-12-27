import 'dart:math';

import '../../deck/deck.dart';
import 'rust/api/engine.dart';

/// Identifies a stored review.
extension type const ReviewId(String value) {}

/// The draw, from 0 inclusive to 1 exclusive, that picks where in its fuzz
/// range a review's interval falls. A review keeps its factor, so scheduling
/// it again gives the same due time.
extension type const FuzzFactor._(double value) {
  /// The next draw of [random].
  FuzzFactor.draw(Random random) : this._(random.nextDouble());
}

/// A reviewed card's scheduling state: the engine's memory and when the card is
/// next due.
final class CardState {
  const CardState({
    required this.stability,
    this.stabilityFast,
    required this.difficulty,
    required this.lastReview,
    required this.due,
  });

  /// In days. In FSRS-6, how long until the probability of recall falls to
  /// 0.9; in FSRS-7, the slow of its two stabilities.
  final double stability;

  /// FSRS-7's fast stability, in days; null in a state FSRS-6 computed.
  final double? stabilityFast;

  /// From 1 to 10.
  final double difficulty;
  final DateTime lastReview;
  final DateTime due;

  @override
  bool operator ==(Object other) =>
      other is CardState &&
      other.stability == stability &&
      other.stabilityFast == stabilityFast &&
      other.difficulty == difficulty &&
      other.lastReview.isAtSameMomentAs(lastReview) &&
      other.due.isAtSameMomentAs(due);

  @override
  int get hashCode => Object.hash(
    stability,
    stabilityFast,
    difficulty,
    lastReview.millisecondsSinceEpoch,
    due.millisecondsSinceEpoch,
  );

  @override
  String toString() =>
      'CardState(stability: $stability, stabilityFast: $stabilityFast, '
      'difficulty: $difficulty, '
      'lastReview: $lastReview, due: $due)';
}

/// An answer and when it was given.
typedef GivenAnswer = ({Answer answer, DateTime at});

/// When a card answered in a study day is shown again in it: at [at], whether
/// it was [known] in the day, and whether it was shown [early] in it, before
/// the time an earlier "Know" of the day set.
typedef DayRepeat = ({DateTime at, bool known, bool early});

/// An answer as stored, read back for the study day's counts.
typedef StoredAnswer = ({
  CardId card,
  Answer answer,
  DateTime at,
  Duration duration,
});

/// An answer as the study time and the pace read it: its card, what it was, when
/// it was given, how long the card was on screen, and when the card was first
/// answered.
typedef TimedAnswer = ({
  CardId card,
  Answer answer,
  DateTime at,
  Duration duration,
  DateTime firstAt,
});

/// One answer to a card, as stored.
final class Review {
  const Review({
    required this.id,
    required this.cardId,
    required this.answer,
    required this.reviewedAt,
    required this.duration,
    required this.fuzzFactor,
  });

  final ReviewId id;
  final CardId cardId;
  final Answer answer;
  final DateTime reviewedAt;

  /// How long the card was on screen before the answer.
  final Duration duration;

  /// The fuzz factor the review is scheduled with.
  final FuzzFactor fuzzFactor;

  /// This review with its answer changed to [answer], keeping its id, time,
  /// duration and fuzz factor.
  Review withAnswer(Answer answer) => Review(
    id: id,
    cardId: cardId,
    answer: answer,
    reviewedAt: reviewedAt,
    duration: duration,
    fuzzFactor: fuzzFactor,
  );
}

/// The stored rating of [answer], as the `reviews` table constrains it.
String ratingOf(Answer answer) => switch (answer) {
  Answer.know => 'good',
  Answer.dontKnow => 'again',
};

/// The answer a stored [rating] records. The `reviews` table's check admits
/// no other rating, so any other value is a broken invariant.
Answer answerOf(String rating) => switch (rating) {
  'good' => Answer.know,
  'again' => Answer.dontKnow,
  _ => throw StateError('reviews holds the unknown rating $rating'),
};
