import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show mapEquals;

import '../../account/account.dart';
import '../../database/database.dart';
import '../../study/study.dart';
import 'failure.dart';
import 'merge.dart';
import 'server.dart';

/// One of the tables pulled row by row.
enum SyncedTable {
  decks('decks', 'id', 'decks_revision'),
  cards('cards', 'id', 'cards_revision'),
  reviews('reviews', 'id', 'reviews_revision'),
  studyGoals('study_goals', 'day', 'study_goals_revision');

  const SyncedTable(this._name, this._key, this._cursor);

  final String _name;

  /// The column a row is identified by.
  final String _key;

  /// The table's pull cursor in `sync_state`.
  final String _cursor;
}

/// The most ids one statement binds.
const _idsPerStatement = 500;

/// How many cards [SyncStore.refoldStale] computes in one transaction.
const _cardsPerTransaction = 50;

/// Reads and writes what sync keeps in the local database: the owner, the
/// pull cursors, the dirty flags, and the rows pulls bring.
///
/// A database exception reaches the caller as [SyncFailed].
class SyncStore {
  SyncStore(this._db, this._scheduler, {required this._clock, this._clearRest});

  final AppDatabase _db;
  final Scheduler _scheduler;
  final DateTime Function() _clock;

  /// Removes what the device keeps of the owner outside the database, and,
  /// where that account was just deleted, what it keeps for its return.
  final Future<void> Function({UserId? deleted})? _clearRest;

  /// The account the database belongs to; null while none does.
  Future<UserId?> owner() => _guard(() async {
    final row = await _db.select(_db.syncState).getSingleOrNull();
    return row == null ? null : UserId(row.owner);
  });

  /// The pull cursor of each table.
  Future<SyncStateRow> cursors() =>
      _guard(() => _db.select(_db.syncState).getSingle());

  /// Makes [account] the owner. A database another account owns is cleared
  /// first, so none of its rows is pushed; one no account owns keeps its rows,
  /// which were written unsynced and are pushed as [account]'s.
  Future<void> claim(UserId account) => _guard(() async {
    final kept = await _db.select(_db.syncState).getSingleOrNull();
    // While the rows still name their owner, so a run that stops here clears
    // again.
    if (kept != null && kept.owner != account.value) await _clearRest?.call();
    await _db.transaction(() async {
      final row = await _db.select(_db.syncState).getSingleOrNull();
      if (row?.owner == account.value) return;
      if (row != null) await _deleteAll();
      await _db
          .into(_db.syncState)
          .insert(
            SyncStateCompanion.insert(
              id: const Value(0),
              owner: account.value,
              decksRevision: 0,
              cardsRevision: 0,
              reviewsRevision: 0,
            ),
          );
    });
  });

  /// Deletes every synced row, the owner and the cursors, and what the device
  /// keeps of the owner beside them; the rows go even where that fails.
  Future<void> clear({UserId? deleted}) => _guard(() async {
    try {
      await _clearRest?.call(deleted: deleted);
    } finally {
      await _db.transaction(_deleteAll);
    }
  });

  Future<void> _deleteAll() async {
    await _db.delete(_db.cardMemories).go();
    await _db.delete(_db.scheduleModels).go();
    await _db.delete(_db.reviews).go();
    await _db.delete(_db.cards).go();
    await _db.delete(_db.decks).go();
    await _db.delete(_db.syncState).go();
    await _db.delete(_db.studySettings).go();
    await _db.delete(_db.studyGoals).go();
    await _db.delete(_db.exams).go();
    await _db.delete(_db.examAccess).go();
    await _db.delete(_db.studyTimeChoices).go();
    await _db.delete(_db.mediaUploads).go();
    await _db.delete(_db.mediaDeletions).go();
  }

