import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/deck/deck.dart';
import 'package:knowno/photo_import/photo_import.dart';
import 'package:knowno/photo_import/src/import_list.dart';
import 'package:knowno/photo_import/src/import_list_json.dart';
import 'package:knowno/photo_import/src/import_refinement.dart';
import 'package:knowno/refinement/refinement.dart';

import 'fakes.dart';

CandidateCard _note(
  String front, {
  String topic = '생물',
  CardType type = CardType.concept,
}) => CandidateCard(front: front, answer: '$front 뜻', topic: topic, type: type);

List<Cell> _cells(String front, [String? back]) => [
  TextCell(front: front, back: back ?? '$front 뜻'),
];

/// Every card the list makes, left out ones in brackets.
List<String> _reads(ImportList list) => [
  for (final section in list.sections)
    for (final row in section.rows)
      for (final cells in row.cards(section.form))
        switch (sidesOf(cells)) {
          (:final front, :final back) =>
            switch ('${plainText(front)}=${plainText(back)}') {
              final text => list.isIncluded(row) ? text : '[$text]',
            },
        },
];

ImportRow _row(ImportList list, String front) =>
    list.rows.firstWhere((row) => row.front == front);

/// Applies [answer] to every included card of [list], as they were sent
/// before [meanwhile].
ImportRefinement _apply(
  ImportList list,
  Refinement answer, {
  int? photo,
  void Function()? meanwhile,
}) {
  final sent = ImportRefinement.cardsOf(
    list,
    list.rows.where(list.isIncluded).toList(),
  );
  meanwhile?.call();
  return ImportRefinement(list, const MakeShorter())
    ..apply(answer, sent, photo: photo);
}

