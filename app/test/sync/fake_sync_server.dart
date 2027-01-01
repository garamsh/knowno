import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart' show DataClass;
import 'package:knowno/account/account.dart';
import 'package:knowno/database/database.dart';
import 'package:knowno/study/study.dart' show mergeStudyGoals;
import 'package:knowno/sync/src/supabase_sync_server.dart'
    show classifyPostgrestError;
import 'package:knowno/sync/sync.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

/// A stored row, the account it belongs to, and its revision.
typedef _Stored<R> = ({R row, UserId owner, int revision});

/// Stands in for the Supabase tables at the network boundary, with the rules
/// the server enforces: one revision sequence stamped on every write, rows
/// kept per account, foreign keys between a user's rows that refuse a whole
/// request, and reviews that change only their rating and edit time, and only
/// to a later edit. Its watermark is the sequence's last value; set
/// [purgedBelow] and remove rows to stand in for a purge.
///
/// [account] is the session's account, whose rows a pull returns. Set
/// [failure] to fail every request with it, or [stall] to leave every request
/// unanswered. Set [maxRequestBytes] or [refuses] to refuse pushes for good.
class FakeSyncServer implements SyncServer {
  FakeSyncServer(this.account);

  UserId account;
  SyncFailure? failure;
  bool stall = false;

  /// Runs before each push request is answered, with its table's name.
  Future<void> Function(String table)? beforePush;

  /// Runs as each request arrives, and again once it is answered ([done]); it
  /// throws to lose the request or its answer, and is waited for.
  FutureOr<void> Function(String request, {required bool done})? onRequest;

  /// The horizon [horizon] returns.
  int purgedBelow = 0;

  var _revision = 0;

  /// The last revision stamped.
  int get revision => _revision;
  final decks = <String, _Stored<DeckRow>>{};
  final cards = <String, _Stored<CardRow>>{};
  final reviews = <String, _Stored<ReviewRow>>{};
  final cardMemories = <String, _Stored<CardMemoryRow>>{};

  /// The models each account has run, as `schedule_models` holds them.
  final scheduleModels = <UserId, List<ScheduleModelRow>>{};

  /// Each account's study settings, as `study_settings` holds them.
  final studySettings = <UserId, StudySettingsRow>{};

  /// Each account's picked study time, as `study_time_choices` holds it.
  final studyTimeChoices = <UserId, StudyTimeChoiceRow>{};

  /// Each account's exam, as `exams` holds it.
  final exams = <UserId, ExamRow>{};

  /// The accounts the server opened exam mode to.
  final examOpen = <UserId>{};

  /// The study goals by account and day, as `study_goals` holds them.
  final studyGoals = <String, _Stored<StudyGoalRow>>{};

  /// The last day some time zone has begun: a later one is left out, as
  /// `save_day_goals` leaves it out.
  String lastBegunDay = '9999-12-31';

  /// The largest push request the server takes, in bytes of the rows' JSON;
  /// a larger one is refused with 413, as a gateway refuses it.
  int? maxRequestBytes;

  /// The largest push request that reaches the server within the request
  /// timeout, in bytes of the rows' JSON, as over a slow connection.
  int? maxBytesInTime;

  /// The code each row the server's rules refuse is refused with, or null for
  /// one they take; a request holding a refused row changes nothing.
  String? Function(DataClass row)? refuses;

  /// Every request the server answered, by method name.
  final requests = <String>[];

  /// Every push request refused for its size or one of its rows, by table.
  final refused = <String>[];

  /// Refuses a request of [rows] as PostgREST or the gateway before it does.
  void _check(String table, List<DataClass> rows) {
    final bytes = utf8.encode(
      jsonEncode([for (final row in rows) row.toJson()]),
    );
    if (maxBytesInTime case final max? when bytes.length > max) {
      throw SyncOffline(TimeoutException('$table: ${bytes.length} bytes'));
    }
    final code = switch (maxRequestBytes) {
      final max? when bytes.length > max => '413',
      _ => rows.map((row) => refuses?.call(row)).nonNulls.firstOrNull,
    };
    if (code == null) return;
    refused.add(table);
    throw classifyPostgrestError(
      PostgrestException(message: 'refused', code: code),
    );
  }