  /// Whether any row is waiting to be pushed, or any media file waiting to
  /// be uploaded or deleted.
  ///
  /// A study goal does not count: it changes with an answer or a card, which
  /// do, or in a sync run itself, and one the server leaves out, from a clock
  /// that was ahead, would otherwise hold back [purge] and ask at every
  /// sign-out until its day came.
  Future<bool> hasUnsynced() => _guard(() async {
    for (final queue in <ResultSetImplementation<dynamic, dynamic>>[
      _db.mediaUploads,
      _db.mediaDeletions,
    ]) {
      final query = _db.customSelect(
        'SELECT 1 FROM ${queue.entityName} LIMIT 1',
        readsFrom: {queue},
      );
      if (await query.getSingleOrNull() != null) return true;
    }
    for (final table in <ResultSetImplementation<dynamic, dynamic>>[
      _db.decks,
      _db.cards,
      _db.reviews,
      _db.cardMemories,
      _db.studySettings,
      _db.exams,
      _db.studyTimeChoices,
    ]) {
      final query = _db.customSelect(
        // The term repeats the partial index's, which SQLite needs to use it.
        'SELECT 1 FROM ${table.entityName} WHERE "dirty" LIMIT 1',
        readsFrom: {table},
      );
      if (await query.getSingleOrNull() != null) return true;
    }
    return false;
  });

  Future<bool> applyDecks(
    List<Pulled<DeckRow>> page, {
    required bool moveCursor,
  }) => _apply(
    page,
    moveCursor: moveCursor,
    local: (row) => (_db.select(
      _db.decks,
    )..where((deck) => deck.id.equals(row.id))).getSingleOrNull(),
    hasParent: (row) async => true,
    merge: mergeDeck,
    // As a companion, so a column the server cleared, such as a removed
    // image, is written as null; a row class leaves its nulls out.
    take: (row) =>
        _db.into(_db.decks).insertOnConflictUpdate(row.toCompanion(false)),
    keep: (row) =>
        _db.into(_db.decks).insertOnConflictUpdate(row.copyWith(dirty: true)),
    cursor: (revision) => SyncStateCompanion(decksRevision: Value(revision)),
  );

  Future<bool> applyCards(
    List<Pulled<CardRow>> page, {
    required bool moveCursor,
  }) => _apply(
    page,
    moveCursor: moveCursor,
    local: (row) => (_db.select(
      _db.cards,
    )..where((card) => card.id.equals(row.id))).getSingleOrNull(),
    hasParent: (row) => _exists(_db.decks, row.deckId),
    merge: mergeCard,
    take: (row) => _db.into(_db.cards).insertOnConflictUpdate(row),
    keep: (row) =>
        _db.into(_db.cards).insertOnConflictUpdate(row.copyWith(dirty: true)),
    cursor: (revision) => SyncStateCompanion(cardsRevision: Value(revision)),
  );

  Future<bool> applyReviews(
    List<Pulled<ReviewRow>> page, {
    required bool moveCursor,
  }) => _apply(
    page,
    moveCursor: moveCursor,
    local: (row) => (_db.select(
      _db.reviews,
    )..where((review) => review.id.equals(row.id))).getSingleOrNull(),
    hasParent: (row) => _exists(_db.cards, row.cardId),
    merge: mergeReview,
    take: (row) => _db.into(_db.reviews).insertOnConflictUpdate(row),
    keep: (row) =>
        _db.into(_db.reviews).insertOnConflictUpdate(row.copyWith(dirty: true)),
    cursor: (revision) => SyncStateCompanion(reviewsRevision: Value(revision)),
    changesCard: (local, remote) =>
        local == null || local.rating != remote.rating ? remote.cardId : null,
  );

  /// Merges a [page] of the server's study goals into the device's, as the
  /// server merges a pushed one, and moves the cursor as the other tables'
  /// does. A day the merge leaves other than the server's stays unsynced.
  Future<bool> applyStudyGoals(
    List<Pulled<StudyGoalRow>> page, {
    required bool moveCursor,
  }) => _guard(
    () => _db.transaction(() async {
      for (final (:row, revision: _) in page) {
        final mine = await _studyGoal(row.day);
        final merged = mine == null ? row : mergeStudyGoals(row, mine);
        final kept = merged.copyWith(dirty: false) == row
            ? row
            : merged.copyWith(dirty: true);
        if (kept != mine) {
          await _db.into(_db.studyGoals).insertOnConflictUpdate(kept);
        }
      }
      if (moveCursor && page.isNotEmpty) {
        await _db
            .update(_db.syncState)
            .write(
              SyncStateCompanion(studyGoalsRevision: Value(page.last.revision)),
            );
      }
      return true;
    }),
  );

  Future<StudyGoalRow?> _studyGoal(String day) => (_db.select(
    _db.studyGoals,
  )..where((row) => row.day.equals(day))).getSingleOrNull();

  /// Settles the study days before today from what the pull brought
  /// ([settlePastGoals]).
  Future<void> settleStudyGoals() =>
      _guard(() => settlePastGoals(_db, now: _clock()));

