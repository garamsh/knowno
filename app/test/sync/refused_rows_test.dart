import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show DataClass, TableUpdateQuery;
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/account/account.dart';
import 'package:knowno/database/database.dart';
import 'package:knowno/deck/deck.dart' hide DeckRow;
import 'package:knowno/media/media.dart';
import 'package:knowno/study/study.dart';
import 'package:knowno/sync/sync.dart';

import '../account/fake_account_service.dart';
import '../drift/app_database/generated/schema.dart';
import '../drift/app_database/generated/schema_v14.dart' as v14;
import '../media/fakes.dart';
import 'device.dart';
import 'fake_sync_server.dart';
import '../study/study_storage.dart';

const _ada = UserId('00000000-0000-4000-8000-00000000000a');

List<Content> _text(String text) => [TextContent(text)];

/// Refuses, as a check constraint does, each row [matches] accepts.
String? Function(DataClass) _check(bool Function(DataClass row) matches) =>
    (row) => matches(row) ? '23514' : null;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Scheduler scheduler;
  late FakeSyncServer server;
  late FakeMediaServer media;
  late FakeAccountService account;
  late Device device;
  late SyncController controller;

  setUpAll(() async => scheduler = await Scheduler.load());

  /// Puts [on], or a new device, behind a controller that runs when a test
  /// asks, or [editDelay] after an edit.
  void compose({
    Device? on,
    int pageSize = 500,
    Duration editDelay = const Duration(hours: 1),
    Duration refusedRetry = const Duration(hours: 1),
  }) {
    device =
        on ??
        Device(
          'device',
          server,
          scheduler,
          mediaServer: media,
          pageSize: pageSize,
        );
    controller = SyncController(
      account: account,
      synchronizer: device.synchronizer,
      store: device.store,
      media: device.media,
      edits: device.db.tableUpdates(
        TableUpdateQuery.onAllTables([
          device.db.decks,
          device.db.cards,
          device.db.reviews,
          device.db.cardMemories,
          device.db.studySettings,
          device.db.mediaUploads,
        ]),
      ),
      editDelay: editDelay,
      firstRetry: const Duration(hours: 1),
      refusedRetry: refusedRetry,
    );
    addTearDown(() async {
      controller.dispose();
      await device.close();
    });
  }

  setUp(() async {
    server = FakeSyncServer(_ada);
    media = FakeMediaServer();
    account = FakeAccountService()..userId = _ada;
    await account.signInWithGoogle();
  });

  Future<Card> addCard(Deck deck, String front) async {
    final saved = await device.deck.addCard(
      deck.id,
      front: _text(front),
      back: _text('$front back'),
      allowDuplicate: true,
    );
    return (saved as CardSaved).card;
  }

  bool holds(DataClass row, String text) =>
      row is CardRow && row.front.contains(text);

  test(
    'a batch refused for its size is sent again in parts the server takes',
    () async {
      compose();
      final deck = await device.deck.createDeck('French');
      for (var i = 0; i < 40; i++) {
        await addCard(deck, '$i ${'x' * 200}');
      }
      server.maxRequestBytes = 4000;

      await controller.sync();

      expect(server.refused, contains('cards'));
      expect(server.cards, hasLength(40));
      expect(controller.status.value, isA<Synced>());
      expect(await device.store.hasUnsynced(), isFalse);
    },
  );

  test('a queue too large to send in time as one request goes up in smaller ones, a card over the bound alone', () async {
    compose();
    final deck = await device.deck.createDeck('French');
    for (var i = 0; i < 300; i++) {
      await addCard(deck, i == 150 ? '큰' * 20000 : '$i ${'가' * 500}');
    }
    // Room for the one large card, and for no request of every card.
    server.maxBytesInTime = 200000;

    await controller.sync();

    expect(server.cards, hasLength(300));
    expect(
      server.requests.where((request) => request == 'pushCards').length,
      lessThan(20),
    );
    expect(controller.status.value, isA<Synced>());
  });

  test('small rows go up in requests of the page size', () async {
    compose(pageSize: 4);
    final deck = await device.deck.createDeck('French');
    for (var i = 0; i < 10; i++) {
      await addCard(deck, 'card $i');
    }

    await controller.sync();

    expect(server.cards, hasLength(10));
    expect(
      server.requests.where((request) => request == 'pushCards'),
      hasLength(3),
    );
  });

  test('a card too large on its own stays on the device, and everything else reaches the server', () async {
    compose(pageSize: 4);
    final deck = await device.deck.createDeck('French');
    final cards = [
      for (var i = 0; i < 10; i++)
        await addCard(deck, i == 1 ? 'x' * 5000 : 'card $i'),
    ];
    await device.answer(cards[1].id, 'good');
    await device.answer(cards[9].id, 'good');
    await storeDailyMinutes(device.db, 30, at: device.now);
    final photo = await device.media.addImage(preparedImage(1));
    server.maxRequestBytes = 4000;

    await controller.sync();

    expect(server.cards.keys.toSet(), {
      for (final card in cards)
        if (card != cards[1]) card.id.value,
    });
    expect(server.reviews.values.map((stored) => stored.row.cardId), [
      cards[9].id.value,
    ]);
    expect(server.cardMemories.keys, [cards[9].id.value]);
    expect(server.studySettings[_ada]?.dailyMinutes, 30);
    expect(media.files.keys, [photo]);
    expect(controller.status.value, isNot(isA<Synced>()));
    expect(await controller.push(), isFalse);
    // The refused card and its review are still on the device, unsynced.
    expect(
      [for (final row in await device.store.unsyncedCards()) row.id],
      [cards[1].id.value],
    );
    expect(await device.store.unsyncedReviews(), hasLength(1));
  });

  test('a photo the server refuses keeps the status from saying synced, and the others are uploaded', () async {
    compose();
    final large = await device.media.addImage(preparedWholeImage(400, 400));
    final small = await device.media.addImage(preparedImage(1));
    media.maxFileBytes = 1000;

    await controller.sync();

    expect(media.files.keys, [small]);
    expect(controller.status.value, isNot(isA<Synced>()));
    expect(await controller.push(), isFalse);
    // Control: once the server takes the file, the same queue is synced.
    media.maxFileBytes = null;
    await controller.retry();
    expect(media.files.keys, containsAll([small, large]));
    expect(controller.status.value, isA<Synced>());
  });

  test(
    'a queue v1.0.3 left stuck, its schema included, drains and loses nothing',
    () async {
      const at = '2026-11-20T00:00:00.000Z';
      final verifier = SchemaVerifier(GeneratedHelper());
      final schema = await verifier.schemaAt(14);
      final old = v14.DatabaseAtV14(schema.newConnection());
      await old.batch((batch) {
        batch.insert(
          old.decks,
          const v14.DecksData(
            id: 'deck',
            name: 'French',
            visibility: 'private',
            createdAt: at,
            updatedAt: at,
            dirty: 1,
          ),
        );
        for (var i = 0; i < 600; i++) {
          batch.insert(
            old.cards,
            v14.CardsData(
              id: 'card$i',
              deckId: 'deck',
              front: jsonEncode([
                {'type': 'text', 'text': '$i ${'x' * (i == 7 ? 90000 : 200)}'},
              ]),
              back: '[]',
              cardKey: '$i',
              source: 'manual',
              createdAt: at,
              updatedAt: at,
              dirty: 1,
            ),
          );
          batch.insert(
            old.reviews,
            v14.ReviewsData(
              id: 'review$i',
              cardId: 'card$i',
              rating: 'good',
              reviewedAt: at,
              durationMs: 1000,
              fuzzFactor: 0.5,
              updatedAt: at,
              dirty: 1,
            ),
          );
        }
        batch.insert(
          old.syncState,
          v14.SyncStateData(
            id: 0,
            owner: _ada.value,
            decksRevision: 0,
            cardsRevision: 0,
            reviewsRevision: 0,
            cardStatesRevision: 0,
          ),
        );
        batch.insert(
          old.mediaUploads,
          const v14.MediaUploadsData(
            id: 'photo',
            kind: 'image',
            mimeType: 'image/jpeg',
            byteSize: 3,
            sha256: 'digest',
            createdAt: at,
          ),
        );
      });
      await old.close();
      compose(
        on: Device(
          'upgraded',
          server,
          scheduler,
          mediaServer: media,
          db: AppDatabase(schema.newConnection()),
        ),
      );
      await File('${device.mediaDirectory.path}/photo').writeAsBytes([1, 2, 3]);
      server.maxRequestBytes = 80000;

      await controller.sync();

      expect(server.decks.keys, ['deck']);
      expect(server.cards, hasLength(599));
      expect(server.reviews, hasLength(599));
      expect(media.files.keys, [const MediaId('photo')]);
      expect(
        [for (final row in await device.store.unsyncedCards()) row.id],
        ['card7'],
      );
      expect(controller.status.value, isNot(isA<Synced>()));
      // Every row of the old queue is still on the device.
      expect(await device.db.select(device.db.cards).get(), hasLength(600));
      expect(await device.db.select(device.db.reviews).get(), hasLength(600));
    },
  );

  test('a deck the server refuses keeps its cards and their reviews on the device, holds back nothing else, and takes them along once it is edited', () async {
    compose();
    final refused = await device.deck.createDeck('refused');
    final taken = await device.deck.createDeck('taken');
    final waiting = [
      for (var i = 0; i < 5; i++) await addCard(refused, 'waiting $i'),
    ];
    final free = await addCard(taken, 'free');
    for (final card in [...waiting, free]) {
      await device.answer(card.id, 'good');
    }
    server.refuses = _check((row) => row is DeckRow && row.name == 'refused');

    await controller.sync();

    expect(server.decks.keys, [taken.id.value]);
    expect(server.cards.keys, [free.id.value]);
    expect(server.reviews, hasLength(1));
    expect(server.cardMemories.keys, [free.id.value]);
    expect(controller.status.value, isA<SyncIncomplete>());
    expect(await device.db.select(device.db.cards).get(), hasLength(6));
    expect(await device.db.select(device.db.reviews).get(), hasLength(6));

    // While the deck is refused, no later run sends it or its rows.
    server.refused.clear();
    server.requests.clear();
    await controller.sync();
    expect(
      server.requests.where((request) => request.startsWith('push')),
      isEmpty,
    );

    device.now = device.now.add(const Duration(minutes: 1));
    await device.deck.renameDeck(refused.id, 'renamed');
    await controller.sync();
    expect(server.decks, hasLength(2));
    expect(server.cards, hasLength(6));
    expect(server.reviews, hasLength(6));
    expect(server.cardMemories, hasLength(6));
    expect(controller.status.value, isA<Synced>());
  });

  test('a refused row is sent again when it is edited or its time has come, and not by the runs between', () async {
    compose(refusedRetry: const Duration(milliseconds: 300));
    final deck = await device.deck.createDeck('French');
    final bad = await addCard(deck, 'bad');
    server.refuses = _check((row) => holds(row, 'bad'));
    await controller.sync();
    expect(server.refused, ['cards']);

    await addCard(deck, 'good');
    await controller.sync();
    await controller.sync();
    expect(server.cards, hasLength(1));
    expect(server.refused, ['cards'], reason: 'the runs between left it out');

    device.now = device.now.add(const Duration(minutes: 1));
    await device.deck.editCard(
      bad,
      front: _text('still bad'),
      back: _text('back'),
      allowDuplicate: true,
    );
    await controller.sync();
    expect(server.refused, ['cards', 'cards'], reason: 'the edit is tried');

    // The server takes it now, and no edit says so.
    server.refuses = null;
    final synced = Completer<void>();
    controller.status.addListener(() {
      if (controller.status.value is Synced && !synced.isCompleted) {
        synced.complete();
      }
    });
    await synced.future;
    expect(server.cards, hasLength(2));
  });

  test('a refused row starts no run after run, with study settings the server holds', () async {
    compose(editDelay: const Duration(milliseconds: 10));
    final deck = await device.deck.createDeck('French');
    await addCard(deck, 'bad');
    await storeDailyMinutes(device.db, 30, at: device.now);
    server.refuses = _check((row) => holds(row, 'bad'));
    controller.start();
    await controller.sync();
    // The run the push's own writes start, and the time for one more.
    await Future<void>.delayed(const Duration(milliseconds: 200));
    server.requests.clear();

    await Future<void>.delayed(const Duration(milliseconds: 300));

    expect(server.requests, isEmpty);
    expect(controller.status.value, isA<SyncIncomplete>());
    // Control: an edit still starts a run.
    await device.deck.createDeck('German');
    while (server.decks.length < 2) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    // The run has pushed but not ended, and still reads the database the
    // teardown closes: this completes once no run is left.
    await controller.sync();
  });

  for (final (name, code) in [
    ('a server error', '503'),
    ('too many requests', '429'),
    ('an ended session', '401'),
  ]) {
    test(
      '$name during a push is no refusal: the run stops, and the next sends every row',
      () async {
        compose();
        final deck = await device.deck.createDeck('French');
        await addCard(deck, 'chat');
        await addCard(deck, 'chien');
        server.refuses = (row) => row is CardRow ? code : null;

        await controller.sync();

        expect(controller.status.value, isA<SyncInterrupted>());
        expect(server.refused, ['cards'], reason: 'the batch is not split');

        server.refuses = null;
        await controller.sync();
        expect(server.cards, hasLength(2));
        expect(controller.status.value, isA<Synced>());
      },
    );
  }

  test('a refusal of every row is found in few requests, and one of every other row in this many leaves none of the rest behind', () async {
    compose();
    final deck = await device.deck.createDeck('French');
    await controller.sync();
    for (var i = 0; i < 400; i++) {
      await addCard(deck, i.isEven ? 'even' : 'odd');
    }
    server.refuses = _check((row) => row is CardRow);

    await controller.sync();

    expect(server.cards, isEmpty);
    expect(server.refused.length, lessThan(100));

    server.refuses = _check((row) => holds(row, 'odd'));
    await controller.retry();
    expect(server.cards, hasLength(200));
    expect(await device.store.unsyncedCards(), hasLength(200));
  });

  test('rows set aside unsplit after many refusals go up in the same run once the server takes one', () async {
    compose();
    final deck = await device.deck.createDeck('French');
    for (var i = 0; i < 400; i++) {
      await addCard(deck, 'card $i');
    }
    final first = {
      for (final row in (await device.store.unsyncedCards()).take(60)) row.id,
    };
    server.refuses = _check((row) => row is CardRow && first.contains(row.id));

    await controller.sync();

    expect({
      for (final row in await device.store.unsyncedCards()) row.id,
    }, first);
    expect(server.cards, hasLength(340));
  });

  test(
    'a pull leaves a refused change as it is on the device, a rebuild included',
    () async {
      compose();
      final deck = await device.deck.createDeck('French');
      final card = await addCard(deck, 'chat');
      await controller.sync();
      device.now = device.now.add(const Duration(minutes: 1));
      await device.deck.editCard(
        card,
        front: _text('chat, edited'),
        back: _text('back'),
        allowDuplicate: true,
      );
      final added = await addCard(deck, 'added');
      server.refuses = _check((row) => row is CardRow);
      await controller.sync();
      final before = await device.store.unsyncedCards();
      expect(before, hasLength(2));

      // Another device pushes the older card again, and the horizon passes the
      // device's cursors.
      final older = server.cards[card.id.value]!.row;
      server.refuses = null;
      await server.pushCards(_ada, [older]);
      server.refuses = _check((row) => row is CardRow);
      server.purgedBelow = server.revision;
      await controller.sync();

      expect(await device.store.unsyncedCards(), unorderedEquals(before));
      expect(before.map((row) => row.id), contains(added.id.value));
      // Control: the pull did run over the card's server copy.
      expect(
        (await device.store.cursors()).cardsRevision,
        greaterThanOrEqualTo(server.revision),
      );
    },
  );
}
