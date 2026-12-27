import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart' hide TableCell;
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/database/database.dart';
import 'package:knowno/account/account.dart';
import 'package:knowno/deck/deck.dart';
import 'package:knowno/photo_import/photo_import.dart';
import 'package:knowno/photo_import/src/failure.dart';
import 'package:knowno/photo_import/src/import_job.dart';
import 'package:knowno/photo_import/src/import_list.dart';
import 'package:knowno/photo_import/src/photo_imports.dart'
    show photoImportFormsKey;
import 'package:knowno/refinement/refinement.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'fakes.dart';

/// Device storage over memory, opened as the composition site opens it.
Future<SharedPreferencesWithCache> _preferences() {
  SharedPreferencesAsyncPlatform.instance =
      InMemorySharedPreferencesAsync.empty();
  return SharedPreferencesWithCache.create(
    cacheOptions: const SharedPreferencesWithCacheOptions(
      allowList: photoImportStorageKeys,
    ),
  );
}

/// Lets what is under way go on until it waits for the test.
Future<void> _settle() => pumpEventQueue();

List<Cell> _cells(String front, String back) => [
  TextCell(front: front, back: back),
];

const _place = UnreadPlace(
  line: '오른쪽 위 필기는 못 읽었어요',
  kind: '필기',
  box: Rect.fromLTWH(0.5, 0.25, 0.25, 0.5),
);

/// A job over fakes, and what a closed app's next open makes of it.
class _Jobs {
  _Jobs() {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    var tick = 0;
    decks = DeckRepository(
      db,
      clock: () => DateTime.utc(2026, 12, 27).add(Duration(seconds: tick++)),
      newId: _newId,
    );
  }

  final client = FakeExtractionClient();
  final refiner = FakeRefineClient();
  final store = MemoryImportJobStore();
  late final DeckRepository decks;
  var _ids = 0;
  String _newId() => 'id${_ids++}';

  late final job = ImportJob(
    owner: testUser,
    target: null,
    client: client,
    store: store,
    decks: decks,
    forms: SectionForms({}),
    refiner: refiner,
    newId: _newId,
  );

  ImportList get list => job.list!;

  Future<ImportJob?> restored({UserId owner = testUser}) => ImportJob.restore(
    owner: owner,
    client: client,
    store: store,
    decks: decks,
    forms: SectionForms({}),
    refiner: refiner,
    newId: _newId,
  );

  /// Reads one photo for each of [photos], its cards front → meaning, as set
  /// `set<n>`, or as none where [sets] is false.
  Future<void> read(
    List<Map<String, String>> photos, {
    bool sets = true,
    List<UnreadPlace> unread = const [],
  }) async {
    await job.add([for (final _ in photos) () async => testPhoto]);
    for (final cards in photos) {
      await _settle();
      final call = client.open.first;
      if (sets) call.setId = 'set${client.calls.indexOf(call)}';
      call.unread = unread;
      _answer(call, cards);
    }
    await _settle();
  }

  static void _answer(PendingExtraction call, Map<String, String> cards) =>
      call.answer.complete([
        for (final MapEntry(key: front, :value) in cards.entries)
          CandidateCard(front: front, answer: value, topic: '생물'),
      ]);

  /// Answers the refinement under way.
  Future<void> answer(Refinement? answer) async {
    refiner.calls.last.answer.complete(answer);
    await _settle();
  }

  Future<void> refuse(RefineFailure failure) async {
    refiner.calls.last.answer.completeError(failure);
    await _settle();
  }

  ImportRow row(String front) =>
      list.rows.firstWhere((row) => row.front == front);
}