  /// Stores [pulled], every model the account has run. Where they are not the
  /// ones on the device, each memory was computed under others, and is left
  /// for [refoldStale] in the same transaction.
  Future<void> applyScheduleModels(List<ScheduleModelRow> pulled) => _guard(
    () => _db.transaction(() async {
      final models = {
        for (final row in pulled) storedTime(row.since): row.model,
      };
      final stored = {
        for (final row in await _db.select(_db.scheduleModels).get())
          row.since: row.model,
      };
      if (mapEquals(models, stored)) return;
      await _db.delete(_db.scheduleModels).go();
      for (final MapEntry(key: since, value: model) in models.entries) {
        await _db
            .into(_db.scheduleModels)
            .insert(ScheduleModelRow(since: since, model: model));
      }
      await _db
          .update(_db.cardMemories)
          .write(
            const CardMemoriesCompanion(
              reviewCount: Value(0),
              dirty: Value(false),
            ),
          );
    }),
  );

  /// Applies [page] in one transaction, in revision order, and moves the
  /// table's cursor to the last row applied where [moveCursor] says so. False
  /// when a row's parent is not yet on the device: the page then ends before
  /// it.
  ///
  /// The memory of each card [changesCard] names is computed again in the same
  /// transaction, so no run ends with a review on the device, its cursor past
  /// it, and the memory without it (ADR 0278).
  Future<bool> _apply<R>(
    List<Pulled<R>> page, {
    required bool moveCursor,
    required Future<R?> Function(R row) local,
    required Future<bool> Function(R row) hasParent,
    required Kept Function(R? local, R remote) merge,
    required Future<void> Function(R row) take,
    required Future<void> Function(R row) keep,
    required SyncStateCompanion Function(int revision) cursor,
    String? Function(R? local, R remote)? changesCard,
  }) => _guard(
    () => _db.transaction(() async {
      final reviewed = <String>{};
      int? last;
      var complete = true;
      for (final (:row, :revision) in page) {
        if (!await hasParent(row)) {
          complete = false;
          break;
        }
        final mine = await local(row);
        switch (merge(mine, row)) {
          case Kept.remote:
            // A row pulled again is not written again: each write counts as a
            // local edit, which starts another run while a row is unsynced.
            if (mine != row) await take(row);
            if (changesCard?.call(mine, row) case final card?) {
              reviewed.add(card);
            }
          case Kept.local:
            // A kept local row differs from the server's, so it is pushed.
            await keep(mine as R);
        }
        last = revision;
      }
      for (final card in reviewed) {
        await _refold(card);
      }
      if (last != null && moveCursor) {
        await _db.update(_db.syncState).write(cursor(last));
      }
      return complete;
    }),
  );

  Future<bool> _exists(TableInfo<Table, dynamic> table, String id) async {
    final query = _db.customSelect(
      'SELECT 1 FROM ${table.entityName} WHERE id = ?',
      variables: [Variable.withString(id)],
      readsFrom: {table},
    );
    return await query.getSingleOrNull() != null;
  }

  /// Moves [table]'s cursor up to [revision], leaving one already above it.
  Future<void> raiseCursor(SyncedTable table, int revision) => _guard(
    () => _db.customUpdate(
      'UPDATE sync_state SET ${table._cursor} = max(${table._cursor}, ?)',
      variables: [Variable.withInt(revision)],
      updates: {_db.syncState},
    ),
  );

  /// Deletes each synced row of [table] whose key is not in [pulled]: the
  /// rows a rebuild found the server no longer holds. An unsynced row stays.
  Future<void> forgetUnpulled(SyncedTable table, Set<String> pulled) => _guard(
    () => _db.transaction(() async {
      final synced = await _db
          .customSelect(
            'SELECT ${table._key} AS k FROM ${table._name} WHERE NOT "dirty"',
            readsFrom: {_tableOf(table)},
          )
          .get();
      await _delete(table, [
        for (final row in synced)
          if (!pulled.contains(row.read<String>('k'))) row.read<String>('k'),
      ]);
    }),
  );

  /// Deletes the rows of [table] keyed by [keys], with what cascades from
  /// them.
  Future<void> drop(SyncedTable table, List<String> keys) =>
      _guard(() => _db.transaction(() => _delete(table, keys)));

