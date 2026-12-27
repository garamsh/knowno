import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/account/account.dart';
import 'package:knowno/database/database.dart';
import 'package:knowno/deck/deck.dart';
import 'package:knowno/study/study.dart';
import 'package:knowno/sync/sync.dart';

import 'device.dart';
import 'fake_sync_server.dart';
import 'kill.dart';

const _ada = UserId('00000000-0000-4000-8000-00000000000a');

final _epoch = DateTime.utc(1970);
final _held = ScheduleModelRow(since: _epoch, model: 6);

/// The answers of the tests' cards: each a day after the time it was due or
/// ahead of it, some missed.
const _answers = {
  'un': ['good', 'good', 'good'],
  'deux': ['again', 'good', 'again', 'good'],
  'trois': ['good', 'again'],
};

void main() {
  late Scheduler scheduler;
  late FakeSyncServer server;
  late Device phone;

  setUpAll(() async => scheduler = await Scheduler.load());

  setUp(() {
    server = FakeSyncServer(_ada);
    phone = Device('phone', server, scheduler);
    addTearDown(phone.close);
  });

  /// Adds the cards of [_answers] to [device] and gives each its answers.
  Future<List<CardId>> study(Device device) async {
    final deck = await device.deck.createDeck('French');
    final cards = <CardId>[];
    for (final MapEntry(key: front, value: ratings) in _answers.entries) {
      final card = ((await device.deck.addCard(
        deck.id,
        front: [TextContent(front)],
        back: [TextContent('$front back')],
      )) as CardSaved).card.id;
      cards.add(card);
      for (final (index, rating) in ratings.indexed) {
        device.now = device.now.add(Duration(days: 1 + 2 * index, minutes: 7));
        await device.answer(card, rating, fuzz: 0.3 + index / 10);
      }
    }
    return cards;
  }

  Future<List<CardMemoryRow>> memoriesOf(AppDatabase db) => (db.select(
    db.cardMemories,
  )..orderBy([(row) => OrderingTerm.asc(row.cardId)])).get();

  Future<List<String>> reviewsOf(AppDatabase db) async => [
    for (final row in await (db.select(
      db.reviews,
    )..orderBy([(row) => OrderingTerm.asc(row.id)])).get())
      row.toJsonString(),
  ];

  Map<String, DateTime> dues(List<CardMemoryRow> memories) => {
    for (final row in memories) row.cardId: row.due,
  };

  Map<String, List<Object?>> parts(List<CardMemoryRow> memories) => {
    for (final row in memories)
      row.cardId: [
        row.model,
        row.stability,
        row.stabilityFast,
        row.difficulty,
        row.due,
      ],
  };

  void expectOnServer(List<CardMemoryRow> memories) => expect(
    {
      for (final MapEntry(:key, :value) in server.cardMemories.entries)
        key: value.row,
    },
    {for (final row in memories) row.cardId: row.copyWith(dirty: false)},
  );

  test(
    'a change of model computes every memory again, pushes it, and moves '
    'no due time and no review; a change back gives the first ones',
    () async {
      server.scheduleModels[_ada] = [_held];
      await phone.sync(_ada);
      await study(phone);
      await phone.sync(_ada);
      final before = await memoriesOf(phone.db);
      final reviews = await reviewsOf(phone.db);
      final pushedReviews = {...server.reviews};
      expect(before, hasLength(_answers.length));
      expect({for (final row in before) row.model}, {6});

      final on = phone.now.add(const Duration(minutes: 1));
      server.scheduleModels[_ada] = [
        _held,
        ScheduleModelRow(since: on, model: 7),
      ];
      await phone.sync(_ada);

      final seven = await memoriesOf(phone.db);
      expect({for (final row in seven) row.model}, {7});
      expect(dues(seven), dues(before));
      expect(await reviewsOf(phone.db), reviews);
      expect(server.reviews, pushedReviews);
      expectOnServer(seven);

      server.scheduleModels[_ada] = [
        _held,
        ScheduleModelRow(since: on, model: 7),
        ScheduleModelRow(since: on.add(const Duration(minutes: 1)), model: 6),
      ];
      await phone.sync(_ada);

      final back = await memoriesOf(phone.db);
      expect(parts(back), parts(before));
      expect(await reviewsOf(phone.db), reviews);
      expectOnServer(back);
    },
  );

  test('a run that changes nothing writes and pushes nothing', () async {
    server.scheduleModels[_ada] = [_held];
    await study(phone);
    await phone.sync(_ada);
    final memories = await memoriesOf(phone.db);
    server.requests.clear();
    phone.now = phone.now.add(const Duration(days: 1));

    await phone.sync(_ada);

    expect(server.requests.where((r) => r.startsWith('push')), isEmpty);
    expect(await memoriesOf(phone.db), memories);
  });

  test('a memory computed for fewer reviews, one missing and one left '
      'without a review are put right by the next run', () async {
    final [fewer, missing, bare] = await study(phone);
    await phone.sync(_ada);
    // Takes the cursors past the reviews just pushed, so none is pulled again.
    await phone.sync(_ada);
    final right = await memoriesOf(phone.db);
    final db = phone.db;
    await (db.update(
      db.cardMemories,
    )..where((row) => row.cardId.equals(fewer.value))).write(
      const CardMemoriesCompanion(stability: Value(99), reviewCount: Value(1)),
    );
    await (db.delete(
      db.cardMemories,
    )..where((row) => row.cardId.equals(missing.value))).go();
    await (db.delete(
      db.reviews,
    )..where((row) => row.cardId.equals(bare.value))).go();
    // Control: the memories are wrong before the run.
    expect(parts(await memoriesOf(db)), isNot(parts(right)));

    await phone.sync(_ada);

    expect(
      parts(await memoriesOf(db)),
      parts([
        for (final row in right)
          if (row.cardId != bare.value) row,
      ]),
    );
  });

  test('a change of model cut short at any statement is finished by the next '
      'run', () async {
    server.scheduleModels[_ada] = [_held];
    await phone.sync(_ada);
    await study(phone);
    await phone.sync(_ada);
    server.scheduleModels[_ada] = [
      _held,
      ScheduleModelRow(
        since: phone.now.add(const Duration(minutes: 1)),
        model: 7,
      ),
    ];
    final files = Directory.systemTemp.createTempSync('card_memories');
    addTearDown(() => files.deleteSync(recursive: true));
    final start = File('${files.path}/start.sqlite');
    await phone.db.customStatement('VACUUM INTO ?', [start.path]);
    final started = server;

    /// Runs the saved device until [kill] ends it, then once more.
    Future<Map<String, List<Object?>>> run(Kill kill) async {
      final file = start.copySync('${files.path}/phone.sqlite');
      server = started.copy();
      Device open(QueryExecutor executor) => Device(
        'phone',
        server,
        scheduler,
        pageSize: 2,
        db: AppDatabase(executor),
      )..now = DateTime.utc(2027, 2);
      final ended = open(openFile(file).interceptWith(kill));
      try {
        await ended.sync(_ada);
      } on SyncFailure {
        // The interruption under test.
      }
      await ended.close();
      final next = open(openFile(file));
      await next.sync(_ada);
      final memories = await memoriesOf(next.db);
      expectOnServer(memories);
      await next.close();
      return parts(memories);
    }

    final whole = Kill(1 << 30);
    final expected = await run(whole);
    expect({for (final row in expected.values) row.first}, {7});
    expect(whole.ran, greaterThan(20));
    for (var at = 0; at < whole.ran; at++) {
      expect(await run(Kill(at)), expected, reason: 'ended at statement $at');
    }
  });

  test('an answer an earlier build pushed without a memory leaves every '
      'device as an account that studied on this build alone', () async {
    // The earlier build pulls and pushes everything but memories, and
    // schedules its own answers with FSRS-6.
    server.scheduleModels[_ada] = const [];
    final cards = await study(phone);
    await phone.sync(_ada);
    final tablet = Device('tablet', server, scheduler);
    addTearDown(tablet.close);
    await tablet.sync(_ada);
    final at = phone.now.add(const Duration(days: 9));
    await server.pushReviews(_ada, [
      for (final (index, card) in cards.indexed)
        ReviewRow(
          id: 'old $index',
          cardId: card.value,
          rating: index.isEven ? 'good' : 'again',
          reviewedAt: at,
          durationMs: 900,
          fuzzFactor: 0.6,
          updatedAt: at,
          dirty: false,
        ),
    ]);

    await phone.sync(_ada);
    await tablet.sync(_ada);

    // The control account gave the same answers on this build.
    final control = Device('control', FakeSyncServer(_ada), scheduler);
    addTearDown(control.close);
    for (final deck in await phone.db.select(phone.db.decks).get()) {
      await control.db
          .into(control.db.decks)
          .insert(deck.copyWith(dirty: true));
    }
    for (final card in await phone.db.select(phone.db.cards).get()) {
      await control.db
          .into(control.db.cards)
          .insert(card.copyWith(dirty: true));
    }
    for (final review in await phone.db.select(phone.db.reviews).get()) {
      await control.db
          .into(control.db.reviews)
          .insert(review.copyWith(dirty: true));
    }
    await control.sync(_ada);
    final expected = parts(await memoriesOf(control.db));
    expect(expected, hasLength(cards.length));
    expect(parts(await memoriesOf(phone.db)), expected);
    expect(parts(await memoriesOf(tablet.db)), expected);
    expectOnServer(await memoriesOf(tablet.db));
  });
}