/// The cards [list] would save, front=back.
List<String> _saved(ImportList list) => [
  for (final card in list.toImport())
    '${plainText(card.front)}=${plainText(card.back)}',
];

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('while the function has no room,', () {
    const busy = ExtractionBusy(Duration(seconds: 10));

    /// A job of [count] photos, the first three of which are sent.
    Future<_Jobs> sent(WidgetTester tester, int count) async {
      final jobs = _Jobs();
      unawaited(
        jobs.job.add([for (var i = 0; i < count; i++) () async => testPhoto]),
      );
      await tester.pumpFrames(const SizedBox(), const Duration(seconds: 1));
      expect(jobs.client.calls, hasLength(min(count, photosReadAtOnce)));
      return jobs;
    }

    Future<void> pass(WidgetTester tester, int seconds) async {
      for (var i = 0; i < seconds * 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    testWidgets('the photo refused is sent again after the wait, before any '
        'other, and those under way go on', (tester) async {
      final jobs = await sent(tester, 5);
      final calls = jobs.client.calls;
      calls[0].answer.completeError(busy);
      await pass(tester, 1);
      _Jobs._answer(calls[1], {'나': '2'});
      await pass(tester, 8);
      expect(calls, hasLength(3), reason: 'nothing is sent during the rest');
      expect(jobs.job.photos.first.state, isA<PhotoReading>());
      expect(jobs.job.photos[1].state, isA<PhotoRead>());

      await pass(tester, 5);
      expect(calls, hasLength(4 + 1));
      _Jobs._answer(calls[3], {'가': '1'});
      await pass(tester, 1);
      expect(jobs.job.photos.first.state, isA<PhotoRead>());
      expect(jobs.job.failed, isEmpty);
      await jobs.job.leave();
    });

    testWidgets('a photo refused three times in a row fails, to be tried again '
        'by the user', (tester) async {
      final jobs = await sent(tester, 1);
      final calls = jobs.client.calls;
      for (var time = 1; time <= 3; time++) {
        expect(calls, hasLength(time));
        calls.last.answer.completeError(busy);
        await pass(tester, 14);
      }
      expect(calls, hasLength(3));
      expect(jobs.job.failures.single, isA<ExtractionBusy>());

      jobs.job.retryFailed();
      await pass(tester, 1);
      expect(calls, hasLength(4));
      await jobs.job.leave();
    });

    testWidgets('a page is not read on during the rest, and goes on from where '
        'it was', (tester) async {
      final jobs = await sent(tester, 2);
      final calls = jobs.client.calls;
      calls[0].answer.completeError(busy);
      calls[1].nextCursor = 'more';
      _Jobs._answer(calls[1], {'나': '2'});
      await pass(tester, 9);
      expect(calls, hasLength(2));
      await pass(tester, 5);
      expect([for (final call in calls.skip(2)) call.cursor], {null, 'more'});
      await jobs.job.leave();
    });

    testWidgets('stopping sends the photo refused no more, and keeps the cards '
        'of a page read in part', (tester) async {
      final jobs = await sent(tester, 5);
      final calls = jobs.client.calls;
      calls[1].nextCursor = 'more';
      _Jobs._answer(calls[1], {'나': '2'});
      await pass(tester, 1);
      calls[0].answer.completeError(busy);
      calls[3].answer.completeError(busy);
      await pass(tester, 1);
      expect(calls[3].cursor, 'more');
      expect(jobs.job.waiting, isTrue);

      jobs.job.dropWaiting();
      await pass(tester, 20);
      expect(calls, hasLength(4));
      expect(jobs.job.waiting, isFalse);
      _Jobs._answer(calls[2], {'다': '3'});
      await pass(tester, 1);
      expect(_saved(jobs.list), ['나=2', '다=3']);
      expect(jobs.job.photos.first.cut, isTrue);
      await jobs.job.leave();
    });

    testWidgets('stopping while the last photo waits to be sent again leaves '
        'the cards of the others to be refined', (tester) async {
      final jobs = await sent(tester, 2);
      final calls = jobs.client.calls;
      calls[0].setId = 'set0';
      _Jobs._answer(calls[0], {'가': '1'});
      await pass(tester, 1);
      calls[1].answer.completeError(busy);
      await pass(tester, 1);
      expect(jobs.job.refineOpen, isFalse, reason: 'one is still read');

      jobs.job.dropWaiting();
      await pass(tester, 1);
      expect(jobs.job.photos, hasLength(1));
      expect(jobs.job.batch, isEmpty);
      expect(jobs.job.refineOpen, isTrue);
      await jobs.job.leave();
    });

    testWidgets('a page read in part ends with its cards once it was refused '
        'three times in a row', (tester) async {
      final jobs = await sent(tester, 1);
      final calls = jobs.client.calls;
      calls.last.nextCursor = 'more';
      _Jobs._answer(calls.last, {'가': '1'});
      await pass(tester, 1);
      for (var time = 1; time <= 3; time++) {
        expect(calls, hasLength(1 + time));
        calls.last.answer.completeError(busy);
        await pass(tester, 14);
      }
      expect(calls, hasLength(4));
      expect(jobs.job.failed, isEmpty);
      expect(_saved(jobs.list), ['가=1']);
      expect(jobs.job.photos.single.cut, isTrue);
      await jobs.job.leave();
    });

    testWidgets('leaving the job leaves nothing to be sent', (tester) async {
      final jobs = await sent(tester, 2);
      jobs.client.calls[0].answer.completeError(busy);
      await pass(tester, 10);
      // The rest is over, and the photo waits for its own time to be sent.
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      await jobs.job.leave();
      await pass(tester, 20);
      expect(jobs.client.calls.length, lessThanOrEqualTo(3));
      expect(jobs.client.open, isEmpty);
    });
  });

  group('refining the list', () {
    test("sends the included cards of every photo's set, puts the answer in, "
        'and the undo takes it back', () async {
      final jobs = _Jobs();
      await jobs.read([
        {'가': '어려운 가', '나': '어려운 나'},
        {'다': '어려운 다'},
      ]);
      final job = jobs.job;
      expect(job.refineOpen, isTrue);
      expect(jobs.refiner.allowancesAsked, [
        ['set0', 'set1'],
      ]);
      jobs.row('나').included = false;

      final done = job.refine(const MakeEasier());
      await _settle();
      final call = jobs.refiner.calls.single;
      expect(call.fronts, ['가', '다']);
      expect(call.sets, ['set0', 'set1']);
      expect(call.ask, isA<MakeEasier>());
      expect(job.refining!.waiting, hasLength(2));
      await jobs.answer(
        Refinement(
          changed: {0: _cells('가', '쉬운 가')},
          use: (limit: 10, used: 1),
        ),
      );
      await done;

      expect(job.refining, isNull);
      expect(job.refineFailure, isNull);
      expect(_saved(jobs.list), ['가=쉬운 가', '다=어려운 다']);
      expect(job.refined!.changed, hasLength(1));
      expect(job.refineAllowance!.used, 1);

      job.undoRefinement();
      expect(_saved(jobs.list), ['가=어려운 가', '다=어려운 다']);
      expect(job.refined, isNull);
    });

    test('only the rows given are sent, those left out too', () async {
      final jobs = _Jobs();
      await jobs.read([
        {'가': '1', '나': '2'},
      ]);
      final row = jobs.row('나')..included = false;

      final done = jobs.job.refine(const MakeShorter(), rows: [row]);
      await _settle();
      expect(jobs.refiner.calls.single.fronts, ['나']);
      await jobs.answer(Refinement(changed: {0: _cells('나', '둘')}));
      await done;

      expect(_saved(jobs.list), ['가=1'], reason: 'it stays left out');
      expect(jobs.job.refined!.changed.single.included, isFalse);
    });

    test('more than 100 cards go one request after another, and a failure '
        'keeps what came before it, with its undo', () async {
      final jobs = _Jobs();
      await jobs.read([
        {for (var i = 0; i < 250; i++) '카드 $i': '뜻 $i'},
      ]);
      final done = jobs.job.refine(const MakeShorter());
      await _settle();
      expect(jobs.refiner.calls.single.cards, hasLength(100));
      expect(jobs.job.refining!.waiting, hasLength(250));

      await jobs.answer(Refinement(changed: {0: _cells('카드 0', '짧게')}));
      expect(jobs.refiner.calls, hasLength(2), reason: 'only then the next');
      expect(jobs.refiner.calls.last.fronts.first, '카드 100');
      expect(jobs.job.refining!.waiting, hasLength(150));
      expect(_saved(jobs.list).first, '카드 0=짧게');

      await jobs.refuse(const RefineLimitReached(limit: 1, used: 1));
      await done;
      expect(jobs.refiner.calls, hasLength(2));
      expect(jobs.job.refineFailure, isA<RefineLimitReached>());
      expect(jobs.job.refined, isNotNull);
      jobs.job.undoRefinement();
      expect(_saved(jobs.list).first, '카드 0=뜻 0');
    });

    test('a request that changed nothing, or that the model failed, leaves the '
        'next its turn', () async {
      final jobs = _Jobs();
      await jobs.read([
        {for (var i = 0; i < 201; i++) '카드 $i': '뜻 $i'},
      ]);
      final done = jobs.job.refine(const MakeShorter());
      await _settle();
      await jobs.refuse(const NothingToRefine());
      await jobs.refuse(const RefineModelFailed());
      await jobs.answer(Refinement(changed: {0: _cells('카드 200', '짧게')}));
      await done;

      expect(_saved(jobs.list).last, '카드 200=짧게');
      expect(jobs.job.refineFailure, isA<RefineModelFailed>());
    });

    test(
      'nothing to change says so, and keeps the undo of the one before',
      () async {
        final jobs = _Jobs();
        await jobs.read([
          {'가': '1'},
        ]);
        final first = jobs.job.refine(const MakeEasier());
        await _settle();
        await jobs.answer(Refinement(changed: {0: _cells('가', '하나')}));
        await first;

        final second = jobs.job.refine(const MakeShorter());
        await _settle();
        await jobs.refuse(const NothingToRefine());
        await second;

        expect(jobs.job.refineFailure, isA<NothingToRefine>());
        jobs.job.undoRefinement();
        expect(_saved(jobs.list), ['가=1']);
      },
    );

    test('a second refinement is not started while one is under way', () async {
      final jobs = _Jobs();
      await jobs.read([
        {'가': '1'},
      ]);
      final first = jobs.job.refine(const MakeEasier());
      await _settle();
      await jobs.job.refine(const MakeShorter());
      expect(jobs.refiner.calls, hasLength(1));
      await jobs.answer(const Refinement());
      await first;
    });

    test('stopped, its late answer changes nothing', () async {
      final jobs = _Jobs();
      await jobs.read([
        {'가': '1'},
      ]);
      final list = jobs.list;
      final done = jobs.job.refine(const MakeEasier());
      await _settle();
      jobs.job.stopRefining();
      expect(jobs.job.refining, isNull);
      await _settle();
      expect(jobs.refiner.calls.last.cancelled, isTrue);
      await jobs.answer(Refinement(changed: {0: _cells('가', '하나')}));
      await done;
      expect(_saved(list), ['가=1']);
      expect(jobs.job.refined, isNull);
    });

    test('an undo while the rest is under way takes back what came and stops '
        'it', () async {
      final jobs = _Jobs();
      await jobs.read([
        {for (var i = 0; i < 101; i++) '카드 $i': '뜻 $i'},
      ]);
      final done = jobs.job.refine(const MakeShorter());
      await _settle();
      await jobs.answer(Refinement(changed: {0: _cells('카드 0', '짧게')}));
      jobs.job.undoRefinement();
      await jobs.answer(Refinement(changed: {0: _cells('카드 100', '짧게')}));
      await done;

      expect(_saved(jobs.list).first, '카드 0=뜻 0');
      expect(_saved(jobs.list).last, '카드 100=뜻 100');
      expect(jobs.job.refined, isNull);
    });

    test('a photo without a set is not refined, nor more made of it', () async {
      final jobs = _Jobs();
      await jobs.read([
        {'가': '1'},
      ]);
      await jobs.read([
        {'나': '2'},
      ], sets: false);
      final job = jobs.job;

      expect(job.canRefine(job.photos.first), isTrue);
      expect(job.canRefine(job.photos.last), isFalse);
      expect(job.refinableRows.map((row) => row.front), ['가']);
      await job.makeMore(job.photos.last);
      expect(jobs.refiner.calls, isEmpty);
    });

    test('while it is not open, or cannot be read, nothing is refined; one the '
        'function finds closed closes', () async {
      for (final standing in <RefineAllowance?>[
        null,
        (open: false, notes: false, setLimit: 10, used: 0),
      ]) {
        final jobs = _Jobs();
        jobs.refiner.standing = standing;
        await jobs.read([
          {'가': '1'},
        ]);
        expect(jobs.job.refineOpen, isFalse);
        await jobs.job.refine(const MakeEasier());
        expect(jobs.refiner.calls, isEmpty);
      }
      final jobs = _Jobs();
      await jobs.read([
        {'가': '1'},
      ]);
      final done = jobs.job.refine(const MakeEasier());
      await _settle();
      await jobs.refuse(const RefineNotOpen());
      await done;
      expect(jobs.job.refineOpen, isFalse);
    });
  });

  group('making more', () {
    test("sends every card there is with the photo, left out ones too, and "
        "adds the new ones to that photo's", () async {
      final jobs = _Jobs();
      await jobs.read([
        {'가': '1', '나': '2'},
        {'다': '3'},
      ]);
      jobs.row('나').included = false;

      final done = jobs.job.makeMore(jobs.job.photos.first);
      await _settle();
      final call = jobs.refiner.calls.single;
      expect(call.fronts, ['가', '나', '다']);
      expect(
        call.ask,
        isA<MakeMore>().having(
          (ask) => ask.material,
          'material',
          isA<PhotoMaterial>().having((m) => m.jpeg, 'jpeg', testPhoto.bytes),
        ),
      );
      await jobs.answer(
        Refinement(added: [(from: null, cells: _cells('라', '4'))]),
      );
      await done;

      expect(_saved(jobs.list), ['가=1', '라=4', '다=3']);
      jobs.job.undoRefinement();
      expect(_saved(jobs.list), ['가=1', '다=3']);
    });

    test('from what the user wrote of a place, the place is unread no more, '
        'until the undo', () async {
      final jobs = _Jobs();
      const other = UnreadPlace(line: '표를 못 읽었어요', kind: '표');
      await jobs.read(
        [
          {'가': '1'},
        ],
        unread: [_place, other],
      );
      final photo = jobs.job.photos.single;
      expect(photo.unread, [_place, other]);

      Future<void> write(Refinement? answer) async {
        final done = jobs.job.makeMore(photo, place: _place, written: '삼투압은 …');
        await _settle();
        await jobs.answer(answer);
        await done;
      }

      await write(const Refinement());
      expect(photo.unread, [_place, other], reason: 'no card came of it');
      await write(Refinement(added: [(from: null, cells: _cells('삼투압', '…'))]));
      expect(
        (jobs.refiner.calls.last.ask as MakeMore).material,
        isA<TextMaterial>().having((m) => m.text, 'text', '삼투압은 …'),
      );
      expect(photo.unread, [other]);
      jobs.job.undoRefinement();
      expect(photo.unread, [_place, other]);
    });
  });

  group('reading a photo again', () {
    /// Lets [jobs]' photos of these [sets] be read again.
    void allow(_Jobs jobs, Set<String> sets, {int? left = 10}) =>
        jobs.client.rereads = (
          open: true,
          leftMonth: left,
          done: const <String>{},
          available: sets,
        );

    /// Reads the photo counted [index] again, which gives [cards].
    Future<void> reread(
      _Jobs jobs,
      int index,
      Map<String, String> cards, {
      List<UnreadPlace> unread = const [],
    }) async {
      final done = jobs.job.rereadPhoto(jobs.job.photos[index]);
      await _settle();
      jobs.client.calls.last.unread = unread;
      _Jobs._answer(jobs.client.calls.last, cards);
      await done;
    }

    test("puts the new cards in the place of all of the photo's, edited and "
        'refined ones too, and the undo brings those back', () async {
      final jobs = _Jobs();
      allow(jobs, {'set0', 'set1', 'set2'});
      const other = UnreadPlace(line: '표를 못 읽었어요', kind: '표');
      await jobs.read(
        [
          {'가': '1'},
          {'나': '2', '다': '3'},
          {'라': '4'},
        ],
        unread: [_place],
      );
      final job = jobs.job;
      final photo = job.photos[1];
      jobs.row('나').answer = '내가 쓴 뜻';
      final refined = job.refine(const SplitUp(), rows: [jobs.row('다')]);
      await _settle();
      await jobs.answer(
        Refinement(added: [(from: 0, cells: _cells('다 2', '셋'))]),
      );
      await refined;
      final before = _saved(jobs.list);
      expect(before, ['가=1', '나=내가 쓴 뜻', '다=3', '다 2=셋', '라=4']);

      expect(job.canReread(photo), isTrue);
      final done = job.rereadPhoto(photo);
      await _settle();
      expect(job.rereading, photo);
      expect(job.changing, isTrue);
      final call = jobs.client.calls.last;
      expect((call.reread, call.photo.bytes), ('set1', testPhoto.bytes));
      expect(_saved(jobs.list), before);
      allow(jobs, {'set0', 'set2'}, left: 9);
      call.unread = [other];
      _Jobs._answer(call, {'마': '5', '바': '6'});
      await done;

      expect(_saved(jobs.list), ['가=1', '마=5', '바=6', '라=4']);
      expect(photo.unread, [other]);
      expect(job.reread!.cards, 2);
      expect(job.refined, isNull);
      expect(job.canReread(photo), isFalse, reason: 'once a photo');

      job.undoReread();
      expect(_saved(jobs.list), before);
      expect(photo.unread, [_place]);
      expect(job.reread, isNull);
      expect(job.canReread(photo), isFalse);

      final again = job.refine(const MakeEasier(), rows: [jobs.row('라')]);
      await _settle();
      expect(jobs.refiner.calls.last.sets, ['set0', 'set1', 'set2']);
      await jobs.answer(const Refinement());
      await again;
    });

    test(
      'a card another photo gave too stays with that photo, as the user left '
      'it, and comes back with the undo',
      () async {
        final jobs = _Jobs();
        allow(jobs, {'set0', 'set1'});
        await jobs.read([
          {'가': '1', '나': '2'},
          {'나': '2', '다': '3'},
        ]);
        jobs.row('나').answer = '둘';
        expect(jobs.list.sharedOf(1), 1);

        await reread(jobs, 0, {'다': '3', '라': '4'});
        expect(_saved(jobs.list), ['라=4', '다=3', '나=둘']);
        expect(jobs.list.sharedOf(0), 1);
        expect(jobs.list.sharedOf(1), 0);
        expect(jobs.job.reread!.cards, 2);

        final next = (await jobs.restored())!;
        expect(_saved(next.list!), ['라=4', '다=3', '나=둘']);

        jobs.job.undoReread();
        expect(_saved(jobs.list), ['가=1', '나=둘', '다=3']);
        expect(jobs.list.sharedOf(0), 0);
        expect(jobs.list.sharedOf(1), 1);
        final undone = (await jobs.restored())!;
        expect(_saved(undone.list!), ['가=1', '나=둘', '다=3']);
      },
    );

    test('a failure leaves the cards; one that may pass can be tried again, '
        'and one for good takes the button away', () async {
      final jobs = _Jobs();
      allow(jobs, {'set0'});
      await jobs.read([
        {'가': '1'},
      ]);
      final photo = jobs.job.photos.single;
      jobs.client.rereadsAsked.clear();
      Future<void> fail(PhotoImportFailure failure) async {
        final done = jobs.job.rereadPhoto(photo);
        await _settle();
        jobs.client.fail(failure);
        await done;
      }

      await fail(const ModelFailed());
      expect(_saved(jobs.list), ['가=1']);
      expect(jobs.job.rereadFailure!.failure, isA<ModelFailed>());
      expect(jobs.job.canReread(photo), isTrue);
      expect(jobs.client.rereadsAsked, isEmpty);

      await fail(const RereadRefused());
      expect(jobs.client.rereadsAsked, [
        ['set0'],
      ]);
      expect(
        jobs.job.canReread(photo),
        isFalse,
        reason: 'whatever the allowance still says',
      );
      final calls = jobs.client.calls.length;
      await jobs.job.rereadPhoto(photo);
      expect(jobs.client.calls, hasLength(calls));
    });

    test('an allowance that cannot be read later leaves what was read, and a '
        'photo read again is offered no more', () async {
      final jobs = _Jobs();
      allow(jobs, {'set0', 'set1'});
      await jobs.read([
        {'가': '1'},
        {'나': '2'},
      ]);
      final [first, second] = jobs.job.photos;
      jobs.client.rereads = null;
      await reread(jobs, 0, {'다': '3'});
      expect(jobs.job.canReread(first), isFalse);
      expect(jobs.job.canReread(second), isTrue);
      jobs.job.undoReread();
      expect(jobs.job.canReread(first), isFalse);
    });

    test('nothing is offered while it is closed or cannot be read, and the '
        'month used up is told apart', () async {
      for (final (rereads, usedUp) in [
        (null, false),
        (
          (open: false, leftMonth: 0, done: <String>{}, available: {'set0'}),
          false,
        ),
        (
          (open: true, leftMonth: 0, done: {'set0'}, available: <String>{}),
          false,
        ),
        (
          (open: true, leftMonth: 3, done: <String>{}, available: <String>{}),
          false,
        ),
        (
          (open: true, leftMonth: 0, done: <String>{}, available: <String>{}),
          true,
        ),
      ]) {
        final jobs = _Jobs();
        jobs.client.rereads = rereads;
        await jobs.read([
          {'가': '1'},
        ]);
        final photo = jobs.job.photos.single;
        expect(jobs.job.canReread(photo), isFalse, reason: '$rereads');
        expect(jobs.job.rereadsUsedUp(photo), usedUp, reason: '$rereads');
        await jobs.job.rereadPhoto(photo);
        expect(jobs.client.calls, hasLength(1));
      }
    });

    test('stopping it, or leaving, changes nothing whatever still arrives; no '
        'refinement starts meanwhile', () async {
      for (final stop in [
        (ImportJob job) async => job.stopRereading(),
        (ImportJob job) => job.leave(),
      ]) {
        final jobs = _Jobs();
        allow(jobs, {'set0'});
        await jobs.read([
          {'가': '1'},
        ]);
        final done = jobs.job.rereadPhoto(jobs.job.photos.single);
        await _settle();
        await jobs.job.refine(const MakeEasier());
        expect(jobs.refiner.calls, isEmpty);
        await stop(jobs.job);
        expect(jobs.client.calls.last.cancelled, isTrue);
        _Jobs._answer(jobs.client.calls.last, {'나': '2'});
        await done;
        expect(_saved(jobs.list), ['가=1']);
        expect(jobs.job.rereading, isNull);
        expect(jobs.job.reread, isNull);
      }
    });

    test('the way back ends once the cards were refined since, or a photo was '
        'added', () async {
      final jobs = _Jobs();
      allow(jobs, {'set0', 'set1'});
      await jobs.read([
        {'가': '1'},
      ]);
      await reread(jobs, 0, {'나': '2'});
      final done = jobs.job.refine(const MakeEasier());
      await _settle();
      await jobs.answer(Refinement(changed: {0: _cells('나', '둘')}));
      await done;
      expect(jobs.job.reread, isNull);
      jobs.job.undoRefinement();
      expect(_saved(jobs.list), ['나=2']);

      final added = _Jobs();
      allow(added, {'set0'});
      await added.read([
        {'가': '1'},
      ]);
      await reread(added, 0, {'나': '2'});
      expect(added.job.reread, isNotNull);
      await added.read([
        {'다': '3'},
      ]);
      expect(added.job.reread, isNull);
    });

    test("keeps the forms the user gave the photo's sections", () async {
      final jobs = _Jobs();
      allow(jobs, {'set0'});
      await jobs.read([
        {'가': '1'},
      ]);
      jobs.list.sections.single.form = const NoteForm(swapped: true);
      await reread(jobs, 0, {'나': '2'});
      expect(_saved(jobs.list), ['2=나']);
    });
  });

  group('several photos', () {
    /// [count] photos picked together, and the calls of the first three.
    Future<_Jobs> picked(int count) async {
      final jobs = _Jobs();
      await jobs.job.add([
        for (var i = 0; i < count; i++) () async => testPhoto,
      ]);
      await _settle();
      return jobs;
    }

    test(
      'go one to a request, a few at a time, the next as one ends',
      () async {
        final jobs = await picked(5);
        expect(jobs.client.calls, hasLength(photosReadAtOnce));

        _Jobs._answer(jobs.client.calls[1], {'나': '둘'});
        await _settle();
        expect(jobs.client.calls, hasLength(photosReadAtOnce + 1));
      },
    );

    test('the cards of one read are there at once, in its place among those '
        'read, and the count goes on to the last', () async {
      final jobs = await picked(3);
      final job = jobs.job;
      _Jobs._answer(jobs.client.calls[2], {'다': '셋'});
      await _settle();
      expect(_saved(jobs.list), ['다=셋']);
      expect(job.reading, isTrue);
      expect((job.read, job.batch.length), (1, 3));

      _Jobs._answer(jobs.client.calls[0], {'가': '하나'});
      await _settle();
      expect(_saved(jobs.list), ['가=하나', '다=셋']);
      expect((job.read, job.batch.length), (2, 3));
      expect(jobs.refiner.allowancesAsked, isEmpty);

      _Jobs._answer(jobs.client.calls[1], {'나': '둘'});
      await _settle();
      expect(_saved(jobs.list), ['가=하나', '나=둘', '다=셋']);
      expect(jobs.list.sections.map((section) => section.photo), [0, 1, 2]);
      expect(job.listed, job.photos);
      expect(job.reading, isFalse);
      expect(job.batch, isEmpty);
    });

    test('one that failed leaves the rest as they are, and is read again '
        'alone into its place', () async {
      final jobs = await picked(3);
      _Jobs._answer(jobs.client.calls[0], {'가': '하나'});
      jobs.client.calls[1].answer.completeError(const ModelFailed());
      _Jobs._answer(jobs.client.calls[2], {'다': '셋'});
      await _settle();
      expect(_saved(jobs.list), ['가=하나', '다=셋']);
      expect(jobs.job.failures, [isA<ModelFailed>()]);
      jobs.row('다').included = false;

      jobs.job.retryFailed();
      await _settle();
      expect(jobs.client.calls, hasLength(4));
      _Jobs._answer(jobs.client.calls[3], {'나': '둘'});
      await _settle();
      expect(jobs.list.rows.map((row) => row.front), ['가', '나', '다']);
      expect(jobs.row('다').included, isFalse);
    });

    for (final failsLast in [true, false]) {
      test(
        'one that failed ${failsLast ? 'last' : 'first'} leaves the cards of '
        'the other to be refined and read again',
        () async {
          final jobs = _Jobs();
          jobs.client.rereads = (
            open: true,
            leftMonth: 3,
            done: const {},
            available: {'set0'},
          );
          final job = jobs.job;
          await job.add([for (var i = 0; i < 2; i++) () async => testPhoto]);
          await _settle();
          void fail() =>
              jobs.client.calls[1].answer.completeError(const ModelFailed());
          if (!failsLast) fail();
          await _settle();
          jobs.client.calls[0].setId = 'set0';
          _Jobs._answer(jobs.client.calls[0], {'가': '하나'});
          await _settle();
          if (failsLast) fail();
          await _settle();

          expect(job.reading, isFalse);
          expect(job.batch, [job.photos[1]], reason: 'what is left to read');
          expect(job.canRefine(job.photos[0]), isTrue);
          expect(job.canReread(job.photos[0]), isTrue);
        },
      );
    }

    test(
      'a stop keeps the cards read, takes those of the photos already sent as '
      'they come, and sends no other',
      () async {
        final jobs = await picked(6);
        _Jobs._answer(jobs.client.calls[0], {'가': '하나'});
        await _settle();
        // Control: the fourth went out in the first one's place.
        expect(jobs.client.calls, hasLength(4));
        expect(jobs.job.waiting, isTrue);

        jobs.job.dropWaiting();
        await _settle();
        expect(jobs.job.waiting, isFalse);
        expect(jobs.job.photos, hasLength(4));
        expect(_saved(jobs.list), ['가=하나']);
        expect(jobs.client.calls.map((call) => call.cancelled), [
          false,
          false,
          false,
          false,
        ]);

        _Jobs._answer(jobs.client.calls[1], {'나': '둘'});
        _Jobs._answer(jobs.client.calls[2], {'다': '셋'});
        _Jobs._answer(jobs.client.calls[3], {'라': '넷'});
        await _settle();
        expect(_saved(jobs.list), ['가=하나', '나=둘', '다=셋', '라=넷']);
        expect(jobs.job.reading, isFalse);
        expect(jobs.client.calls, hasLength(4), reason: 'none sent after');
      },
    );

    test('leaving out what failed goes on reading the others', () async {
      final jobs = await picked(3);
      _Jobs._answer(jobs.client.calls[0], {'가': '하나'});
      jobs.client.calls[1].answer.completeError(const ModelFailed());
      await _settle();
      jobs.job.dropFailed();
      _Jobs._answer(jobs.client.calls[2], {'다': '셋'});
      await _settle();
      expect(_saved(jobs.list), ['가=하나', '다=셋']);
      expect(jobs.job.photos, hasLength(2));
    });

    test('an app closed midway has the cards of those read, and reads only '
        'the rest', () async {
      final jobs = await picked(3);
      _Jobs._answer(jobs.client.calls[1], {'나': '둘', '가': '하나'});
      await _settle();
      jobs.row('나').included = false;
      jobs.job.listEdited();
      jobs.job.keepNow();
      await _settle();

      final again = (await jobs.restored())!;
      expect(again.paused, isTrue);
      expect(_saved(again.list!), ['가=하나']);
      final calls = jobs.client.calls.length;
      again.resume();
      await _settle();
      expect(jobs.client.calls, hasLength(calls + 2));
      _Jobs._answer(jobs.client.calls[calls], {'라': '넷'});
      _Jobs._answer(jobs.client.calls[calls + 1], {'마': '다섯'});
      await _settle();
      expect(_saved(again.list!), ['라=넷', '가=하나', '마=다섯']);
    });

    test('a card of two photos stands once, is of both, and stays so in a '
        'closed app', () async {
      final jobs = _Jobs();
      await jobs.read([
        {'가': '하나', '나': '둘'},
        {'나': '둘', '다': '셋'},
      ]);
      expect(_saved(jobs.list), ['가=하나', '나=둘', '다=셋']);
      expect(jobs.row('나').alsoOn, {1});

      final again = (await jobs.restored())!;
      expect(again.list!.sharedOf(1), 1);
    });
  });

  group('what the user changes in the list', () {
    /// A job of two cards read, and how often its state was written since.
    Future<(_Jobs, int Function())> listed(WidgetTester tester) async {
      final jobs = _Jobs();
      unawaited(jobs.job.add([() async => testPhoto]));
      await tester.pump();
      await tester.pump();
      _Jobs._answer(jobs.client.calls.single, {'가': '1', '나': '2'});
      await tester.pump();
      await tester.pump();
      expect(_saved(jobs.list), hasLength(2));
      final before = jobs.store.writes;
      return (jobs, () => jobs.store.writes - before);
    }

    void leaveOut(_Jobs jobs, String front) {
      jobs.row(front).included = false;
      jobs.job.listEdited();
    }

    testWidgets('within half a second is kept in one write, as it was last', (
      tester,
    ) async {
      final (jobs, writes) = await listed(tester);
      leaveOut(jobs, '가');
      await tester.pump(const Duration(milliseconds: 300));
      leaveOut(jobs, '나');
      await tester.pump(const Duration(milliseconds: 199));
      expect(writes(), 0);
      await tester.pump(const Duration(milliseconds: 1));
      expect(writes(), 1);
      expect(_saved((await jobs.restored())!.list!), isEmpty);
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('is kept at once as the app leaves the front, or the job is '
        'left', (tester) async {
      final (jobs, writes) = await listed(tester);
      final imports = PhotoImports(
        pdfs: FakePdfSource(),
        client: jobs.client,
        photos: FakePhotoSource(),
        preferences: await openPreferences(tester),
        store: jobs.store,
        decks: jobs.decks,
        refiner: jobs.refiner,
        newId: jobs._newId,
      )..attach(jobs.job);
      await tester.pumpWidget(
        PhotoImportFrame(imports: imports, child: const SizedBox()),
      );
      leaveOut(jobs, '가');
      expect(writes(), 0);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect(writes(), 1);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);

      leaveOut(jobs, '나');
      await jobs.job.leave();
      expect(writes(), 2);
      expect(_saved((await jobs.restored())!.list!), isEmpty);
    });
  });

  group('a closed app', () {
    test('has the pages of a PDF by their own numbers, and photos without '
        'any', () async {
      final jobs = _Jobs();
      jobs.job.take(
        [() async => testPhoto, () async => testPhoto],
        null,
        pages: [3, 7],
      );
      await _settle();
      final again = (await jobs.restored())!;
      expect([for (final photo in again.photos) photo.page], [3, 7]);
      expect(again.pdf, isTrue);

      final photos = _Jobs();
      await photos.job.add([() async => testPhoto]);
      await _settle();
      expect((await photos.restored())!.pdf, isFalse);
    });

    test('gets its list back as the user left it, refined cards, checks and '
        'unread places, and refines on in the same sets', () async {
      final jobs = _Jobs();
      await jobs.read(
        [
          {'가': '1', '나': '2', '다': '3'},
        ],
        unread: [_place],
      );
      final done = jobs.job.refine(const SplitUp());
      await _settle();
      await jobs.answer(
        Refinement(
          changed: {0: _cells('가', '하나')},
          added: [(from: 0, cells: _cells('가 2', '둘'))],
        ),
      );
      await done;
      jobs.row('나').included = false;
      jobs.row('다').answer = '내가 쓴 뜻';
      jobs.job.listEdited();
      jobs.job.keepNow();
      await _settle();
      jobs.refiner.allowancesAsked.clear();

      final next = (await jobs.restored())!;
      await _settle();

      expect(_saved(next.list!), ['가=하나', '가 2=둘', '다=내가 쓴 뜻']);
      expect(next.paused, isFalse);
      expect(next.reading, isFalse);
      final place = next.photos.single.unread.single;
      expect(
        (place.line, place.kind, place.box),
        (_place.line, _place.kind, _place.box),
      );
      expect(jobs.refiner.allowancesAsked, [
        ['set0'],
      ]);
      expect(next.canRefine(next.photos.single), isTrue);
      expect(jobs.client.calls, hasLength(1), reason: 'nothing is read again');
    });

    test('keeps the list beside photos still to read, which join it', () async {
      final jobs = _Jobs();
      await jobs.read([
        {'가': '1', '나': '2'},
      ]);
      jobs.row('나').included = false;
      jobs.job.listEdited();
      await jobs.job.add([() async => testPhoto]);
      await _settle();

      final next = (await jobs.restored())!;
      expect(_saved(next.list!), ['가=1']);
      expect(next.batch, hasLength(1));
      expect(next.paused, isTrue);
      next.resume();
      await _settle();
      _Jobs._answer(jobs.client.calls.last, {'다': '3'});
      await _settle();
      expect(_saved(next.list!), ['가=1', '다=3']);
    });

    test('marks a card its deck has got since as there already', () async {
      final jobs = _Jobs();
      final deck = await jobs.decks.createDeck('생물');
      await jobs.job.chooseTarget(deck.id);
      await jobs.read([
        {'가': '1', '나': '2'},
      ]);
      await jobs.decks.addCard(
        deck.id,
        front: [const TextContent('가')],
        back: [const TextContent('1')],
      );

      final next = (await jobs.restored())!;
      expect(_saved(next.list!), ['나=2']);
    });

    test('of a build that kept no list, or one it cannot read, has the list '
        'made again from the cards', () async {
      for (final list in <Object?>[
        null,
        {'photos': 1, 'sections': 'another shape'},
        {'photos': 5, 'sections': <Object>[]},
      ]) {
        final jobs = _Jobs();
        await jobs.read([
          {'가': '1'},
        ]);
        final state = jsonDecode(jobs.store.state!) as Map<String, Object?>;
        expect(state['list'], isNotNull, reason: 'the state holds one');
        jobs.store.state = jsonEncode({...state, 'list': list});

        final next = (await jobs.restored())!;
        await _settle();
        expect(_saved(next.list!), ['가=1'], reason: '$list');
        expect(next.reading, isFalse);
      }
    });
  });

  group("a job is its account's alone", () {
    const other = UserId('00000000-0000-4000-8000-00000000000b');

    Future<PhotoImports> imports(_Jobs jobs) async => PhotoImports(
      pdfs: FakePdfSource(),
      client: jobs.client,
      photos: FakePhotoSource(),
      preferences: await _preferences(),
      store: jobs.store,
      decks: jobs.decks,
      refiner: jobs.refiner,
      newId: jobs._newId,
    );

    /// The app's import with [testUser]'s job of two photos, the first read.
    Future<(_Jobs, PhotoImports)> reading() async {
      final jobs = _Jobs();
      final app = await imports(jobs);
      await app.openFor(testUser);
      final job = app.create(testUser, null);
      app.attach(job);
      await job.add([for (var i = 0; i < 2; i++) () async => testPhoto]);
      await _settle();
      _Jobs._answer(jobs.client.calls[0], {'가': '하나'});
      await _settle();
      expect(jobs.store.state, isNotNull);
      return (jobs, app);
    }

    test('a session that ends stops it and hides it, and the same account has '
        'it again', () async {
      final (jobs, app) = await reading();
      final gone = app.openFor(null);
      expect(app.job, isNull);
      await gone;
      expect(jobs.client.calls[1].cancelled, isTrue);
      expect(jobs.store.state, isNotNull);

      await app.openFor(testUser);
      expect(app.job!.paused, isTrue);
      expect(_saved(app.job!.list!), ['가=하나']);
      expect(jobs.client.calls, hasLength(2), reason: 'none sent unasked');
    });

    test('another account does not have it, nor what still arrives for it, '
        'and it is gone from the device', () async {
      final (jobs, app) = await reading();
      await app.openFor(other);
      expect(app.job, isNull);
      expect(jobs.store.state, isNull);
      expect(jobs.store.photos, isEmpty);

      final job = app.create(other, null);
      app.attach(job);
      await job.add([() async => testPhoto]);
      await _settle();
      final before = jobs.store.state;
      _Jobs._answer(jobs.client.calls[1], {'나': '둘'});
      await _settle();
      expect(job.list, isNull);
      expect(jobs.store.state, before);

      _Jobs._answer(jobs.client.calls[2], {'다': '셋'});
      await _settle();
      expect(_saved(job.list!), ['다=셋']);
    });

    test(
      'ending a job leaves what a later one keeps, and forgets its own',
      () async {
        final (jobs, app) = await reading();
        final later = app.create(testUser, null);
        await later.add([() async => testPhoto]);
        await _settle();
        final (state, photos) = (jobs.store.state, {...jobs.store.photos});
        await app.job!.end();
        expect(jobs.store.state, state);
        expect(jobs.store.photos.keys, photos.keys);

        await later.end();
        expect(jobs.store.state, isNull);
        expect(jobs.store.photos, isEmpty);
      },
    );

    test('signing out forgets its photos and cards, a photo still being '
        'prepared included', () async {
      final (jobs, app) = await reading();
      final late = Completer<JpegPhoto>();
      await app.job!.add([() => late.future]);
      await _settle();
      await app.preferences.setString(photoImportFormsKey, '{"deck":{}}');
      await app.forget();
      late.complete(testPhoto);
      await _settle();
      expect(app.job, isNull);
      expect(app.preferences.getString(photoImportFormsKey), isNull);
      expect(jobs.store.state, isNull);
      expect(jobs.store.photos, isEmpty);

      await app.openFor(testUser);
      expect(app.job, isNull);
    });

    test(
      'signing out clears the rest of the account\'s data with it',
      () async {
        final (jobs, app) = await reading();
        final synced = _Synced();
        final data = AccountDataWithPhotoImport(synced, app);
        expect(await data.push(), isTrue);
        await data.clear();
        expect(synced.cleared, isTrue);
        expect(jobs.store.state, isNull);
        expect((app.pdfs as FakePdfSource).forgotten, 1);
      },
    );

    test(
      'PDF files that cannot be forgotten leave nothing else behind',
      () async {
        final (jobs, app) = await reading();
        (app.pdfs as FakePdfSource).refused = StateError('unforeseen');
        final synced = _Synced();
        await expectLater(
          AccountDataWithPhotoImport(synced, app).clear(),
          throwsStateError,
        );
        expect(synced.cleared, isTrue);
        expect(jobs.store.state, isNull);
        expect(jobs.store.photos, isEmpty);
      },
    );

    test('one that cannot be read is forgotten with its photos', () async {
      for (final state in ['{"version":1,"own', '[]', '{"version":2}']) {
        final (jobs, app) = await reading();
        await app.openFor(null);
        expect(jobs.store.photos, isNotEmpty);
        jobs.store.state = state;
        await app.openFor(testUser);
        expect(app.job, isNull);
        expect(jobs.store.state, isNull, reason: state);
        expect(jobs.store.photos, isEmpty, reason: state);
      }
    });

    test('one that names no account is no one\'s and is forgotten', () async {
      final (jobs, app) = await reading();
      await app.openFor(null);
      final state = jsonDecode(jobs.store.state!) as Map<String, Object?>;
      jobs.store.state = jsonEncode(state..remove('owner'));
      await app.openFor(testUser);
      expect(app.job, isNull);
      expect(jobs.store.state, isNull);
      expect(jobs.store.photos, isEmpty);
    });
  });
}

/// The account's other data on the device.
final class _Synced implements AccountData {
  var cleared = false;

  @override
  Future<bool> push() async => true;

  @override
  Future<void> clear() async => cleared = true;
}