  Future<void> _answer(String request) async {
    if (stall) await Completer<void>().future;
    if (failure case final failure?) throw failure;
    await onRequest?.call(request, done: false);
    requests.add(request);
  }

  /// Another server for the same account, holding the same rows, horizon and
  /// revision.
  FakeSyncServer copy() => FakeSyncServer(account)
    ..purgedBelow = purgedBelow
    .._revision = _revision
    ..decks.addAll(decks)
    ..cards.addAll(cards)
    ..reviews.addAll(reviews)
    ..cardMemories.addAll(cardMemories)
    ..scheduleModels.addAll(scheduleModels)
    ..studySettings.addAll(studySettings)
    ..studyGoals.addAll(studyGoals)
    ..lastBegunDay = lastBegunDay;

  @override
  Future<Horizon> horizon() async {
    await _answer('horizon');
    return (horizon: purgedBelow, watermark: _revision);
  }

  List<Pulled<R>> _pull<R>(
    Map<String, _Stored<R>> table,
    UserId owner,
    int after,
    int limit,
    R Function(R) clean,
  ) {
    final rows =
        table.values
            .where((stored) => stored.owner == owner && stored.revision > after)
            .toList()
          ..sort((a, b) => a.revision.compareTo(b.revision));
    return [
      for (final stored in rows.take(limit))
        (row: clean(stored.row), revision: stored.revision),
    ];
  }

  @override
  Future<List<Pulled<DeckRow>>> pullDecks(
    UserId owner,
    int after,
    int limit,
  ) async {
    await _answer('pullDecks');
    _own(owner);
    return _pull(
      decks,
      owner,
      after,
      limit,
      (row) => row.copyWith(dirty: false),
    );
  }

  @override
  Future<List<Pulled<CardRow>>> pullCards(
    UserId owner,
    int after,
    int limit,
  ) async {
    await _answer('pullCards');
    _own(owner);
    return _pull(
      cards,
      owner,
      after,
      limit,
      (row) => row.copyWith(dirty: false),
    );
  }

  @override
  Future<List<Pulled<ReviewRow>>> pullReviews(
    UserId owner,
    int after,
    int limit,
  ) async {
    await _answer('pullReviews');
    _own(owner);
    return _pull(
      reviews,
      owner,
      after,
      limit,
      (row) => row.copyWith(dirty: false),
    );
  }

  @override
  Future<List<ScheduleModelRow>> pullScheduleModels(UserId owner) async {
    await _answer('pullScheduleModels');
    _own(owner);
    return [...?scheduleModels[owner]];
  }

  void _own(UserId owner) {
    if (owner != account) {
      throw SyncRejected(FormatException('$owner is not the session account'));
    }
  }

  void _parent<R>(Map<String, _Stored<R>> table, String id, UserId owner) {
    if (table[id]?.owner != owner) {
      throw classifyPostgrestError(
        PostgrestException(message: 'no parent $id for $owner', code: '23503'),
      );
    }
  }

  _Stored<R> _stamp<R>(R row, UserId owner) =>
      (row: row, owner: owner, revision: ++_revision);

  @override
  Future<void> pushDecks(UserId owner, List<DeckRow> rows) async {
    await beforePush?.call('decks');
    await _answer('pushDecks');
    _own(owner);
    _check('decks', rows);
    for (final row in rows) {
      decks[row.id] = _stamp(row.copyWith(dirty: false), owner);
    }
    await onRequest?.call('pushDecks', done: true);
  }

  @override
  Future<void> pushCards(UserId owner, List<CardRow> rows) async {
    await beforePush?.call('cards');
    await _answer('pushCards');
    _own(owner);
    _check('cards', rows);
    for (final row in rows) {
      _parent(decks, row.deckId, owner);
    }
    for (final row in rows) {
      cards[row.id] = _stamp(row.copyWith(dirty: false), owner);
    }
    await onRequest?.call('pushCards', done: true);
  }

