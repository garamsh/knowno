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

void main() {
  late Scheduler scheduler;
  late Directory files;
  setUpAll(() async => scheduler = await Scheduler.load());
  setUp(() => files = Directory.systemTemp.createTempSync('interrupted_run'));
  tearDown(() => files.deleteSync(recursive: true));

  final later = DateTime.utc(2027, 2);

  /// The device `phone` with changes of its own not yet pushed, saved in a
  /// file, and the server with the changes another device made since phone's
  /// last run, deletions included. With [purged] the server no longer holds
  /// the deleted rows, and its horizon is above phone's cursors.
  Future<(File, FakeSyncServer)> prepare({required bool purged}) async {
    final server = FakeSyncServer(_ada);
    final tablet = Device('tablet', server, scheduler);
    final phone = Device('phone', server, scheduler);
    addTearDown(tablet.close);
    addTearDown(phone.close);
    Future<Card> add(Device device, Deck deck, String front) async {
      device.now = device.now.add(const Duration(seconds: 1));
      final saved = await device.deck.addCard(
        deck.id,
        front: [TextContent(front)],
        back: [TextContent('$front back')],
      );
      return (saved as CardSaved).card;
    }

    final french = await tablet.deck.createDeck('French');
    final gone = await tablet.deck.createDeck('Gone');
    final cards = [
      for (final front in ['un', 'deux', 'trois', 'quatre'])
        await add(tablet, french, front),
    ];
    final goneCard = await add(tablet, gone, 'parti');
    await tablet.answer(cards[0].id, 'good');
    await tablet.answer(goneCard.id, 'good');
    await tablet.sync(_ada);
    await phone.sync(_ada);
    // Takes phone's cursors to the server's last revision.
    await phone.sync(_ada);

    tablet.now = tablet.now.add(const Duration(days: 2));
    phone.now = tablet.now.add(const Duration(hours: 1));
    for (final card in cards.take(3)) {
      await phone.answer(card.id, 'again', fuzz: 0.2);
    }
    await phone.deck.renameDeck(french.id, 'Français');
    await add(phone, french, 'cinq');

    for (final card in cards) {
      await tablet.answer(card.id, 'good', fuzz: 0.7);
      tablet.now = tablet.now.add(const Duration(minutes: 1));
      await tablet.answer(card.id, 'again', fuzz: 0.4);
    }
    final spanish = await tablet.deck.createDeck('Spanish');
    for (final front in ['uno', 'dos', 'tres']) {
      await tablet.answer((await add(tablet, spanish, front)).id, 'good');
    }
    await tablet.deck.deleteDeck(gone.id);
    await tablet.sync(_ada);
    if (purged) {
      server.decks.remove(gone.id.value);
      server.cards.remove(goneCard.id.value);
      server.reviews.removeWhere(
        (_, stored) => stored.row.cardId == goneCard.id.value,
      );
      server.cardMemories.remove(goneCard.id.value);
      server.purgedBelow = server.revision;
    }
    // Enough rows above the horizon to fill a page of each table.
    for (final name in ['Italian', 'German', 'Greek']) {
      final deck = await tablet.deck.createDeck(name);
      await tablet.answer((await add(tablet, deck, name)).id, 'good');
    }
    await tablet.sync(_ada);
    final file = File('${files.path}/start.sqlite');
    await phone.db.customStatement('VACUUM INTO ?', [file.path]);
    return (file, server);
  }

  /// Every synced row [db] and [server] hold, but the revisions and cursors.
  Future<Map<String, List<String>>> rowsOf(
    AppDatabase db,
    FakeSyncServer server,
  ) async {
    List<String> sorted(Iterable<DataClass> rows) =>
        [for (final row in rows) row.toJsonString()]..sort();
    return {
      'decks': sorted(await db.select(db.decks).get()),
      'cards': sorted(await db.select(db.cards).get()),
      'reviews': sorted(await db.select(db.reviews).get()),
      'card memories': sorted(await db.select(db.cardMemories).get()),
      "server's decks": sorted(server.decks.values.map((s) => s.row)),
      "server's cards": sorted(server.cards.values.map((s) => s.row)),
      "server's reviews": sorted(server.reviews.values.map((s) => s.row)),
      "server's card memories": sorted(
        server.cardMemories.values.map((s) => s.row),
      ),
    };
  }

  /// Runs phone from [start] until [kill] ends it or [server] fails it, then
  /// twice more undisturbed, and returns what it and the server then hold.
  Future<Map<String, List<String>>> resume(
    File start,
    FakeSyncServer server, {
    Kill? kill,
  }) async {
    final file = start.copySync('${files.path}/phone.sqlite');
    Device open([Kill? kill]) {
      final native = openFile(file);
      return Device(
        'phone',
        server,
        scheduler,
        pageSize: 2,
        db: AppDatabase(kill == null ? native : native.interceptWith(kill)),
      )..now = later;
    }

    final interrupted = open(kill);
    try {
      await interrupted.sync(_ada);
    } on SyncFailure {
      // The interruption under test.
    }
    await interrupted.close();
    server.onRequest = null;
    final phone = open();
    await phone.sync(_ada);
    await phone.sync(_ada);
    final rows = await rowsOf(phone.db, server);
    // Every card's state is the one its reviews fold to.
    for (final state in await phone.db.select(phone.db.cardMemories).get()) {
      final folded = await phone.foldOf(CardId(state.cardId));
      if (folded?.stability != state.stability ||
          folded?.due.isAtSameMomentAs(state.due) != true) {
        rows['stale states'] = [...?rows['stale states'], state.cardId];
      }
    }
    await phone.close();
    return rows;
  }

  for (final purged in [false, true]) {
    group(purged ? 'a rebuild' : 'a pull of what is new', () {
      test('that fails at any request ends as one that never failed', () async {
        final (start, server) = await prepare(purged: purged);
        final whole = server.copy();
        final expected = await resume(start, whole);
        expect(expected['stale states'], isNull);
        expect(
          expected["server's reviews"],
          // The three the phone had not sent.
          hasLength(server.reviews.length + 3),
          reason: 'no answer of either device is missing',
        );
        expect(
          expected['decks'],
          purged ? hasLength(5) : hasLength(6),
          reason: 'a purged deck goes; a tombstone stays',
        );
        final differing = <String>[];
        for (var at = 0; at < whole.requests.length; at++) {
          for (final answered in [false, true]) {
            final failing = server.copy();
            var left = at;
            String? failed;
            failing.onRequest = (request, {required done}) {
              if (done != answered || (failed == null && left-- > 0)) return;
              failed ??= request;
              throw const SyncOffline('cut');
            };
            final rows = await resume(start, failing);
            if (failed == null) continue;
            if ('$rows' != '$expected') {
              differing.add(
                '${answered ? 'after' : 'before'} $failed #$at: '
                '${rows.keys.where((k) => '${rows[k]}' != '${expected[k]}')}',
              );
            }
          }
        }
        expect(differing, isEmpty);
      });

      test('that the app ends in at any statement ends as one that never '
          'ended', () async {
        final (start, server) = await prepare(purged: purged);
        final count = Kill(1 << 30);
        final expected = await resume(start, server.copy(), kill: count);
        expect(count.ran, greaterThan(100));
        final differing = <String>[];
        for (var at = 0; at < count.ran; at++) {
          final rows = await resume(start, server.copy(), kill: Kill(at));
          if ('$rows' != '$expected') {
            differing.add(
              '#$at: '
              '${rows.keys.where((k) => '${rows[k]}' != '${expected[k]}')}',
            );
          }
        }
        expect(differing, isEmpty);
      });
    });
  }
}
