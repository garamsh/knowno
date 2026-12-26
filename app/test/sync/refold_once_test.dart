import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/account/account.dart';
import 'package:knowno/database/database.dart';
import 'package:knowno/deck/deck.dart';
import 'package:knowno/study/study.dart';
import 'package:knowno/sync/sync.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'device.dart';
import 'fake_sync_server.dart';
import 'kill.dart';

const _ada = UserId('00000000-0000-4000-8000-00000000000a');
const _grace = UserId('00000000-0000-4000-8000-00000000000b');

/// The engine of another platform, whose last digits differ.
class _OtherPlatform implements Scheduler {
  const _OtherPlatform(this._engine);

  final Scheduler _engine;

  @override
  Future<CardState?> fold(List<ReviewRow> reviews) async =>
      switch (await _engine.fold(reviews)) {
        null => null,
        final state => CardState(
          stability: state.stability * (1 + 1e-14),
          difficulty: state.difficulty * (1 - 1e-14),
          lastReview: state.lastReview,
          due: state.due,
        ),
      };

  @override
  Never noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

void main() {
  late Scheduler scheduler;
  late FakeSyncServer server;
  late RefoldedAccounts refolded;

  /// The device an earlier build left behind: it does not refold yet.
  late Device old;

  setUpAll(() async => scheduler = await Scheduler.load());

  Future<RefoldedAccounts> freshRecord() async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    return RefoldedAccounts(
      await SharedPreferencesWithCache.create(
        cacheOptions: const SharedPreferencesWithCacheOptions(
          allowList: syncStorageKeys,
        ),
      ),
    );
  }

  setUp(() async {
    server = FakeSyncServer(_ada);
    refolded = await freshRecord();
    old = Device('old', server, scheduler);
    addTearDown(old.close);
  });

  /// [old]'s database under this build.
  Device updated({int pageSize = 500, RefoldedAccounts? record}) {
    final device = Device(
      'updated',
      server,
      scheduler,
      pageSize: pageSize,
      db: old.db,
      refolded: record ?? refolded,
    )..now = DateTime.utc(2027, 2);
    addTearDown(() => deleteDirectory(device.mediaDirectory));
    return device;
  }

  /// A synced card answered twice; with [lost] its state, on the device and
  /// the server, is without the second answer.
  Future<CardId> answered(Deck deck, String front, {bool lost = false}) async {
    old.now = old.now.add(const Duration(minutes: 1));
    final card = ((await old.deck.addCard(
      deck.id,
      front: [TextContent(front)],
      back: [const TextContent('back')],
    )) as CardSaved).card.id;
    await old.answer(card, 'good');
    final before = (await old.stateOf(card))!;
    old.now = old.now.add(const Duration(days: 1));
    await old.answer(card, 'again');
    if (lost) {
      await old.db.into(old.db.cardStates).insertOnConflictUpdate(before);
    }
    await old.sync(_ada);
    return card;
  }

  Future<bool> isRight(Device device, CardId card) async =>
      sameParts((await device.stateOf(card))!, (await device.foldOf(card))!);

  Future<List<String>> contentOf(AppDatabase db) async => [
    for (final rows in <List<DataClass>>[
      await db.select(db.decks).get(),
      await db.select(db.cards).get(),
      await db.select(db.reviews).get(),
    ])
      for (final row in rows) row.toJsonString(),
  ];

  test('refolds the states left without a review, once for the account, and '
      'writes nothing else', () async {
    final deck = await old.deck.createDeck('French');
    final wrong = [
      for (final front in ['un', 'deux', 'trois', 'quatre', 'cinq'])
        await answered(deck, front, lost: true),
    ];
    final right = await answered(deck, 'six');
    final rightRow = await old.stateOf(right);
    final rightRevision = server.cardStates[right.value]!.revision;
    final content = await contentOf(old.db);
    expect(await isRight(old, wrong.first), isFalse);
    // Control: a run that does not refold leaves them so.
    await old.sync(_ada);
    expect(await isRight(old, wrong.first), isFalse);
    server.requests.clear();

    final device = updated(pageSize: 2);
    await device.sync(_ada);

    for (final card in wrong) {
      expect(await isRight(device, card), isTrue);
      expect(
        server.cardStates[card.value]!.row.stability,
        (await device.foldOf(card))!.stability,
      );
    }
    expect(await device.stateOf(right), rightRow);
    expect(server.cardStates[right.value]!.revision, rightRevision);
    expect(await contentOf(old.db), content);
    expect(server.requests.where((request) => request.startsWith('push')), [
      'pushCardStates',
      'pushCardStates',
      'pushCardStates',
    ], reason: 'five states, two a request');
    expect(refolded.contains(_ada), isTrue);
    expect(refolded.contains(_grace), isFalse);

    // Once: a state changed later is not looked at again.
    final changed = (await device.stateOf(right))!.copyWith(stability: 99);
    await old.db.into(old.db.cardStates).insertOnConflictUpdate(changed);
    await device.sync(_ada);
    expect((await device.stateOf(right))!.stability, 99);
  });