  Future<void> _delete(SyncedTable table, List<String> keys) async {
    for (var start = 0; start < keys.length; start += _idsPerStatement) {
      final chunk = keys.skip(start).take(_idsPerStatement).toList();
      await _db.customUpdate(
        'DELETE FROM ${table._name} WHERE ${table._key} IN '
        '(${List.filled(chunk.length, '?').join(', ')})',
        variables: [for (final key in chunk) Variable.withString(key)],
        updates: {_tableOf(table)},
        updateKind: UpdateKind.delete,
      );
    }
  }

  /// Purges the local tombstones once nothing is unsynced: a card or deck
  /// tombstone loses its content in place, a card its sides and key, a deck
  /// its name and description, made private. The rows stay, so a review that arrives later still finds its
  /// card, and nothing cascades to a review. Nothing is marked unsynced, since
  /// the server strips its own copy.
  Future<void> purge() => _guard(
    () => _db.transaction(() async {
      if (await hasUnsynced()) return;
      await _db.customUpdate(
        "UPDATE cards SET front = '[]', back = '[]', card_key = '' "
        "WHERE deleted_at IS NOT NULL "
        "AND (front <> '[]' OR back <> '[]' OR card_key <> '')",
        updates: {_db.cards},
      );
      await _db.customUpdate(
        "UPDATE decks SET name = '', description = NULL, "
        "visibility = 'private' WHERE deleted_at IS NOT NULL "
        "AND (name <> '' OR description IS NOT NULL "
        "OR visibility <> 'private')",
        updates: {_db.decks},
      );
    }),
  );

  TableInfo<Table, dynamic> _tableOf(SyncedTable table) => switch (table) {
    SyncedTable.decks => _db.decks,
    SyncedTable.cards => _db.cards,
    SyncedTable.reviews => _db.reviews,
    SyncedTable.studyGoals => _db.studyGoals,
  };

  /// Stores the memory [card]'s reviews lead to, unsynced, where it differs
  /// from the stored one.
  ///
  /// Reviews the engine refuses leave it as it is: the engine refuses them on
  /// every run, so failing here would hold the pull at their page for good.
  Future<void> _refold(String card) async {
    try {
      await storeMemory(_db, card, _scheduler.fold, at: _clock());
    } on SchedulingFailure {
      return;
    }
  }

  /// Computes again each memory that is not of all its card's reviews: one an
  /// earlier version or another model computed, one missing, and one whose
  /// reviews are gone. Run after a pull, when the device holds every review.
  ///
  /// The cards are taken a few to a transaction, so the app reads and writes
  /// between them, and what a run cut short leaves the next run finds.
  Future<void> refoldStale() => _guard(() async {
    final rows = await _db
        .customSelect(
          'SELECT r.card_id AS card FROM '
          '(SELECT card_id, count(*) AS reviews FROM reviews GROUP BY card_id) '
          'AS r LEFT JOIN card_memories AS m ON m.card_id = r.card_id '
          'WHERE m.review_count IS NOT r.reviews '
          'UNION ALL SELECT card_id FROM card_memories AS m WHERE NOT EXISTS '
          '(SELECT 1 FROM reviews WHERE reviews.card_id = m.card_id)',
          readsFrom: {_db.reviews, _db.cardMemories},
        )
        .get();
    final cards = [for (final row in rows) row.read<String>('card')];
    for (var start = 0; start < cards.length; start += _cardsPerTransaction) {
      await _db.transaction(() async {
        for (final card in cards.skip(start).take(_cardsPerTransaction)) {
          await _refold(card);
        }
      });
    }
  });

  Future<List<DeckRow>> unsyncedDecks() =>
      _guard(() => (_db.select(_db.decks)..where((row) => row.dirty)).get());

  Future<List<CardRow>> unsyncedCards() =>
      _guard(() => (_db.select(_db.cards)..where((row) => row.dirty)).get());

  Future<List<ReviewRow>> unsyncedReviews() =>
      _guard(() => (_db.select(_db.reviews)..where((row) => row.dirty)).get());

  Future<List<CardMemoryRow>> unsyncedCardMemories() => _guard(
    () => (_db.select(_db.cardMemories)..where((row) => row.dirty)).get(),
  );

  Future<List<StudyGoalRow>> unsyncedStudyGoals() => _guard(
    () => (_db.select(_db.studyGoals)..where((row) => row.dirty)).get(),
  );

