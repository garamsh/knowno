import 'dart:math';

import '../../database/database.dart';
import 'failure.dart';
import 'model.dart';
import 'rust/api/engine.dart';
import 'rust/api/engine.dart'
    as engine
    show repeatAt, retrievability, schedule, studyAhead;
import 'rust/frb_generated.dart';

/// A card once a study day ahead is over: its [state], whether it was [missed]
/// at its first answer of the day, and the [answers] the day took for it.
typedef StudiedCard = ({CardState state, bool missed, int answers});

/// Schedules reviews with the Rust engine.
///
/// An engine refusal reaches the caller as [SchedulingFailure].
class Scheduler {
  const Scheduler._();

  /// Loads the engine library, unless it is loaded already; the returned
  /// scheduler is ready to call.
  static Future<Scheduler> load() async {
    if (!RustLib.instance.initialized) await RustLib.init();
    return const Scheduler._();
  }

  /// The state a card reaches after its stored [reviews], under the [models]
  /// its account has run; null when there are no reviews.
  ///
  /// The reviews are taken in `reviewed_at` order, then by id, whatever order
  /// they are given in, so every device reaches the same state. Each is
  /// scheduled with its own fuzz factor, a null factor as none. The engine
  /// counts time in whole seconds, so each time is truncated.
  Future<CardState?> fold(
    List<ReviewRow> reviews,
    List<ScheduleModelRow> models,
  ) => _fold(_ordered(reviews), _changes(models));

  /// The states a card passes through over its stored [reviews], one after
  /// each, taken as [fold] takes them.
  Future<List<CardState>> history(
    List<ReviewRow> reviews,
    List<ScheduleModelRow> models,
  ) async {
    final ordered = _ordered(reviews);
    final changes = _changes(models);
    return [
      for (var count = 1; count <= ordered.length; count++)
        ?await _fold(ordered.sublist(0, count), changes),
    ];
  }

  /// When a card is shown again in the study day from [dayStart], inclusive, to
  /// [dayEnd], exclusive, after [answers], those given since [before], its state
  /// before them, in the order given. [before] is null for a new card, and when
  /// [answers] are every answer to the card.
  ///
  /// Null when it is not shown again in the day, and when the account's latest
  /// of [models] is FSRS-6, which counts whole days. The engine counts time in
  /// whole seconds, so each time is truncated. An answer the device dated before
  /// the one ahead of it, its clock set back, is taken at once after that one,
  /// and the wait still counts from its own time.
  DayRepeat? repeatAt(
    CardState? before,
    List<GivenAnswer> answers,
    List<ScheduleModelRow> models, {
    required DateTime dayStart,
    required DateTime dayEnd,
  }) {
    var last = before == null ? null : _toSeconds(before.lastReview);
    final reviews = <ReviewRecord>[];
    for (final (:answer, :at) in answers) {
      final seconds = _toSeconds(at);
      last = last == null ? seconds : max(last, seconds);
      reviews.add(ReviewRecord(answer: answer, at: last));
    }
    if (last == null || answers.isEmpty) return null;
    final Repeat? repeat;
    try {
      repeat = engine.repeatAt(
        before: before == null ? null : _parts(before),
        answers: reviews,
        // The last answer counts in the day whatever its time: a session goes on
        // in the day it opened in, and its clock may be set back.
        dayStart: min(_toSeconds(dayStart), last),
        dayEnd: max(_toSeconds(dayEnd), last + 1),
        model: latestModel(models),
      );
    } on EngineError catch (cause, stackTrace) {
      Error.throwWithStackTrace(SchedulingFailure(cause), stackTrace);
    }
    if (repeat == null) return null;
    return (
      at: _fromSeconds(_toSeconds(answers.last.at) + repeat.at - last),
      known: repeat.known,
      early: repeat.early,
    );
  }

  /// The probability of recall at [at] of a card in [state]. The engine
  /// counts time in whole seconds, so [at] is truncated.
  Future<double> retrievability(CardState state, DateTime at) => _refusable(
    () => engine.retrievability(memory: _parts(state), at: _toSeconds(at)),
  );

