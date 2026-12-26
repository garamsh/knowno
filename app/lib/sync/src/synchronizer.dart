import 'package:drift/drift.dart' show DataClass;

import '../../account/account.dart';
import '../../database/database.dart';
import 'failure.dart';
import 'push_queue.dart';
import 'server.dart';
import 'sync_store.dart';

/// One sync run for the signed-in account: claim the database, read the
/// horizon, pull every table, rebuilding one the horizon has passed, and
/// recompute the states of cards whose reviews changed, and pull the study
/// settings, then push what is unsynced and purge the local tombstones.
class Synchronizer {
  Synchronizer(this._store, this._server, {this.pageSize = 500}) {
    final decks = PushQueue<DeckRow>(
      unsynced: _store.unsyncedDecks,
      send: _server.pushDecks,
      acknowledge: _store.acknowledgeDecks,
      keyOf: (row) => row.id,
      pageSize: pageSize,
    );
    final cards = PushQueue<CardRow>(
      unsynced: _store.unsyncedCards,
      send: _server.pushCards,
      acknowledge: _store.acknowledgeCards,
      keyOf: (row) => row.id,
      pageSize: pageSize,
      parent: (
        queue: decks,
        keyOf: (row) => row.deckId,
        drop: (keys) => _store.drop(SyncedTable.cards, keys),
      ),
    );
    _queues = [
      decks,
      cards,
      PushQueue<ReviewRow>(
        unsynced: _store.unsyncedReviews,
        send: _server.pushReviews,
        acknowledge: _store.acknowledgeReviews,
        keyOf: (row) => row.id,
        pageSize: pageSize,
        parent: (
          queue: cards,
          keyOf: (row) => row.cardId,
          drop: (keys) => _store.drop(SyncedTable.reviews, keys),
        ),
      ),
      PushQueue<CardStateRow>(
        unsynced: _store.unsyncedCardStates,
        send: _server.pushCardStates,
        acknowledge: _store.acknowledgeCardStates,
        keyOf: (row) => row.cardId,
        pageSize: pageSize,
        parent: (
          queue: cards,
          keyOf: (row) => row.cardId,
          drop: (keys) => _store.drop(SyncedTable.cardStates, keys),
        ),
      ),
      PushQueue<StudySettingsRow>(
        unsynced: () async => [?await _store.unsyncedStudySettings()],
        send: (owner, rows) => _server.pushStudySettings(owner, rows.single),
        acknowledge: (rows) => _store.acknowledgeStudySettings(rows.single),
        keyOf: (row) => '${row.id}',
        pageSize: 1,
      ),
    ];
  }

  final SyncStore _store;
  final SyncServer _server;

  /// What a run pushes, each table after the one its rows reference.
  late final List<PushQueue<DataClass>> _queues;

  /// The most rows one pull request asks for, and one push request sends; a
  /// push request is bounded in bytes too, by [PushQueue.maxRequestBytes].
  final int pageSize;

  /// How many times a pull starts over when a row arrived before its parent.
  static const maxPullPasses = 3;

  /// Syncs [account]'s rows; false when the server refused one, which stays
  /// unsynced. Throws a [SyncFailure] when the run stops.
  Future<bool> run(UserId account) async {
    await _store.claim(account);
    // Read before the pull starts, so the watermark covers what it returns.
    final horizon = await _server.horizon();
    await _pull(account, horizon);
    // The study settings are one row a user, pulled whole each run.
    await _store.applyStudySettings(await _server.pullStudySettings(account));
    var complete = true;
    for (final queue in _queues) {
      complete = await queue.push(account) && complete;
    }
    await _store.purge();
    return complete;
  }

  /// Sends every row the server refused again on the next run.
  void retryRefused() {
    for (final queue in _queues) {
      queue.retryRefused();
    }
  }

  Future<void> _pull(UserId account, Horizon horizon) async {
    for (var pass = 1; ; pass++) {
      final cursors = await _store.cursors();
      final reviewed = <String>{};
      final complete = [
        await _pullTable(
          SyncedTable.decks,
          cursors.decksRevision,
          horizon,
          (after, limit) => _server.pullDecks(account, after, limit),
          _store.applyDecks,
          (row) => row.id,
          reviewed,
        ),
        await _pullTable(
          SyncedTable.cards,
          cursors.cardsRevision,
          horizon,
          (after, limit) => _server.pullCards(account, after, limit),
          _store.applyCards,
          (row) => row.id,
          reviewed,
        ),
        await _pullTable(
          SyncedTable.reviews,
          cursors.reviewsRevision,
          horizon,
          (after, limit) => _server.pullReviews(account, after, limit),
          _store.applyReviews,
          (row) => row.id,
          reviewed,
        ),
        await _pullTable(
          SyncedTable.cardStates,
          cursors.cardStatesRevision,
          horizon,
          (after, limit) => _server.pullCardStates(account, after, limit),
          _store.applyCardStates,
          (row) => row.cardId,
          reviewed,
        ),
      ].every((table) => table);
      // After the states are pulled, so a recomputed state replaces a pulled one.
      await _store.recompute(reviewed);
      if (complete) return;
      if (pass == maxPullPasses) throw const SyncFailed(MissingParent());
    }
  }

  /// Pulls [table] page by page from [after]; false when a page stopped at a
  /// row whose parent has not arrived.
  ///
  /// A cursor above zero but below the horizon may have passed a purged
  /// tombstone, so the table is rebuilt: pulled from revision 0, then each
  /// synced local row the pull did not return is deleted. A completed pull
  /// raises the cursor to the watermark, so a table no one writes keeps up
  /// with the horizon.
  Future<bool> _pullTable<R>(
    SyncedTable table,
    int after,
    Horizon horizon,
    Future<List<Pulled<R>>> Function(int after, int limit) pull,
    Future<PageApplied> Function(List<Pulled<R>> page) apply,
    String Function(R row) keyOf,
    Set<String> reviewed,
  ) async {
    final rebuild = after > 0 && after < horizon.horizon;
    final pulled = <String>{};
    var cursor = rebuild ? 0 : after;
    while (true) {
      final page = await pull(cursor, pageSize);
      final applied = await apply(page);
      reviewed.addAll(applied.reviewedCards);
      if (!applied.complete) return false;
      if (rebuild) {
        pulled.addAll([for (final (:row, revision: _) in page) keyOf(row)]);
      }
      if (page.length < pageSize) break;
      cursor = page.last.revision;
    }
    if (rebuild) await _store.forgetUnpulled(table, pulled);
    await _store.raiseCursor(table, horizon.watermark);
    return true;
  }
}

/// A pulled row's parent did not arrive within [Synchronizer.maxPullPasses]
/// passes, which the server's foreign keys should rule out.
final class MissingParent implements Exception {
  const MissingParent();

  @override
  String toString() =>
      'MissingParent: a pulled row has no parent on the device';
}