  /// Deletes the memories of [cards].
  Future<void> dropCardMemories(List<String> cards) => _guard(
    () => (_db.delete(
      _db.cardMemories,
    )..where((row) => row.cardId.isIn(cards))).go(),
  );

  /// Merges the server's study settings, [pulled], into the device's: the
  /// later edit wins, and a device's copy kept stays unsynced so the next push
  /// repairs the server's. No row on the server leaves the device's as it is.
  Future<void> applyStudySettings(StudySettingsRow? pulled) => _guard(
    () => _db.transaction(() async {
      if (pulled == null) return;
      final local = await _db.select(_db.studySettings).getSingleOrNull();
      final kept = switch (mergeStudySettings(local, pulled)) {
        Kept.remote => pulled.copyWith(dirty: false),
        Kept.local => local!.copyWith(dirty: true),
      };
      // The row is pulled whole on every run, and each write starts another
      // run while a row is unsynced, so an unchanged one is not written.
      if (kept == local) return;
      await _db.into(_db.studySettings).insertOnConflictUpdate(kept);
    }),
  );

  /// The study settings waiting to be pushed, or null.
  Future<StudySettingsRow?> unsyncedStudySettings() => _guard(
    () => (_db.select(
      _db.studySettings,
    )..where((row) => row.dirty)).getSingleOrNull(),
  );

  /// Clears the study settings' dirty flag while they are still as [pushed];
  /// settings changed since stay unsynced.
  Future<void> acknowledgeStudySettings(StudySettingsRow pushed) =>
      _acknowledge(
        [pushed],
        current: (row) => _db.select(_db.studySettings).getSingleOrNull(),
        clean: (row) => _db
            .into(_db.studySettings)
            .insertOnConflictUpdate(row.copyWith(dirty: false)),
      );

  /// Merges the server's picked study time, [pulled], into the device's, as
  /// [applyStudySettings] does the study settings.
  Future<void> applyStudyTimeChoice(StudyTimeChoiceRow? pulled) => _guard(
    () => _db.transaction(() async {
      if (pulled == null) return;
      final local = await _db.select(_db.studyTimeChoices).getSingleOrNull();
      final kept = switch (mergeStudyTimeChoice(local, pulled)) {
        Kept.remote => pulled.copyWith(dirty: false),
        Kept.local => local!.copyWith(dirty: true),
      };
      if (kept == local) return;
      await _db.into(_db.studyTimeChoices).insertOnConflictUpdate(kept);
    }),
  );

  /// The picked study time waiting to be pushed, or null.
  Future<StudyTimeChoiceRow?> unsyncedStudyTimeChoice() => _guard(
    () => (_db.select(
      _db.studyTimeChoices,
    )..where((row) => row.dirty)).getSingleOrNull(),
  );

  /// Puts the server's picked study time, [server], back in place of the
  /// [refused] one, or none where the server has none. A pick made since stays.
  Future<void> revertStudyTimeChoice(
    StudyTimeChoiceRow refused,
    StudyTimeChoiceRow? server,
  ) => _guard(
    () => _db.transaction(() async {
      final local = await _db.select(_db.studyTimeChoices).getSingleOrNull();
      if (local != refused) return;
      if (server == null) {
        await _db.delete(_db.studyTimeChoices).go();
      } else {
        await _db.into(_db.studyTimeChoices).insertOnConflictUpdate(server);
      }
    }),
  );

  /// Clears the picked study time's dirty flag while it is still as [pushed].
  Future<void> acknowledgeStudyTimeChoice(StudyTimeChoiceRow pushed) =>
      _acknowledge(
        [pushed],
        current: (row) => _db.select(_db.studyTimeChoices).getSingleOrNull(),
        clean: (row) => _db
            .into(_db.studyTimeChoices)
            .insertOnConflictUpdate(row.copyWith(dirty: false)),
      );

  /// Keeps whether the server opened exam mode to the account early, unless it
  /// is kept so already.
  Future<void> applyExamOpen(bool open) => _guard(
    () => _db.transaction(() async {
      final access = await _db.select(_db.examAccess).getSingleOrNull();
      if ((access?.openEarly ?? false) == open) return;
      await _db
          .into(_db.examAccess)
          .insertOnConflictUpdate(
            ExamAccessRow(id: 0, openEarly: open, plus: access?.plus ?? false),
          );
    }),
  );

