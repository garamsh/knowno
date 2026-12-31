import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/database/database.dart';
import 'package:knowno/deck/deck.dart';
import 'package:knowno/study/src/model.dart';
import 'package:knowno/study/src/rust/api/engine.dart' show Answer;
import 'package:knowno/study/src/scheduler.dart';
import 'package:knowno/study/src/session.dart';
import 'package:knowno/study/src/study_repository.dart';

import 'fixtures.dart';

// The memory and due time after each answer, on the shared fixture
// supabase/fixtures/study-day/same-answers.json, which
// web/src/features/study/__tests__/same-answers.test.ts reads too. Its values
// were read from the app before the day's goal and order changed (ADR 0366):
// the same answers must go on giving them.

/// [value] read as a value of the type asked for.
T _as<T>(Object? value) => switch (value) {
  final T typed => typed,
  _ => throw FormatException('expected $T, found $value'),
};

typedef _Json = Map<String, Object?>;

DateTime _time(Object? value) => DateTime.parse(_as<String>(value));

Duration _utc(DateTime _) => Duration.zero;

/// Fails unless [state] is the one [expected] holds: its due time to the
/// second, its memory to what the platforms' arithmetic may differ by.
void _expectState(CardState state, _Json expected) {
  Matcher near(String part) => switch (expected[part]) {
    final double value => closeTo(value, value * 1e-9),
    final absent => equals(absent),
  };
  expect(state.due, _time(expected['due']));
  expect(state.lastReview, _time(expected['at']));
  expect(state.stability, near('stability'));
  expect(state.stabilityFast, near('stabilityFast'));
  expect(state.difficulty, near('difficulty'));
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Scheduler scheduler;
  late AppDatabase db;
  late StudyRepository study;
  late DateTime now;
  setUpAll(() async => scheduler = await Scheduler.load());
  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    var ids = 0;
    study = StudyRepository(db, newId: () => 'review${ids++}');
  });
  tearDown(() => db.close());

  final cases = _as<List<Object?>>(
    jsonDecode(
      File('../supabase/fixtures/study-day/same-answers.json')
          .readAsStringSync(),
    ),
  );

  Future<void> storeCard(String name) async {
    final at = DateTime.utc(2025);
    await db
        .into(db.decks)
        .insertOnConflictUpdate(
          DecksCompanion.insert(
            id: 'deck',
            name: 'French',
            createdAt: at,
            updatedAt: at,
          ),
        );
    await DeckRepository(db, clock: () => at, newId: () => name).addCard(
      const DeckId('deck'),
      front: [TextContent(name)],
      back: [TextContent(name)],
    );
  }

  Future<StudySession> open() async {
    final session = StudySession(
      decks: DeckSelection(const DeckId('deck')),
      cards: DeckRepository(db, clock: () => now, newId: () => 'unused'),
      repository: study,
      scheduler: scheduler,
      clock: () => now,
      random: FirstDraw(),
      onFailure: (failure) => fail('unexpected $failure'),
      offsetAt: _utc,
    );
    addTearDown(session.dispose);
    // Runs before the database closes: the writes still queued need it.
    addTearDown(() => session.settled);
    await untilLoaded(session);
    return session;
  }

  for (final spec in cases.map(_as<_Json>)) {
    test(_as<String>(spec['name']), () async {
      final answers = _as<List<Object?>>(spec['answers'])
          .map(_as<_Json>)
          .toList();
      final states = await scheduler.history(
        [
          for (final (index, answer) in answers.indexed)
            ReviewRow(
              id: 'review$index',
              cardId: 'card',
              rating: ratingOf(
                _as<bool>(answer['known']) ? Answer.know : Answer.dontKnow,
              ),
              reviewedAt: _time(answer['at']),
              durationMs: 0,
              fuzzFactor: _as<double?>(answer['fuzz']),
              updatedAt: _time(answer['at']),
              dirty: false,
            ),
        ],
        [
          for (final [since, model] in _as<List<Object?>>(
            spec['models'],
          ).map(_as<List<Object?>>))
            ScheduleModelRow(since: _time(since), model: _as<int>(model)),
        ],
      );
      expect(states, hasLength(answers.length));
      for (final (index, answer) in answers.indexed) {
        _expectState(states[index], answer);
      }
    });
  }

  test('opening a session, in the day or later, changes no answer and no '
      "card's due time", () async {
    for (final name in ['due', 'ahead', 'new']) {
      await storeCard(name);
    }
    for (final (name, at) in [
      ('due', DateTime.utc(2026, 10, 1, 9)),
      ('ahead', DateTime.utc(2026, 10, 14, 8)),
    ]) {
      await study.record(
        CardId(name),
        [
          Review(
            id: study.newReviewId(),
            cardId: CardId(name),
            answer: Answer.know,
            reviewedAt: at,
            duration: Duration.zero,
            fuzzFactor: FuzzFactor.draw(FirstDraw()),
          ),
        ],
        scheduler.fold,
        at: at,
      );
    }
    Future<(List<ReviewRow>, List<CardMemoryRow>)> rows() async => (
      await db.select(db.reviews).get(),
      await db.select(db.cardMemories).get(),
    );
    final (reviews, memories) = await rows();
    expect((reviews.length, memories.length), (2, 2));

    for (final at in [
      DateTime.utc(2026, 10, 14, 9),
      DateTime.utc(2026, 10, 15, 9),
      DateTime.utc(2026, 12, 1, 9),
    ]) {
      now = at;
      await (await open()).settled;
      final (reviewsAfter, memoriesAfter) = await rows();
      expect(reviewsAfter, reviews);
      expect(memoriesAfter, memories);
    }
  });
}
