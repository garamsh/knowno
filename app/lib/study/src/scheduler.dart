import '../../database/database.dart';
import 'failure.dart';
import 'model.dart';
import 'rust/api/engine.dart';
import 'rust/api/engine.dart' as engine show retrievability, schedule;
import 'rust/frb_generated.dart';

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
    if (schedule == null) return null;
    final due = _fromSeconds(schedule.due);
    return switch (schedule.memory) {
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
    ModelChange(
      since: _toSeconds(row.since),
      model: switch (row.model) {
        6 => Model.fsrs6,
        7 => Model.fsrs7,
        // The `schedule_models` table's check admits no other version.
        _ => throw StateError('schedule_models holds FSRS-${row.model}'),
      },
    ),
];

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