  /// Merges the server's exam, [pulled], into the device's, as
  /// [applyStudySettings] does the study settings.
  Future<void> applyExam(ExamRow? pulled) => _guard(
    () => _db.transaction(() async {
      if (pulled == null) return;
      final local = await _db.select(_db.exams).getSingleOrNull();
      final kept = switch (mergeExam(local, pulled)) {
        Kept.remote => pulled.copyWith(dirty: false),
        Kept.local => local!.copyWith(dirty: true),
      };
      if (kept == local) return;
      // A companion, so a null date is written over a stored one.
      await _db.into(_db.exams).insertOnConflictUpdate(kept.toCompanion(false));
    }),
  );

  /// The exam waiting to be pushed, or null.
  Future<ExamRow?> unsyncedExam() => _guard(
    () => (_db.select(_db.exams)..where((row) => row.dirty)).getSingleOrNull(),
  );

  /// Puts the server's exam, [server], back in place of the [refused] change,
  /// or none where the server has none. A change made since stays.
  Future<void> revertExam(ExamRow refused, ExamRow? server) => _guard(
    () => _db.transaction(() async {
      if (await _db.select(_db.exams).getSingleOrNull() != refused) return;
      if (server == null) {
        await _db.delete(_db.exams).go();
      } else {
        await _db
            .into(_db.exams)
            .insertOnConflictUpdate(server.toCompanion(false));
      }
    }),
  );

  /// Clears the exam's dirty flag while it is still as [pushed].
  Future<void> acknowledgeExam(ExamRow pushed) => _acknowledge(
    [pushed],
    current: (row) => _db.select(_db.exams).getSingleOrNull(),
    clean: (row) => _db
        .into(_db.exams)
        .insertOnConflictUpdate(row.copyWith(dirty: false).toCompanion(false)),
  );

  /// Clears the dirty flag of each [pushed] deck still as it was pushed; a
  /// deck edited since stays unsynced.
  Future<void> acknowledgeDecks(List<DeckRow> pushed) => _acknowledge(
    pushed,
    current: (row) => (_db.select(
      _db.decks,
    )..where((deck) => deck.id.equals(row.id))).getSingleOrNull(),
    clean: (row) =>
        _db.into(_db.decks).insertOnConflictUpdate(row.copyWith(dirty: false)),
  );

  Future<void> acknowledgeCards(List<CardRow> pushed) => _acknowledge(
    pushed,
    current: (row) => (_db.select(
      _db.cards,
    )..where((card) => card.id.equals(row.id))).getSingleOrNull(),
    clean: (row) =>
        _db.into(_db.cards).insertOnConflictUpdate(row.copyWith(dirty: false)),
  );

  Future<void> acknowledgeStudyGoals(List<StudyGoalRow> pushed) => _acknowledge(
    pushed,
    current: (row) => _studyGoal(row.day),
    clean: (row) => _db
        .into(_db.studyGoals)
        .insertOnConflictUpdate(row.copyWith(dirty: false)),
  );

  Future<void> acknowledgeReviews(List<ReviewRow> pushed) => _acknowledge(
    pushed,
    current: (row) => (_db.select(
      _db.reviews,
    )..where((review) => review.id.equals(row.id))).getSingleOrNull(),
    clean: (row) => _db
        .into(_db.reviews)
        .insertOnConflictUpdate(row.copyWith(dirty: false)),
  );

  Future<void> acknowledgeCardMemories(List<CardMemoryRow> pushed) =>
      _acknowledge(
        pushed,
        current: (row) =>
            (_db.select(_db.cardMemories)
                  ..where((memory) => memory.cardId.equals(row.cardId)))
                .getSingleOrNull(),
        clean: (row) => _db
            .into(_db.cardMemories)
            .insertOnConflictUpdate(row.copyWith(dirty: false)),
      );

  Future<void> _acknowledge<R>(
    List<R> pushed, {
    required Future<R?> Function(R row) current,
    required Future<void> Function(R row) clean,
  }) => _guard(
    () => _db.transaction(() async {
      for (final row in pushed) {
        if (await current(row) == row) await clean(row);
      }
    }),
  );

  /// Runs [operation], reporting any exception but a [SyncFailure] as
  /// [SyncFailed].
  Future<T> _guard<T>(Future<T> Function() operation) async {
    try {
      return await operation();
    } on SyncFailure {
      rethrow;
    } on Exception catch (cause, stackTrace) {
      Error.throwWithStackTrace(SyncFailed(cause), stackTrace);
    }
  }
}
