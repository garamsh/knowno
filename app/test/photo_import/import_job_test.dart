import 'dart:convert';
import 'dart:ui';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/database/database.dart';
import 'package:knowno/deck/deck.dart';
import 'package:knowno/photo_import/photo_import.dart';
import 'package:knowno/photo_import/src/import_job.dart';
import 'package:knowno/photo_import/src/import_list.dart';
import 'package:knowno/refinement/refinement.dart';

import 'fakes.dart';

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
    target: null,
    origin: PhotoOrigin.album,
    client: client,
    store: store,
    decks: decks,
    forms: SectionForms({}),
    refiner: refiner,
    newId: _newId,
  );

  ImportList get list => job.list!;

  Future<ImportJob?> restored() => ImportJob.restore(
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
      expect(jobs.job.refining!.total, 250);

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

    test(
      'stopped, or its photo replaced, its late answer changes nothing',
      () async {
        final jobs = _Jobs();
        await jobs.read([
          {'가': '1'},
        ]);
        for (final stop in [
          jobs.job.stopRefining,
          () => jobs.job.replace([() async => testPhoto], PhotoOrigin.album),
        ]) {
          final list = jobs.list;
          final done = jobs.job.refine(const MakeEasier());
          await _settle();
          stop();
          expect(jobs.job.refining, isNull);
          await _settle();
          expect(jobs.refiner.calls.last.cancelled, isTrue);
          await jobs.answer(Refinement(changed: {0: _cells('가', '하나')}));
          await done;
          expect(_saved(list), ['가=1']);
          expect(jobs.job.refined, isNull);
        }
      },
    );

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

  group('a closed app', () {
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
}
