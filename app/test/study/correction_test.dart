import 'dart:math';

import 'package:drift/drift.dart' show OrderingTerm, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/database/database.dart';
import 'package:knowno/deck/deck.dart';
import 'package:knowno/study/src/model.dart';
import 'package:knowno/study/src/rust/api/engine.dart';
import 'package:knowno/study/src/scheduler.dart';
import 'package:knowno/study/src/session.dart';
import 'package:knowno/study/src/study_repository.dart';

import 'fixtures.dart';

int _seconds(DateTime time) => time.millisecondsSinceEpoch ~/ 1000;

/// The engine's own answer for a card with [history], asked through the bridge
/// directly. Each review is fuzzed by [fuzzFactor], the factor [FirstDraw]
/// draws, or by its own where it has one.
Future<Schedule> _engine(
  List<(Answer, DateTime)> history, {
  double? fuzzFactor = 0,
}) async => (await schedule(
  history: [
    for (final (answer, at) in history)
      FuzzedReviewRecord(
        answer: answer,
        at: _seconds(at),
        fuzzFactor: fuzzFactor,
      ),
  ],
  changes: const [],
))!;

void _expectStored(CardState? stored, Schedule expected) {
  final memory = expected.memory as MemoryParts_Fsrs7;
  expect(stored, isNotNull);
  expect(stored!.stability, memory.stability);
  expect(stored.stabilityFast, memory.stabilityFast);
  expect(stored.difficulty, memory.difficulty);
  expect(_seconds(stored.lastReview), memory.lastReview);
  expect(_seconds(stored.due), expected.due);
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late Scheduler scheduler;
  setUpAll(() async => scheduler = await Scheduler.load());

  test('a toggled answer, either way and repeatedly, reschedules its card by replaying every answer it has had', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final firstSeen = DateTime.utc(2026, 10, 1, 9);
    var now = DateTime.utc(2026, 10, 14, 9);
    var ids = 0;
    final cards = DeckRepository(
      db,
      clock: () => firstSeen,
      newId: () => 'id${ids++}',
    );
    final repository = StudyRepository(db, newId: () => 'review${ids++}');
    final deck = await cards.createDeck('French');
    final added = <CardId>[];
    for (final word in ['chat', 'chien', 'oiseau', 'poisson']) {
      final saved = await cards.addCard(
        deck.id,
        front: [TextContent(word)],
        back: [TextContent(word)],
      );
      added.add(switch (saved) {
        CardSaved(:final card) => card.id,
        DuplicateFront() => fail('the deck held no duplicate'),
      });
    }
    // Missed, so it is due the next day: one card due after a longer interval
    // is a backlog, which pauses the new cards.
    final due = added.first;
    await repository.record(
      due,
      [
        Review(
          id: repository.newReviewId(),
          cardId: due,
          answer: Answer.dontKnow,
          reviewedAt: firstSeen,
          duration: const Duration(seconds: 2),
          fuzzFactor: FuzzFactor.draw(FirstDraw()),
        ),
      ],
      scheduler.fold,
      at: DateTime.utc(2026, 9, 1),
    );
    final before = (await repository.statesOf([due]))[due]!;
    expect(before.due.isAfter(now), isFalse, reason: 'the card must be due');

    final failures = <Object>[];
    final session = StudySession(
      decks: DeckSelection(deck.id),
      cards: cards,
      repository: repository,
      scheduler: scheduler,
      clock: () => now,
      random: FirstDraw(),
      onFailure: failures.add,
    );
    addTearDown(session.dispose);
    await untilLoaded(session);

    // The due card first, then the new cards; its Don't know brings it back
    // after the three new cards. Known six hours on, it is next due in over
    // 30 minutes, which completes the session.
    final times = <DateTime>[];
    for (final (answer, after) in const [
      (Answer.dontKnow, Duration(minutes: 1)),
      (Answer.know, Duration(minutes: 1)),
      (Answer.know, Duration(minutes: 1)),
      (Answer.know, Duration(minutes: 1)),
      (Answer.know, Duration(hours: 6)),
    ]) {
      now = now.add(after);
      times.add(now);
      session
        ..goOn()
        ..answer(answer);
    }
    await session.settled;
    final finished = session.state as SessionAllSeen;
    expect(
      [for (final card in finished.previous) card.card.id],
      [due, added[1], added[2], added[3], due],
    );
    final others = await repository.statesOf(added.sublist(1));

    // Control: the stored state before any toggle is the same replay.
    _expectStored(
      (await repository.statesOf([due]))[due],
      await _engine([
        (Answer.dontKnow, firstSeen),
        (Answer.dontKnow, times[0]),
        (Answer.know, times[4]),
      ]),
    );

    final toggles = [
      // The first answer, which a re-show follows.
      (0, [(Answer.know, times[0]), (Answer.know, times[4])]),
      (0, [(Answer.dontKnow, times[0]), (Answer.know, times[4])]),
      // The last answer, which reopens the session.
      (4, [(Answer.dontKnow, times[0]), (Answer.dontKnow, times[4])]),
      (0, [(Answer.know, times[0]), (Answer.dontKnow, times[4])]),
    ];
    for (final (position, history) in toggles) {
      session.toggle(position);
      await session.settled;
      _expectStored(
        (await repository.statesOf([due]))[due],
        await _engine([(Answer.dontKnow, firstSeen), ...history]),
      );
    }

    // Each of the card's session reviews holds its current answer, at its
    // original time; no review was added.
    final reviews =
        await (db.select(db.reviews)
              ..where((review) => review.cardId.equals(due.value))
              ..orderBy([(review) => OrderingTerm.asc(review.reviewedAt)]))
            .get();
    expect(
      [
        for (final review in reviews)
          (review.rating, _seconds(review.reviewedAt)),
      ],
      [
        ('again', _seconds(firstSeen)),
        ('good', _seconds(times[0])),
        ('again', _seconds(times[4])),
      ],
    );
    // No other card changed.
    expect(await repository.statesOf(added.sublist(1)), others);

    // A new card's toggle replays from no state.
    session.toggle(1);
    await session.settled;
    _expectStored(
      (await repository.statesOf([added[1]]))[added[1]],
      await _engine([(Answer.dontKnow, times[1])]),
    );
    expect(failures, isEmpty);
  });

  test('toggling an answer twice gives back the state it was first scheduled with, its review keeping the fuzz factor drawn when it was given', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final lastSeen = DateTime.utc(2026, 9, 14, 9);
    var now = DateTime.utc(2026, 10, 14, 9);
    var ids = 0;
    final cards = DeckRepository(
      db,
      clock: () => lastSeen,
      newId: () => 'id${ids++}',
    );
    final repository = StudyRepository(db, newId: () => 'review${ids++}');
    final deck = await cards.createDeck('French');
    final card = switch (await cards.addCard(
      deck.id,
      front: [TextContent('chat')],
      back: [TextContent('cat')],
    )) {
      CardSaved(:final card) => card.id,
      DuplicateFront() => fail('the deck held no duplicate'),
    };
    // A card learnt well enough that a "Know" schedules it weeks out, where
    // the fuzz range spans several days.
    final learnt = [
      for (final days in [30, 29, 24, 0])
        (Answer.know, lastSeen.subtract(Duration(days: days))),
    ];
    await repository.record(
      card,
      [
        for (final (answer, at) in learnt)
          Review(
            id: repository.newReviewId(),
            cardId: card,
            answer: answer,
            reviewedAt: at,
            duration: const Duration(seconds: 2),
            fuzzFactor: FuzzFactor.draw(FirstDraw()),
          ),
      ],
      scheduler.fold,
      at: DateTime.utc(2026, 9, 1),
    );
    now = (await repository.statesOf([card]))[card]!.due;

    final failures = <Object>[];
    final session = StudySession(
      decks: DeckSelection(deck.id),
      cards: cards,
      repository: repository,
      scheduler: scheduler,
      clock: () => now,
      random: Random(1),
      onFailure: failures.add,
    );
    addTearDown(session.dispose);
    await untilLoaded(session);

    now = now.add(const Duration(minutes: 1));
    session
      ..goOn()
      ..answer(Answer.know);
    await session.settled;
    final answered = (await repository.statesOf([card]))[card];
    final stored = await (db.select(
      db.reviews,
    )..where((review) => review.reviewedAt.equals(now))).getSingle();
    final factor = stored.fuzzFactor!;
    // Only the last review's factor moves the due time.
    final history = [...learnt, (Answer.know, now)];
    final fuzzed = await _engine(history, fuzzFactor: factor);
    _expectStored(answered, fuzzed);
    // The factor took effect: unfuzzed, the card falls due on another day.
    final unfuzzed = await _engine(history, fuzzFactor: null);
    expect(unfuzzed.due, isNot(fuzzed.due));

    session.toggle(0);
    await session.settled;
    // Control: one toggle changes the stored state.
    expect((await repository.statesOf([card]))[card], isNot(answered));

    session.toggle(0);
    await session.settled;
    expect((await repository.statesOf([card]))[card], answered);
    final rewritten = await (db.select(
      db.reviews,
    )..where((review) => review.id.equals(stored.id))).getSingle();
    expect(rewritten.fuzzFactor, factor);
    expect(failures, isEmpty);
  });

  test('re-deciding an answer to the other one reschedules its card by the same replay, and to the one it has changes nothing', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final created = DateTime.utc(2026, 10, 1, 9);
    var now = DateTime.utc(2026, 10, 14, 9);
    var ids = 0;
    final cards = DeckRepository(
      db,
      clock: () => created,
      newId: () => 'id${ids++}',
    );
    final repository = StudyRepository(db, newId: () => 'review${ids++}');
    final deck = await cards.createDeck('French');
    final added = <CardId>[];
    for (final word in ['chat', 'chien']) {
      final saved = await cards.addCard(
        deck.id,
        front: [TextContent(word)],
        back: [TextContent(word)],
      );
      added.add(switch (saved) {
        CardSaved(:final card) => card.id,
        DuplicateFront() => fail('the deck held no duplicate'),
      });
    }

    final failures = <Object>[];
    final session = StudySession(
      decks: DeckSelection(deck.id),
      cards: cards,
      repository: repository,
      scheduler: scheduler,
      clock: () => now,
      random: FirstDraw(),
      onFailure: failures.add,
    );
    addTearDown(session.dispose);
    await untilLoaded(session);

    final times = <DateTime>[];
    for (final _ in added) {
      now = now.add(const Duration(minutes: 1));
      times.add(now);
      session
        ..goOn()
        ..answer(Answer.know);
    }
    await session.settled;
    final card = (session.state as SessionAllSeen).previous.first.card.id;
    final stored = (await repository.statesOf([card]))[card];
    _expectStored(stored, await _engine([(Answer.know, times[0])]));

    // To the answer it already has: nothing is rewritten.
    session.redecide(0, Answer.know);
    await session.settled;
    expect((await repository.statesOf([card]))[card], stored);

    session.redecide(0, Answer.dontKnow);
    await session.settled;
    _expectStored(
      (await repository.statesOf([card]))[card],
      await _engine([(Answer.dontKnow, times[0])]),
    );
    final review = await (db.select(
      db.reviews,
    )..where((review) => review.cardId.equals(card.value))).getSingle();
    expect(review.rating, 'again');
    expect(failures, isEmpty);
  });
}
