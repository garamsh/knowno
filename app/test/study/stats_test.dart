import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/database/database.dart';
import 'package:knowno/deck/deck.dart';
import 'package:knowno/study/src/analysis_read.dart';
import 'package:knowno/study/src/model.dart';
import 'package:knowno/study/src/rust/api/engine.dart';
import 'package:knowno/study/src/scheduler.dart';
import 'package:knowno/study/src/session.dart';
import 'package:knowno/study/src/stats.dart';
import 'package:knowno/study/src/study_repository.dart';

import 'fixtures.dart';

/// UTC as the device's time zone.
Duration _utc(DateTime _) => Duration.zero;

/// Seoul's time zone, nine hours ahead of UTC.
Duration _seoul(DateTime _) => const Duration(hours: 9);

/// 09:00 UTC on Wednesday 14 October, five hours into the study day.
final _now = DateTime.utc(2026, 10, 14, 9);

StoredAnswer _answer(String card, Answer answer, DateTime at) =>
    (card: CardId(card), answer: answer, at: at, duration: Duration.zero);

const _know = Answer.know;
const _dontKnow = Answer.dontKnow;

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('study days', () {
    test('count the distinct cards answered on each of the last 84 study days, from 04:00 in the device\'s zone', () {
      // Seoul's 04:00 on 14 October is 19:00 UTC on 13 October.
      final days = studyDayCounts(
        [
          _answer('a', _know, DateTime.utc(2026, 10, 13, 18, 59)),
          _answer('a', _know, DateTime.utc(2026, 10, 13, 19)),
          // The same card twice in a day is one card.
          _answer('a', _dontKnow, DateTime.utc(2026, 10, 13, 20)),
          _answer('b', _know, DateTime.utc(2026, 10, 13, 21)),
          // 03:59 on 23 July in Seoul ends 22 July's study day, outside the
          // twelve weeks; 04:00 starts the first of the 84 days.
          _answer('c', _know, DateTime.utc(2026, 7, 22, 18, 59)),
          _answer('d', _know, DateTime.utc(2026, 7, 22, 19)),
        ],
        _now,
        offsetAt: _seoul,
      );

      expect(days, hasLength(84));
      expect(days.first, (date: DateTime.utc(2026, 7, 23), cards: 1));
      expect(days[days.length - 2], (
        date: DateTime.utc(2026, 10, 13),
        cards: 1,
      ));
      expect(days.last, (date: DateTime.utc(2026, 10, 14), cards: 2));
      expect(days.fold(0, (sum, day) => sum + day.cards), 4);
    });

    test('a heatmap cell is level 0 without a card, then 1 to 3 by the third of the busiest day it falls in', () {
      expect(
        [
          for (final cards in [0, 1, 4, 5, 8, 9, 12]) heatLevel(cards, 12),
        ],
        [0, 1, 1, 2, 2, 3, 3],
      );
      expect(heatLevel(1, 1), 3);
    });

    test('the best streak is the longest run of study days with an answer, from 04:00', () {
      final best = bestStreak([
        DateTime.utc(2026, 10, 1, 9),
        DateTime.utc(2026, 10, 2, 9),
        DateTime.utc(2026, 10, 3, 9),
        // 03:59 on 5 October ends 4 October's study day: a fourth day in a row.
        DateTime.utc(2026, 10, 5, 3, 59),
        // Control: after a gap, a run of two.
        DateTime.utc(2026, 10, 9, 4),
        DateTime.utc(2026, 10, 10, 9),
      ], offsetAt: _utc);

      expect(best, 4);
      expect(bestStreak(const [], offsetAt: _utc), 0);
    });
  });

  group('read from the device', () {
    late Scheduler scheduler;
    setUpAll(() async => scheduler = await Scheduler.load());

    test('counts every stored answer, a deleted card\'s included, in the days and the streaks, and only live cards among the cards', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      var ids = 0;
      final cards = DeckRepository(
        db,
        clock: () => DateTime.utc(2026, 9, 1),
        newId: () => 'id${ids++}',
      );
      final repository = StudyRepository(db, newId: () => 'review${ids++}');
      final deck = await cards.createDeck('French');
      final names = <String, CardId>{};
      for (final name in ['a', 'b', 'gone']) {
        final saved = await cards.addCard(
          deck.id,
          front: [TextContent(name)],
          back: [TextContent(name)],
        );
        names[name] = switch (saved) {
          CardSaved(:final card) => card.id,
          DuplicateFront() => fail('the setup saved a duplicate'),
        };
      }
      Future<void> store(String name, List<(Answer, DateTime)> answers) async {
        final card = names[name]!;
        final reviews = [
          for (final (answer, at) in answers)
            Review(
              id: repository.newReviewId(),
              cardId: card,
              answer: answer,
              reviewedAt: at,
              duration: Duration.zero,
              fuzzFactor: FuzzFactor.draw(FirstDraw()),
            ),
        ];
        await repository.record(
          card,
          reviews,
          scheduler.fold,
          at: answers.last.$2,
        );
      }

      final tenth = DateTime.utc(2026, 10, 10, 9);
      final thirteenth = DateTime.utc(2026, 10, 13, 9);
      await store('a', [(_know, tenth), (_know, thirteenth)]);
      await store('b', [(_know, tenth), (_dontKnow, thirteenth)]);
      await store('gone', [(_know, tenth), (_know, thirteenth)]);
      await cards.deleteCard(names['gone']!);

      Future<AnalysisRead> read() async => readAnalysis(
        [(await cards.watchDecks().first).single],
        cards: cards,
        repository: repository,
        scheduler: scheduler,
        now: _now,
        offsetAt: _utc,
      );
      final before = await read();

      expect(_studied(before), [
        (DateTime.utc(2026, 10, 10), 3),
        (DateTime.utc(2026, 10, 13), 3),
      ]);
      expect((before.streak, before.bestStreak), (1, 1));
      // The deleted card keeps its answers, but not its place among the cards.
      expect(before.cards.keys, unorderedEquals([names['a'], names['b']]));
      expect(before.analysis.reviewed, 2);
      expect(before.notes[deck.id]!.progress.total, 2);

      // b, answered "Don't know" yesterday, is due today.
      final session = StudySession(
        decks: DeckSelection(deck.id),
        cards: cards,
        repository: repository,
        scheduler: scheduler,
        clock: () => _now,
        random: FirstDraw(),
        onFailure: (failure) => fail('unexpected $failure'),
        offsetAt: _utc,
      );
      addTearDown(session.dispose);
      await untilLoaded(session);
      session.answer(_know);
      await session.settled;
      expect(session.state, isA<SessionComplete>());
      final studied = await read();

      // Control: the session's stored answer is counted.
      expect(_studied(studied).last, (DateTime.utc(2026, 10, 14), 1));
      expect((studied.streak, studied.bestStreak), (2, 2));
    });
  });
}

List<(DateTime, int)> _studied(AnalysisRead read) => [
  for (final MapEntry(key: date, value: day) in read.analysis.studied.entries)
    (date, day.cards),
];