void main() {
  test('changed cards read anew in their place, a split one followed by its '
      'further cards in their order, and the undo puts every one back', () {
    final list = ImportList([_note('가'), _note('나'), _note('다')], const {});
    final before = _reads(list);

    final done = _apply(
      list,
      Refinement(
        changed: {0: _cells('가', '쉬운 가'), 1: _cells('나 1')},
        added: [
          (from: 1, cells: _cells('나 2')),
          (from: null, cells: _cells('라')),
          (from: 1, cells: _cells('나 3')),
        ],
        notDone: {2},
      ),
    );

    expect(_reads(list), [
      '가=쉬운 가',
      '나 1=나 1 뜻',
      '나 2=나 2 뜻',
      '나 3=나 3 뜻',
      '다=다 뜻',
      '라=라 뜻',
    ]);
    expect(done.changed.map((row) => row.front), ['가', '나 1']);
    expect(done.added.map((row) => row.front), ['나 2', '나 3', '라']);
    expect(done.notDone, 1);
    expect(done.overtaken, 0);
    done.undo();
    expect(_reads(list), before);
  });

  test('a card to take out is left out where it stands, until the undo', () {
    final list = ImportList([_note('가'), _note('나')], const {});

    final done = _apply(list, const Refinement(removed: {0}));

    expect(_reads(list), ['[가=가 뜻]', '나=나 뜻']);
    expect(done.didChange, isTrue);
    done.undo();
    expect(_reads(list), ['가=가 뜻', '나=나 뜻']);
    expect(_row(list, '가').included, isNull, reason: 'as it was');
  });

  test('of a word made both ways, one card changes and the other stays', () {
    final list = ImportList([
      word(front: 'big', meaning: '크다'),
      word(front: 'small', meaning: '작다'),
    ], const {});
    list.sections.single.form = const VocabularyForm(direction: Direction.both);
    final before = _reads(list);

    final done = _apply(
      list,
      Refinement(changed: {1: _cells('크다', 'big, large')}),
    );

    expect(_reads(list), ['big=크다', '크다=big, large', 'small=작다', '작다=small']);
    expect(list.rows, hasLength(3));
    done.undo();
    expect(_reads(list), before);
  });

  test("the form of a refined card's section no longer turns it", () {
    final list = ImportList([_note('가'), _note('나')], const {});
    _apply(list, Refinement(changed: {0: _cells('가', '쉬운 가')}));

    list.sections.single.form = const NoteForm(swapped: true);

    expect(_reads(list), ['가=쉬운 가', '나 뜻=나']);
  });

  group('while the answer is waited for', () {
    final answer = Refinement(
      changed: {0: _cells('가', '쉬운 가'), 1: _cells('나', '쉬운 나')},
      added: [(from: 0, cells: _cells('가 2'))],
    );

    test('a card the user edited keeps the edit, and the rest change', () {
      final list = ImportList([_note('가'), _note('나')], const {});

      final done = _apply(
        list,
        answer,
        meanwhile: () => _row(list, '가').answer = '내가 쓴 뜻',
      );

      expect(_reads(list), ['가=내가 쓴 뜻', '나=쉬운 나']);
      expect(done.overtaken, 1);
      done.undo();
      expect(_reads(list), ['가=내가 쓴 뜻', '나=나 뜻']);
    });

    test('a card left out stays so, and one the list no longer holds is passed '
        'over', () {
      final list = ImportList([_note('가'), _note('나')], const {});

      final done = _apply(
        list,
        answer,
        meanwhile: () {
          _row(list, '가').included = false;
          list.sections.single.rows.removeLast();
        },
      );

      expect(_reads(list), ['[가=쉬운 가]', '[가 2=가 2 뜻]']);
      expect(done.overtaken, 1);
    });

    test("a section's form turned keeps its cards as turned", () {
      final list = ImportList([_note('가'), _note('나')], const {});

      final done = _apply(
        list,
        answer,
        meanwhile: () =>
            list.sections.single.form = const NoteForm(swapped: true),
      );

      expect(_reads(list), ['가 뜻=가', '나 뜻=나']);
      expect(done.didChange, isFalse);
      expect(done.overtaken, 2);
    });
  });

  test('the undo keeps what the user did to other cards since, and whether a '
      'refined one is left out', () {
    final list = ImportList([_note('가'), _note('나'), _note('다')], const {});
    final done = _apply(
      list,
      Refinement(changed: {0: _cells('가', '쉬운 가'), 1: _cells('나', '쉬운 나')}),
    );

    _row(list, '가').included = false;
    _row(list, '다').answer = '내가 쓴 뜻';
    done.undo();

    expect(_reads(list), ['[가=가 뜻]', '나=나 뜻', '다=내가 쓴 뜻']);
  });

  test("cards made of a photo go to the end of its own rows, before a later "
      "photo's and not among its identify cards", () {
    final list = ImportList([
      _note('가'),
      _note('판별', type: CardType.identify),
    ], const {})..addPhoto([_note('나')]);

    final done = _apply(
      list,
      Refinement(added: [(from: null, cells: _cells('새 카드'))]),
      photo: 0,
    );

    expect(_reads(list), ['가=가 뜻', '새 카드=새 카드 뜻', '[판별=판별 뜻]', '나=나 뜻']);
    done.undo();
    expect(list.rows, hasLength(3));
  });

  test('a refined card is saved as it reads, its table drawn whole', () {
    final table = decodeCells(
      jsonEncode([
        {
          'type': 'table',
          'payload': {
            'columns': ['막', '물'],
            'rows': [
              ['반투막', '지남'],
            ],
            'blanks': [
              {'row': 0, 'column': 1},
            ],
          },
        },
      ]),
    );
    final list = ImportList([_note('가')], const {});
    _apply(list, Refinement(changed: {0: table}));

    expect(list.toImport().single.cells, table);
    expect(list.rows.single.wholeFront, isNotNull);
    expect(list.cardCount, 1);
  });

  group('kept on the device', () {
    /// [list] written and read back, over the [cards] of its photos.
    ImportList? kept(ImportList list, List<List<CandidateCard>> cards) {
      var ids = 0;
      return decodeImportList(
        jsonDecode(
          jsonEncode(
            encodeImportList(
              list,
              cardsOf: (photo) => cards[photo],
              newId: () => 'b${ids++}',
            ),
          ),
        ),
        cards: cards,
        existingKeys: list.existingKeys,
      );
    }

    test('every row comes back as the user left it: edits, senses, forms, '
        'checks and refined cards', () {
      final first = [
        word(front: 'big', meaning: '크다', partOfSpeech: '[형]'),
        const CandidateCard(
          front: 'run',
          answer: '',
          topic: 'Page',
          kind: CardKind.vocabulary,
          senses: [
            CardSense(labels: [], meaning: '달리다'),
            CardSense(labels: [], meaning: '운영하다', examples: ['run a shop']),
          ],
        ),
        word(front: 'small', meaning: '작다'),
      ];
      final second = [
        _note('가'),
        _note('나'),
        _note('판별', type: CardType.identify),
      ];
      final list = ImportList(first, const {})..addPhoto(second);
      list.sections.first.form = const VocabularyForm(
        direction: Direction.backward,
        showPos: false,
      );
      final run = _row(list, 'run');
      run.senses.insert(0, run.senses.removeLast()..meaning = '꾸리다');
      run.senses.last.kept = false;
      _row(list, 'small').included = false;
      _row(list, '가').answer = '내가 쓴 뜻';
      _row(list, '판별').included = true;
      _apply(
        list,
        Refinement(
          changed: {3: _cells('나', '쉬운 나')},
          added: [(from: 3, cells: _cells('나 2'))],
        ),
      );
      final before = _reads(list);
      expect(before, [
        '크다=big',
        '꾸리다=run',
        '[작다=small]',
        '가=내가 쓴 뜻',
        '나=쉬운 나',
        '나 2=나 2 뜻',
        '판별=판별 뜻',
      ]);

      final back = kept(list, [first, second])!;

      expect(_reads(back), before);
      expect(back.photoCount, 2);
      expect(back.sections.map((section) => section.photo), [0, 1, 1]);
      _row(back, 'run').senses.last.kept = true;
      expect(
        plainText(
          sidesOf(_row(back, 'run').cards(const VocabularyForm()).single).back,
        ),
        contains('달리다'),
        reason: 'a sense left out can be put back',
      );
      expect(_row(back, 'run').senses.first.examples, ['run a shop']);
    });

    test(
      'a list that does not match its photos, or another shape, is none',
      () {
        final list = ImportList([_note('가')], const {});
        expect(
          kept(list, [
            [list.rows.single.sources.single],
          ]),
          isNotNull,
        );
        final json = encodeImportList(
          list,
          cardsOf: (_) => list.rows.single.sources,
          newId: () => 'b',
        );
        for (final (cards, state) in [
          (const <List<CandidateCard>>[[]], json),
          (const <List<CandidateCard>>[], json),
          ([list.rows.single.sources], {...json, 'sections': 3}),
          ([list.rows.single.sources], null),
        ]) {
          expect(
            decodeImportList(state, cards: cards, existingKeys: const {}),
            isNull,
            reason: '$state',
          );
        }
      },
    );
  });
}
