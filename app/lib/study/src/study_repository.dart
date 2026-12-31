import 'dart:async';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';

import '../../database/database.dart';
import '../../deck/deck.dart';
import 'card_memory.dart';
import 'failure.dart';
import 'model.dart';
import 'queue.dart'
    show
        UtcOffsetAt,
        defaultDailyMinutes,
        localOffsetAt,
        studyDayEnd,
        studyDayOn;
import 'study_goals.dart';

/// Reads and writes the study domain's tables: card memories, reviews and the
/// study settings, and reads the models the account has run.
///
/// A failed read reaches the caller as [StudyStorageFailure], and a failed
/// write as [AnswerNotSaved].
class StudyRepository {
  StudyRepository(this._db, {required this._newId});

  final AppDatabase _db;
  final String Function() _newId;

  /// The same tables for what a transaction reads on its way to a write: its
  /// reads do not wait for the writes queued ([queueWrite]), which may be
  /// waiting for that transaction.
  late final _inWrite = StudyRepository(_db, newId: _newId);

  /// An event after each write to the cards, their states or the reviews,
  /// whoever writes: a session's answer, an edit or a sync's pull.
  Stream<void> get changes => _db.tableUpdates(
    TableUpdateQuery.onAllTables([_db.cards, _db.cardMemories, _db.reviews]),
  );

  /// An event after each write to a row the study day is read from, before the
  /// write's own future completes.
  Stream<void> get dayChanges => _db.tableUpdates(
    TableUpdateQuery.onAllTables([
      _db.decks,
      _db.cards,
      _db.cardMemories,
      _db.reviews,
      _db.studySettings,
      _db.scheduleModels,
    ]),
  );

  /// Completes once every write [queueWrite] was given has finished.
  Future<void> get written async => _writing;

  /// The last write [queueWrite] queued while it runs; each runs after the
  /// one before.
  Future<void>? _writing;

  /// Runs [write] once every write queued before it has finished, and holds
  /// every read until it has, so a read sees every answer given before it,
  /// though the session that gave it has closed. Completes once [write] has.
  ///
  /// An error [write] throws is reported to [FlutterError.reportError], and
  /// the reads and writes behind it still run. [write] reads nothing through
  /// this repository, which would wait on itself.
  Future<void> queueWrite(Future<void> Function() write) {
    final written = switch (_writing) {
      final writing? => writing.then((_) => write()),
      null => Future.microtask(write),
    };
    final settled = written.then<void>(
      (_) {},
      onError: (Object error, StackTrace stackTrace) =>
          FlutterError.reportError(
            FlutterErrorDetails(
              exception: error,
              stack: stackTrace,
              library: 'study',
              context: ErrorDescription('while recording an answer'),
            ),
          ),
    );
    _writing = settled;
    unawaited(
      settled.then((_) {
        if (identical(_writing, settled)) _writing = null;
      }),
    );
    return settled;
  }

  /// A fresh id for a review about to be recorded.
  ReviewId newReviewId() => ReviewId(_newId());

  /// The stored state of each of [cards] that has one; a card never reviewed
  /// is absent.
  Future<Map<CardId, CardState>> statesOf(List<CardId> cards) =>
      _read(() async {
        final query = _db.select(_db.cardMemories)
          ..where(
            (row) => row.cardId.isIn([for (final card in cards) card.value]),
          );
        return {
          for (final row in await query.get()) CardId(row.cardId): stateOf(row),
        };
      });

  /// The stored state of every reviewed card of [decks], deleted ones left out.
  Future<Map<CardId, CardState>> statesIn(DeckSelection decks) => _read(
    () async {
      final query =
          _db.select(_db.cardMemories).join([
            innerJoin(
              _db.cards,
              _db.cards.id.equalsExp(_db.cardMemories.cardId),
              useColumns: false,
            ),
          ])..where(
            _db.cards.deckId.isIn([for (final deck in decks.ids) deck.value]) &
                _db.cards.deletedAt.isNull(),
          );
      return {
        for (final row in await query.get())
          if (row.readTable(_db.cardMemories) case final memory)
            CardId(memory.cardId): stateOf(memory),
      };
    },
  );

  /// Stores [reviews] of [card], then the state [fold] computes from every
  /// stored review of it, in one transaction, each row edited [at] and left
  /// for sync to push. A review already stored under the same id is replaced,
  /// which is how a toggled answer is rewritten; one a sync pulled meanwhile
  /// is counted too.
  ///
  /// The days' goals the answer changed are stored with them ([storeGoal]), so
  /// no answer is stored without them: what [goals] reads, once they are
  /// stored, through the repository it is given.
  ///
  /// Throws the [SchedulingFailure] of reviews the engine refuses, and then
  /// stores nothing.
  Future<void> record(
    CardId card,
    List<Review> reviews,
    Fold fold, {
    required DateTime at,
    Future<List<DayGoal>> Function(StudyRepository repository)? goals,
  }) async {
    try {
      await _db.transaction(() async {
        for (final review in reviews) {
          await _db
              .into(_db.reviews)
              .insertOnConflictUpdate(
                ReviewRow(
                  id: review.id.value,
                  cardId: review.cardId.value,
                  rating: ratingOf(review.answer),
                  reviewedAt: review.reviewedAt,
                  durationMs: review.duration.inMilliseconds,
                  fuzzFactor: review.fuzzFactor.value,
                  updatedAt: at,
                  dirty: true,
                ),
              );
        }
        await storeMemory(_db, card.value, fold, at: at);
        for (final goal in await goals?.call(_inWrite) ?? const <DayGoal>[]) {
          await storeGoal(_db, goal, at: at);
        }
      });
    } on StudyFailure {
      rethrow;
    } on Exception catch (cause, stackTrace) {
      Error.throwWithStackTrace(AnswerNotSaved(cause), stackTrace);
    }
  }