  Future<CardState?> _fold(
    List<FuzzedReviewRecord> history,
    List<ModelChange> changes,
  ) async {
    final schedule = await _refusable(
      () => engine.schedule(history: history, changes: changes),
    );
    return schedule == null ? null : _state(schedule.memory, schedule.due);
  }

  /// Studies [cards], each its state or null for a new one, through a study day
  /// ahead under [model], and returns each as the day is expected to leave it,
  /// in the order given: first answered at [at] and done [until], in the day
  /// that ends at [dayEnd], with the share [misses] of them missed at first.
  /// [before] is how many cards of the kind the days ahead took before.
  Future<List<StudiedCard>> studyAhead(
    List<CardState?> cards,
    Model model, {
    required DateTime at,
    required DateTime until,
    required DateTime dayEnd,
    required double misses,
    required int before,
  }) async {
    final studied = await _refusable(
      () => engine.studyAhead(
        cards: [
          for (final state in cards) state == null ? null : _parts(state),
        ],
        day: DayAhead(
          at: _toSeconds(at),
          until: _toSeconds(until),
          end: _toSeconds(dayEnd),
          misses: misses,
          before: before,
        ),
        model: model,
      ),
    );
    return [
      for (final card in studied)
        (
          state: _state(card.memory, card.due),
          missed: card.missed,
          answers: card.answers,
        ),
    ];
  }

  CardState _state(MemoryParts memory, int dueSeconds) {
    final due = _fromSeconds(dueSeconds);
    return switch (memory) {
      MemoryParts_Fsrs6(
        :final stability,
        :final difficulty,
        :final lastReview,
      ) =>
        CardState(
          stability: stability,
          difficulty: difficulty,
          lastReview: _fromSeconds(lastReview),
          due: due,
        ),
      MemoryParts_Fsrs7(
        :final stability,
        :final stabilityFast,
        :final difficulty,
        :final lastReview,
      ) =>
        CardState(
          stability: stability,
          stabilityFast: stabilityFast,
          difficulty: difficulty,
          lastReview: _fromSeconds(lastReview),
          due: due,
        ),
    };
  }

  /// Runs [call], reporting an engine refusal as [SchedulingFailure].
  Future<T> _refusable<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on EngineError catch (cause, stackTrace) {
      Error.throwWithStackTrace(SchedulingFailure(cause), stackTrace);
    }
  }
}

List<FuzzedReviewRecord> _ordered(List<ReviewRow> reviews) {
  final ordered = [...reviews]
    ..sort((a, b) {
      final byTime = a.reviewedAt.compareTo(b.reviewedAt);
      return byTime != 0 ? byTime : a.id.compareTo(b.id);
    });
  return [
    for (final review in ordered)
      FuzzedReviewRecord(
        answer: answerOf(review.rating),
        at: _toSeconds(review.reviewedAt),
        fuzzFactor: review.fuzzFactor,
      ),
  ];
}

List<ModelChange> _changes(List<ScheduleModelRow> models) => [
  for (final row in models)
    ModelChange(since: _toSeconds(row.since), model: _model(row)),
];

Model _model(ScheduleModelRow row) => switch (row.model) {
  6 => Model.fsrs6,
  7 => Model.fsrs7,
  // The `schedule_models` table's check admits no other version.
  _ => throw StateError('schedule_models holds FSRS-${row.model}'),
};

/// The model the account runs now: the latest of [models], or FSRS-7 with none.
Model latestModel(List<ScheduleModelRow> models) => models.isEmpty
    ? Model.fsrs7
    : _model(models.reduce((a, b) => b.since.isBefore(a.since) ? a : b));

MemoryParts _parts(CardState state) => switch (state.stabilityFast) {
  final stabilityFast? => MemoryParts.fsrs7(
    stability: state.stability,
    stabilityFast: stabilityFast,
    difficulty: state.difficulty,
    lastReview: _toSeconds(state.lastReview),
  ),
  null => MemoryParts.fsrs6(
    stability: state.stability,
    difficulty: state.difficulty,
    lastReview: _toSeconds(state.lastReview),
  ),
};

int _toSeconds(DateTime time) => time.millisecondsSinceEpoch ~/ 1000;

DateTime _fromSeconds(int seconds) =>
    DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true);
