import 'dart:math';

import 'package:drift/drift.dart' show DataClass;

import '../../account/account.dart';
import '../../database/database.dart';
import 'failure.dart';
import 'push_queue.dart';
import 'server.dart';
import 'sync_store.dart';

/// One sync run for the signed-in account: claim the database, read the
/// horizon, pull the models the account runs and every table, rebuilding one
/// the horizon has passed, compute the memories that changed, settle the past
/// study days' goals, pull the study settings, then push what is unsynced and
/// purge the local tombstones.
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
    // The days the server took of the last request: it leaves out one that has
    // begun in no time zone, which then stays unsynced (ADR 0331).
    var taken = const <String>{};
    _queues = [
      decks,
      cards,
      // Before the answers: another device that pulled a day's answers without
      // its goal would take the day for one that was met.
      PushQueue<StudyGoalRow>(
        unsynced: _store.unsyncedStudyGoals,
        send: (owner, rows) async =>
            taken = await _server.pushStudyGoals(owner, rows),
        acknowledge: (rows) => _store.acknowledgeStudyGoals([
          for (final row in rows)
            if (taken.contains(row.day)) row,
        ]),
        keyOf: (row) => row.day,
        pageSize: pageSize,
      ),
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
      PushQueue<CardMemoryRow>(
        unsynced: _store.unsyncedCardMemories,
        send: _server.pushCardMemories,
        acknowledge: _store.acknowledgeCardMemories,
        keyOf: (row) => row.cardId,
        pageSize: pageSize,
        parent: (
          queue: cards,
          keyOf: (row) => row.cardId,
          drop: _store.dropCardMemories,
        ),
      ),
      // After the decks, whose ids it names.
      PushQueue<ExamRow>(
        unsynced: () async => [?await _store.unsyncedExam()],
        send: _sendExam,
        acknowledge: (rows) => _store.acknowledgeExam(rows.single),
        keyOf: (row) => '${row.id}',
        pageSize: 1,
      ),
      PushQueue<StudyTimeChoiceRow>(
        unsynced: () async => [?await _store.unsyncedStudyTimeChoice()],
        send: _sendStudyTimeChoice,
        acknowledge: (rows) => _store.acknowledgeStudyTimeChoice(rows.single),
        keyOf: (row) => '${row.id}',
        pageSize: 1,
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
    // Before the reviews, whose memories are computed under them.
    await _store.applyScheduleModels(await _server.pullScheduleModels(account));
    await _pull(account, horizon);
    await _store.refoldStale();
    await _store.settleStudyGoals();
    // The study settings are one row a user, pulled whole each run.
    await _store.applyStudySettings(await _server.pullStudySettings(account));
    // So is the picked study time.
    await _store.applyStudyTimeChoice(
      await _server.pullStudyTimeChoice(account),
    );
    // The exam is one row a user too.
    await _store.applyExamOpen(await _server.examModeOpen(account));
    await _store.applyExam(await _server.pullExam(account));
    var complete = true;
    for (final queue in _queues) {
      complete = await queue.push(account) && complete;
    }
    await _store.purge();
    return complete;
  }

  /// Sends the one exam of [rows]. Where the server refuses it, as one turned
  /// on away from the network by a plan since ended, the device takes the
  /// server's again.
  Future<void> _sendExam(UserId owner, List<ExamRow> rows) async {
    try {
      await _server.pushExam(owner, rows.single);
    } on SyncRefused {
      await _store.revertExam(rows.single, await _server.pullExam(owner));
    }
  }

  /// Sends the one picked study time of [rows]. Where the server refuses it,
  /// as one made before it opens to the account, the device takes the server's
  /// again.
  Future<void> _sendStudyTimeChoice(
    UserId owner,
    List<StudyTimeChoiceRow> rows,
  ) async {
    try {
      await _server.pushStudyTimeChoice(owner, rows.single);
    } on SyncRefused {
      await _store.revertStudyTimeChoice(
        rows.single,
        await _server.pullStudyTimeChoice(owner),
      );
    }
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
      final complete = [
        await _pullTable(
          SyncedTable.decks,
          cursors.decksRevision,
          horizon,
          (after, limit) => _server.pullDecks(account, after, limit),
          _store.applyDecks,
          (row) => row.id,
        ),
        await _pullTable(
          SyncedTable.cards,
          cursors.cardsRevision,
          horizon,
          (after, limit) => _server.pullCards(account, after, limit),
          _store.applyCards,
          (row) => row.id,
        ),
        // Before the answers, as they are pushed.
        await _pullTable(
          SyncedTable.studyGoals,
          cursors.studyGoalsRevision,
          horizon,
          (after, limit) => _server.pullStudyGoals(account, after, limit),
          _store.applyStudyGoals,
          (row) => row.day,
        ),
        await _pullTable(
          SyncedTable.reviews,
          cursors.reviewsRevision,
          horizon,
          (after, limit) => _server.pullReviews(account, after, limit),
          _store.applyReviews,
          (row) => row.id,
        ),
      ].every((table) => table);
      if (complete) return;
      if (pass == maxPullPasses) throw const SyncFailed(MissingParent());
    }
  }

  /// Pulls [table] page by page from [after]; false when a page stopped at a
  /// row whose parent has not arrived.
  ///
  /// A cursor above zero but below the horizon may have passed a purged
  /// tombstone, so the table is rebuilt: pulled from revision 0, then each
  /// synced local row the pull did not return is deleted. The cursor moves
  /// only after that, so a rebuild cut short starts over on the next run
  /// (ADR 0278).
  ///
  /// A completed pull raises the cursor to the watermark, so a table no one
  /// writes keeps up with the horizon.
  Future<bool> _pullTable<R>(
    SyncedTable table,
    int after,
    Horizon horizon,
    Future<List<Pulled<R>>> Function(int after, int limit) pull,
    Future<bool> Function(List<Pulled<R>> page, {required bool moveCursor})
    apply,
    String Function(R row) keyOf,
  ) async {
    final rebuild = after > 0 && after < horizon.horizon;
    final pulled = <String>{};
    var cursor = rebuild ? 0 : after;
    while (true) {
      final page = await pull(cursor, pageSize);
      if (!await apply(page, moveCursor: !rebuild)) return false;
      if (rebuild) {
        pulled.addAll([for (final (:row, revision: _) in page) keyOf(row)]);
      }
      if (page.isNotEmpty) cursor = page.last.revision;
      if (page.length < pageSize) break;
    }
    if (rebuild) await _store.forgetUnpulled(table, pulled);
    await _store.raiseCursor(table, max(cursor, horizon.watermark));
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