  // The reads by time below are written in SQL: drift compares text times
  // through julianday(), which no index on reviewed_at serves.

  /// The stored state of every reviewed card, across every deck, deleted cards
  /// left out: their memories stay stored until they are purged.
  Future<Map<CardId, CardState>> allStates() => _read(() async {
    final query = _db.select(_db.cardMemories).join([
      innerJoin(
        _db.cards,
        _db.cards.id.equalsExp(_db.cardMemories.cardId),
        useColumns: false,
      ),
      innerJoin(
        _db.decks,
        _db.decks.id.equalsExp(_db.cards.deckId),
        useColumns: false,
      ),
    ])..where(_db.cards.deletedAt.isNull() & _db.decks.deletedAt.isNull());
    return {
      for (final row in await query.get())
        if (row.readTable(_db.cardMemories) case final memory)
          CardId(memory.cardId): stateOf(memory),
    };
  });

  /// The time of the latest answer given before [end] to each of
  /// [cards] that has one.
  Future<Map<CardId, DateTime>> latestAnswersBefore(
    List<CardId> cards,
    DateTime end,
  ) => _read(() async {
    if (cards.isEmpty) return const {};
    final rows = await _db
        .customSelect(
          'SELECT card_id, max(reviewed_at) AS latest FROM reviews '
          'WHERE reviewed_at < ? '
          'AND card_id IN (${List.filled(cards.length, '?').join(', ')}) '
          'GROUP BY card_id',
          variables: [
            Variable<DateTime>(storedTime(end)),
            for (final card in cards) Variable<String>(card.value),
          ],
          readsFrom: {_db.reviews},
        )
        .get();
    return {
      for (final row in rows)
        CardId(row.read<String>('card_id')): row.read<DateTime>('latest'),
    };
  });

  /// Every answer given at or after [from] and before [to],
  /// oldest first, each with the time of its card's first answer.
  Future<List<TimedAnswer>> answersBetween(DateTime from, DateTime to) =>
      _read(() async {
        final rows = await _db
            .customSelect(
              'SELECT r.card_id, r.rating, r.reviewed_at, r.duration_ms, ('
              'SELECT min(e.reviewed_at) FROM reviews AS e '
              'WHERE e.card_id = r.card_id'
              ') AS first_at FROM reviews AS r '
              'WHERE r.reviewed_at >= ? '
              'AND r.reviewed_at < ? ORDER BY r.reviewed_at, r.id',
              variables: [
                Variable<DateTime>(storedTime(from)),
                Variable<DateTime>(storedTime(to)),
              ],
              readsFrom: {_db.reviews},
            )
            .get();
        return [
          for (final row in rows)
            (
              card: CardId(row.read<String>('card_id')),
              answer: answerOf(row.read<String>('rating')),
              at: row.read<DateTime>('reviewed_at'),
              duration: Duration(milliseconds: row.read<int>('duration_ms')),
              firstAt: row.read<DateTime>('first_at'),
            ),
        ];
      });

  /// Every answer given at or after [since], oldest first.
  Future<List<StoredAnswer>> answersSince(DateTime since) => _read(() async {
    final rows = await _db
        .customSelect(
          'SELECT * FROM reviews WHERE reviewed_at >= ? '
          'ORDER BY reviewed_at',
          variables: [Variable<DateTime>(storedTime(since))],
          readsFrom: {_db.reviews},
        )
        .map((row) => _db.reviews.map(row.data))
        .get();
    return [
      for (final row in rows)
        (
          card: CardId(row.cardId),
          answer: answerOf(row.rating),
          at: row.reviewedAt,
          duration: Duration(milliseconds: row.durationMs),
        ),
    ];
  });

  /// Every answer to each of [cards], in the order `Scheduler.fold` takes them;
  /// a card without one is absent.
  Future<Map<CardId, List<GivenAnswer>>> answersTo(List<CardId> cards) =>
      _read(() async {
        final rows =
            await (_db.select(_db.reviews)..where(
                  (row) =>
                      row.cardId.isIn([for (final card in cards) card.value]),
                ))
                .get();
        rows.sort((a, b) {
          final byTime = a.reviewedAt.compareTo(b.reviewedAt);
          return byTime != 0 ? byTime : a.id.compareTo(b.id);
        });
        final answers = <CardId, List<GivenAnswer>>{};
        for (final row in rows) {
          (answers[CardId(row.cardId)] ??= []).add((
            answer: answerOf(row.rating),
            at: row.reviewedAt,
          ));
        }
        return answers;
      });