  test(
    'leaves a state without a review, and one later than its reviews',
    () async {
      final deck = await old.deck.createDeck('French');
      final alone = await answered(deck, 'un', lost: true);
      final later = await answered(deck, 'deux', lost: true);
      final control = await answered(deck, 'trois', lost: true);
      await (old.db.delete(
        old.db.reviews,
      )..where((review) => review.cardId.equals(alone.value))).go();
      final state = (await old.stateOf(later))!;
      await old.db
          .into(old.db.cardStates)
          .insertOnConflictUpdate(
            state.copyWith(lastReview: old.now.add(const Duration(days: 9))),
          );
      final kept = [await old.stateOf(alone), await old.stateOf(later)];

      final device = updated();
      await device.sync(_ada);

      expect([await device.stateOf(alone), await device.stateOf(later)], kept);
      expect(await isRight(device, control), isTrue);
      expect(refolded.contains(_ada), isTrue);
    },
  );

  test('waits while a review is not pushed', () async {
    final deck = await old.deck.createDeck('French');
    final wrong = await answered(deck, 'un', lost: true);
    final waiting = await answered(deck, 'deux');
    old.now = old.now.add(const Duration(days: 1));
    await old.answer(waiting, 'good');
    final answeredState = await old.stateOf(waiting);
    server.refuses = (row) => row is ReviewRow ? '42501' : null;

    final device = updated();
    await device.sync(_ada);

    expect(await isRight(device, wrong), isFalse);
    expect((await device.stateOf(waiting))!.due, answeredState!.due);
    expect(refolded.contains(_ada), isFalse);
    // Control: once the server takes it, the next run refolds.
    server.refuses = null;
    device.synchronizer.retryRefused();
    await device.sync(_ada);
    expect(await isRight(device, wrong), isTrue);
    expect(await isRight(device, waiting), isTrue);
    expect(refolded.contains(_ada), isTrue);
  });

  test('leaves a card answered while it runs, and comes back for it', () async {
    final deck = await old.deck.createDeck('French');
    final wrong = await answered(deck, 'un', lost: true);
    final studied = await answered(deck, 'deux', lost: true);
    final device = updated();
    var pulls = 0;
    server.onRequest = (request, {required done}) async {
      // The second pull of reviews is the one before the refold.
      if (request != 'pullReviews' || ++pulls != 2) return;
      await old.db
          .into(old.db.reviews)
          .insert(
            ReviewsCompanion.insert(
              id: 'studied',
              cardId: studied.value,
              rating: 'good',
              reviewedAt: old.now.add(const Duration(days: 1)),
              durationMs: 1,
              updatedAt: old.now.add(const Duration(days: 1)),
            ),
          );
    };
    final before = await old.stateOf(studied);

    await device.sync(_ada);

    expect(await isRight(device, wrong), isTrue);
    expect(await device.stateOf(studied), before);
    expect(refolded.contains(_ada), isFalse);
    server.onRequest = null;
    await device.sync(_ada);
    expect(await isRight(device, studied), isTrue);
    expect(refolded.contains(_ada), isTrue);
  });

  test(
    'does not fold without a review that reached the server during the run',
    () async {
      final deck = await old.deck.createDeck('French');
      final card = await answered(deck, 'un');
      final reviews = await old.db.select(old.db.reviews).get();
      // Another device answered between the two, offline, and syncs just now.
      final offline = reviews.first.copyWith(
        id: 'offline',
        reviewedAt: reviews.first.reviewedAt.add(const Duration(hours: 5)),
      );
      final full = (await scheduler.fold([...reviews, offline]))!;
      server.onRequest = (request, {required done}) async {
        if (request != 'pullCardStates') return;
        server.onRequest = null;
        await server.pushReviews(_ada, [offline]);
        await server.pushCardStates(_ada, [
          CardStateRow(
            cardId: card.value,
            stability: full.stability,
            difficulty: full.difficulty,
            lastReview: full.lastReview,
            due: full.due,
            updatedAt: old.now,
            dirty: false,
          ),
        ]);
      };
      final device = updated();
      server.requests.clear();

      await device.sync(_ada);

      expect((await device.stateOf(card))!.stability, full.stability);
      expect(
        server.requests.where((request) => request == 'pushCardStates'),
        hasLength(1),
        reason: "the other device's alone",
      );
      expect(refolded.contains(_ada), isTrue);
    },
  );

