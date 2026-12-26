import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show DataClass, TableUpdateQuery;
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/account/account.dart';
import 'package:knowno/database/database.dart';
import 'package:knowno/deck/deck.dart';
import 'package:knowno/media/media.dart';
import 'package:knowno/study/study.dart';
import 'package:knowno/sync/sync.dart';

import '../account/fake_account_service.dart';
import '../drift/app_database/generated/schema.dart';
import '../drift/app_database/generated/schema_v14.dart' as v14;
import '../media/fakes.dart';
import 'device.dart';
import 'fake_sync_server.dart';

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
          device.db.cardStates,
          device.db.studySettings,
          device.db.mediaUploads,
        ]),
      ),
      editDelay: editDelay,
      firstRetry: const Duration(hours: 1),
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

  test('a card too large on its own stays on the device, and everything else reaches the server', () async {
    compose(pageSize: 4);
    final deck = await device.deck.createDeck('French');
    final cards = [
      for (var i = 0; i < 10; i++)
        await addCard(deck, i == 1 ? 'x' * 5000 : 'card $i'),
    ];
    await device.answer(cards[1].id, 'good');
    await device.answer(cards[9].id, 'good');
    await device.study.setDailyMinutes(30, at: device.now);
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
    expect(server.cardStates.keys, [cards[9].id.value]);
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
}