  /// The time of the latest answer given before [end], or null
  /// when there is none: one probe of the index on `reviewed_at`.
  Future<DateTime?> latestAnswerBefore(DateTime end) => _read(() async {
    final row = await _db
        .customSelect(
          'SELECT max(reviewed_at) AS latest FROM reviews '
          'WHERE reviewed_at < ?',
          variables: [Variable<DateTime>(storedTime(end))],
          readsFrom: {_db.reviews},
        )
        .getSingle();
    return row.readNullable<DateTime>('latest');
  });

  /// The minutes, each its start, in which a card was answered at or after
  /// [since], in no order.
  Future<List<DateTime>> answerMinutesSince(DateTime since) => _read(() async {
    final rows = await _db
        .customSelect(
          'SELECT DISTINCT substr(reviewed_at, 1, 16) AS at FROM reviews '
          'WHERE reviewed_at >= ?',
          variables: [Variable<DateTime>(storedTime(since))],
          readsFrom: {_db.reviews},
        )
        .get();
    return [
      for (final row in rows) DateTime.parse('${row.read<String>('at')}Z'),
    ];
  });

  /// The daily study minutes the user set, on any device; null while none is
  /// stored, when the day takes [defaultDailyMinutes].
  Future<int?> dailyMinutes() => _read(() async {
    final row = await _db.select(_db.studySettings).getSingleOrNull();
    return row?.dailyMinutes;
  });

  /// Stores [minutes] as the daily study minutes, edited [at] and left for
  /// sync to push. A failed write throws [SettingNotSaved].
  Future<void> setDailyMinutes(int minutes, {required DateTime at}) async {
    try {
      await _db
          .into(_db.studySettings)
          .insertOnConflictUpdate(
            StudySettingsRow(
              id: 0,
              dailyMinutes: minutes,
              updatedAt: at,
              dirty: true,
            ),
          );
    } on Exception catch (cause, stackTrace) {
      Error.throwWithStackTrace(SettingNotSaved(cause), stackTrace);
    }
  }

  /// Settles the study days before the one holding [now] ([settlePastGoals]),
  /// ahead of the day's first answer, which changes what they are counted from.
  Future<void> settleGoals(DateTime now, UtcOffsetAt offsetAt) =>
      _read(() => settlePastGoals(_db, now: now, offsetAt: offsetAt));

  /// Stores [goal] as [storeGoal] does, unless its day holds no answer any
  /// more: signing out clears them, and the goal would go to the next account.
  /// A failed write throws [StudyStorageFailure].
  Future<void> saveGoal(
    DayGoal goal, {
    required DateTime at,
    UtcOffsetAt offsetAt = localOffsetAt,
  }) => _read(
    () => _db.transaction(() async {
      final start = studyDayOn(goal.date, offsetAt);
      final last = await _inWrite.latestAnswerBefore(
        studyDayEnd(start, offsetAt),
      );
      if (last == null || last.isBefore(start)) return;
      await storeGoal(_db, goal, at: at);
    }),
  );

  /// Every study day's stored goal, by its day. A build before this one may
  /// have stored a day whose goal is not kept, which is left out.
  Future<Map<String, StudyGoalRow>> goals() => _read(
    () async => {
      for (final row in await _db.select(_db.studyGoals).get())
        if (keepsGoal(DateTime.parse('${row.day}T00:00:00Z'))) row.day: row,
    },
  );

  /// Every stored answer, in no given order. It is read [_answerPage] rows at a
  /// time, so a long history holds up no frame.
  Future<List<StoredAnswer>> allAnswers() => _read(() async {
    final answers = <StoredAnswer>[];
    var after = 0;
    while (true) {
      final rows = await _db
          .customSelect(
            'SELECT rowid AS place, card_id, rating, reviewed_at, duration_ms '
            'FROM reviews WHERE rowid > ? ORDER BY rowid LIMIT $_answerPage',
            variables: [Variable<int>(after)],
            readsFrom: {_db.reviews},
          )
          .get();
      for (final row in rows) {
        after = row.read<int>('place');
        answers.add((
          card: CardId(row.read<String>('card_id')),
          answer: answerOf(row.read<String>('rating')),
          at: row.read<DateTime>('reviewed_at'),
          duration: Duration(milliseconds: row.read<int>('duration_ms')),
        ));
      }
      if (rows.length < _answerPage) return answers;
    }
  });

  static const _answerPage = 1000;

  /// The models the account has run, each since a time.
  Future<List<ScheduleModelRow>> scheduleModels() =>
      _read(() => _db.select(_db.scheduleModels).get());

  Future<T> _read<T>(Future<T> Function() read) async {
    if (_writing case final writing?) await writing;
    try {
      return await read();
    } on Exception catch (cause, stackTrace) {
      Error.throwWithStackTrace(StudyStorageFailure(cause), stackTrace);
    }
  }
}
