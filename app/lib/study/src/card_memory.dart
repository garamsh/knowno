import '../../database/database.dart';
import 'failure.dart';
import 'model.dart';

/// The state a card's stored reviews lead to under the models its account has
/// run, as `Scheduler.fold` computes it; null without a review.
typedef Fold = Future<CardState?> Function(
  List<ReviewRow> reviews,
  List<ScheduleModelRow> models,
);

/// Stores in [db] the memory [fold] computes from every stored review of
/// [card], unsynced and edited [at], where it differs from the stored one; a
/// card without a review keeps none. The caller holds the transaction, so the
/// memory is stored with the reviews it is computed from.
///
/// Throws the [SchedulingFailure] of reviews the engine refuses, and then
/// writes nothing.
Future<void> storeMemory(
  AppDatabase db,
  String card,
  Fold fold, {
  required DateTime at,
}) async {
  final reviews = await (db.select(
    db.reviews,
  )..where((review) => review.cardId.equals(card))).get();
  final state = await fold(reviews, await db.select(db.scheduleModels).get());
  if (state == null) {
    await (db.delete(
      db.cardMemories,
    )..where((row) => row.cardId.equals(card))).go();
    return;
  }
  final stored = await (db.select(
    db.cardMemories,
  )..where((row) => row.cardId.equals(card))).getSingleOrNull();
  if (stored != null &&
      stored.reviewCount == reviews.length &&
      stateOf(stored) == state) {
    return;
  }
  await db
      .into(db.cardMemories)
      .insertOnConflictUpdate(
        // As a companion, so an FSRS-6 row replacing one of FSRS-7 clears the
        // fast stability; a row class leaves its nulls out.
        CardMemoryRow(
          cardId: card,
          model: state.stabilityFast == null ? 6 : 7,
          stability: state.stability,
          stabilityFast: state.stabilityFast,
          difficulty: state.difficulty,
          lastReview: state.lastReview,
          due: state.due,
          reviewCount: reviews.length,
          updatedAt: at,
          dirty: true,
        ).toCompanion(false),
      );
}

/// The state a stored memory holds.
CardState stateOf(CardMemoryRow row) => CardState(
  stability: row.stability,
  stabilityFast: row.stabilityFast,
  difficulty: row.difficulty,
  lastReview: row.lastReview,
  due: row.due,
);