  test('waits for a review whose card has not arrived', () async {
    final deck = await old.deck.createDeck('French');
    final wrong = await answered(deck, 'un', lost: true);
    final cardRow = server.cards[wrong.value]!.row;
    final reviewRow = server.reviews.values.first.row;
    server.onRequest = (request, {required done}) async {
      if (request != 'pullCardStates') return;
      server.onRequest = null;
      await server.pushCards(_ada, [
        cardRow.copyWith(id: 'new', cardKey: 'new'),
      ]);
      await server.pushReviews(_ada, [
        reviewRow.copyWith(id: 'r', cardId: 'new'),
      ]);
    };
    final device = updated();

    await device.sync(_ada);
    expect(await isRight(device, wrong), isFalse);
    expect(refolded.contains(_ada), isFalse);

    await device.sync(_ada);
    expect(await isRight(device, wrong), isTrue);
    expect(refolded.contains(_ada), isTrue);
  });

  test('two devices, one of another platform, end with the same states and '
      'push them once', () async {
    final deck = await old.deck.createDeck('French');
    final wrong = [
      await answered(deck, 'un', lost: true),
      await answered(deck, 'deux', lost: true),
    ];
    final files = Directory.systemTemp.createTempSync('refold_once');
    addTearDown(() => files.deleteSync(recursive: true));
    final copy = File('${files.path}/other.sqlite');
    await old.db.customStatement('VACUUM INTO ?', [copy.path]);
    final first = updated();
    final other = Device(
      'other',
      server,
      _OtherPlatform(scheduler),
      db: AppDatabase(openFile(copy)),
      refolded: await freshRecord(),
    );
    addTearDown(other.close);

    await first.sync(_ada);
    final revision = server.revision;
    await other.sync(_ada);
    await first.sync(_ada);
    await other.sync(_ada);

    expect(server.revision, revision, reason: 'the other pushed nothing');
    for (final card in wrong) {
      expect(await isRight(first, card), isTrue);
      expect(
        (await other.stateOf(card))!.toJsonString(),
        (await first.stateOf(card))!.toJsonString(),
      );
    }
  });

  test('ended by the app at any statement, it is done over by the next run, '
      'and recorded only once whole', () async {
    final deck = await old.deck.createDeck('French');
    final cards = [
      for (final front in ['un', 'deux', 'trois'])
        await answered(deck, front, lost: true),
    ];
    final files = Directory.systemTemp.createTempSync('refold_once');
    addTearDown(() => files.deleteSync(recursive: true));
    final start = File('${files.path}/start.sqlite');
    await old.db.customStatement('VACUUM INTO ?', [start.path]);

    /// Runs the saved device until [kill] ends it, then once more.
    Future<void> run(Kill kill) async {
      final file = start.copySync('${files.path}/phone.sqlite');
      final started = server;
      server = started.copy();
      final record = await freshRecord();
      Device open(QueryExecutor executor) => Device(
        'phone',
        server,
        scheduler,
        pageSize: 2,
        db: AppDatabase(executor),
        refolded: record,
      )..now = DateTime.utc(2027, 2);
      final ended = open(openFile(file).interceptWith(kill));
      try {
        await ended.sync(_ada);
      } on SyncFailure {
        // The interruption under test.
      }
      await ended.close();
      final next = open(openFile(file));
      if (!record.contains(_ada)) await next.sync(_ada);
      expect(record.contains(_ada), isTrue);
      for (final card in cards) {
        expect(await isRight(next, card), isTrue, reason: 'after ${kill.ran}');
        expect(
          server.cardStates[card.value]!.row.stability,
          (await next.stateOf(card))!.stability,
          reason: 'after ${kill.ran}',
        );
      }
      await next.close();
      server = started;
    }

    final whole = Kill(1 << 30);
    await run(whole);
    expect(whole.ran, greaterThan(50));
    for (var at = 0; at < whole.ran; at++) {
      await run(Kill(at));
    }
  });
}

/// Whether [state] is the one [folded] says.
bool sameParts(
  CardStateRow state,
  ({double stability, double difficulty, DateTime lastReview, DateTime due})
  folded,
) =>
    state.stability == folded.stability &&
    state.difficulty == folded.difficulty &&
    state.lastReview.isAtSameMomentAs(folded.lastReview) &&
    state.due.isAtSameMomentAs(folded.due);

Future<void> deleteDirectory(Directory directory) async {
  if (await directory.exists()) await directory.delete(recursive: true);
}