  @override
  Future<void> pushReviews(UserId owner, List<ReviewRow> rows) async {
    await beforePush?.call('reviews');
    await _answer('pushReviews');
    _own(owner);
    _check('reviews', rows);
    for (final row in rows) {
      _parent(cards, row.cardId, owner);
    }
    for (final row in rows) {
      final stored = reviews[row.id];
      if (stored == null) {
        reviews[row.id] = _stamp(row.copyWith(dirty: false), owner);
      } else if (row.updatedAt.isAfter(stored.row.updatedAt)) {
        reviews[row.id] = _stamp(
          stored.row.copyWith(rating: row.rating, updatedAt: row.updatedAt),
          owner,
        );
      }
    }
    await onRequest?.call('pushReviews', done: true);
  }

  @override
  Future<void> pushCardMemories(UserId owner, List<CardMemoryRow> rows) async {
    await beforePush?.call('card_memories');
    await _answer('pushCardMemories');
    _own(owner);
    _check('card_memories', rows);
    for (final row in rows) {
      _parent(cards, row.cardId, owner);
    }
    for (final row in rows) {
      cardMemories[row.cardId] = _stamp(row.copyWith(dirty: false), owner);
    }
    await onRequest?.call('pushCardMemories', done: true);
  }

  @override
  Future<List<Pulled<StudyGoalRow>>> pullStudyGoals(
    UserId owner,
    int after,
    int limit,
  ) async {
    await _answer('pullStudyGoals');
    _own(owner);
    return _pull(studyGoals, owner, after, limit, (row) => row);
  }

  @override
  Future<Set<String>> pushStudyGoals(
    UserId owner,
    List<StudyGoalRow> rows,
  ) async {
    await beforePush?.call('study_goals');
    await _answer('pushStudyGoals');
    _own(owner);
    _check('study_goals', rows);
    final taken = [
      for (final row in rows)
        if (row.day.compareTo(lastBegunDay) <= 0) row.copyWith(dirty: false),
    ];
    for (final row in taken) {
      final key = '$owner ${row.day}';
      final stored = studyGoals[key]?.row;
      final merged = stored == null ? row : mergeStudyGoals(stored, row);
      if (merged != stored) studyGoals[key] = _stamp(merged, owner);
    }
    await onRequest?.call('pushStudyGoals', done: true);
    return {for (final row in taken) row.day};
  }

  @override
  Future<StudySettingsRow?> pullStudySettings(UserId owner) async {
    await _answer('pullStudySettings');
    return studySettings[owner];
  }

  @override
  Future<void> pushStudySettings(UserId owner, StudySettingsRow row) async {
    await beforePush?.call('study_settings');
    await _answer('pushStudySettings');
    _own(owner);
    _check('study_settings', [row]);
    final stored = studySettings[owner];
    if (stored == null || row.updatedAt.isAfter(stored.updatedAt)) {
      studySettings[owner] = row.copyWith(dirty: false);
    }
    await onRequest?.call('pushStudySettings', done: true);
  }

  @override
  Future<StudyTimeChoiceRow?> pullStudyTimeChoice(UserId owner) async {
    await _answer('pullStudyTimeChoice');
    return studyTimeChoices[owner];
  }

  @override
  Future<void> pushStudyTimeChoice(UserId owner, StudyTimeChoiceRow row) async {
    await beforePush?.call('study_time_choices');
    await _answer('pushStudyTimeChoice');
    _own(owner);
    _check('study_time_choices', [row]);
    final stored = studyTimeChoices[owner];
    if (stored == null || row.updatedAt.isAfter(stored.updatedAt)) {
      studyTimeChoices[owner] = row.copyWith(dirty: false);
    }
    await onRequest?.call('pushStudyTimeChoice', done: true);
  }

  @override
  Future<bool> examModeOpen(UserId owner) async {
    await _answer('examModeOpen');
    return examOpen.contains(owner);
  }

  @override
  Future<ExamRow?> pullExam(UserId owner) async {
    await _answer('pullExam');
    return exams[owner];
  }

  @override
  Future<void> pushExam(UserId owner, ExamRow row) async {
    await beforePush?.call('exams');
    await _answer('pushExam');
    _own(owner);
    _check('exams', [row]);
    final stored = exams[owner];
    if (stored == null || row.updatedAt.isAfter(stored.updatedAt)) {
      exams[owner] = row.copyWith(dirty: false);
    }
    await onRequest?.call('pushExam', done: true);
  }
}
