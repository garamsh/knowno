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

// When a card answered today is shown again, on the shared fixture
// supabase/fixtures/study-day/reshow.json, which
// web/src/features/study/__tests__/reshow-fixture.test.ts reads too, so the
// phone and the web show the same cards in the same order.

/// [value] read as a value of the type asked for.
T _as<T>(Object? value) => switch (value) {
  final T typed => typed,
  _ => throw FormatException('expected $T, found $value'),
};

typedef _Json = Map<String, Object?>;

Duration _utc(DateTime _) => Duration.zero;

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;
  late Scheduler scheduler;
  late StudyRepository study;
  late DateTime now;
  setUpAll(() async => scheduler = await Scheduler.load());
  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    var ids = 0;
    study = StudyRepository(db, newId: () => 'review${ids++}');
  });
  tearDown(() => db.close());

  /// Stores a new card for each of [names], each its own id.
  Future<void> store(List<String> names) async {
    final at = DateTime.utc(2026, 9);
    await db
        .into(db.decks)
        .insert(
          DecksCompanion.insert(
            id: 'deck',
            name: 'French',
            createdAt: at,
            updatedAt: at,
          ),
        );
    for (final (index, name) in names.indexed) {
      await DeckRepository(
        db,
        clock: () => at.add(Duration(minutes: index)),
        newId: () => name,
      ).addCard(
        const DeckId('deck'),
        front: [TextContent(name)],
        back: [TextContent(name)],
      );
    }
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

  String? current(StudySession session) => switch (session.state) {
    SessionStudying(:final current) => current.id.value,
    _ => null,
  };

  final cases = _as<List<Object?>>(
    jsonDecode(
      File('../supabase/fixtures/study-day/reshow.json').readAsStringSync(),
    ),
  );
  for (final day in cases.map(_as<_Json>)) {
    test(_as<String>(day['name']), () async {
      final answered = _as<List<Object?>>(day['answered'])
          .map(_as<_Json>)
          .toList();
      await store([
        ..._as<List<Object?>>(day['new']).map(_as<String>),
        for (final card in answered) _as<String>(card['card']),
      ]);
      if (day['model'] == 'fsrs6') {
        await db
            .into(db.scheduleModels)
            .insert(
              ScheduleModelsCompanion.insert(
                since: DateTime.utc(2026),
                model: 6,
              ),
            );
      }
      if (day['minutes'] case final int minutes) {
        await study.setDailyMinutes(minutes, at: DateTime.utc(2026, 9));
      }
      for (final card in answered) {
        final id = CardId(_as<String>(card['card']));
        final answers = _as<List<Object?>>(card['answers'])
            .map(_as<List<Object?>>)
            .toList();
        await study.record(
          id,
          [
            for (final (index, [at, known, ...took]) in answers.indexed)
              Review(
                id: ReviewId('${id.value} $index'),
                cardId: id,
                answer: _as<bool>(known) ? Answer.know : Answer.dontKnow,
                reviewedAt: DateTime.parse(_as<String>(at)),
                duration: Duration(seconds: _as<int>(took.firstOrNull ?? 0)),
                fuzzFactor: FuzzFactor.draw(FirstDraw()),
              ),
          ],
          scheduler.fold,
          at: DateTime.parse(_as<String>(answers.last.first)),
        );
      }
      now = DateTime.parse(_as<String>(day['now']));
      final session = await open();
      final shown = [current(session)];
      for (final step in _as<List<Object?>>(
        day['steps'],
      ).map(_as<List<Object?>>)) {
        now = now.add(Duration(seconds: _as<int>(step.first)));
        // A number in place of the answer is the position of one changed.
        switch (step.last) {
          case final int position:
            session.toggle(position);
          case final known:
            session.answer(_as<bool>(known) ? Answer.know : Answer.dontKnow);
        }
        shown.add(current(session));
      }
      expect(shown, day['shows']);
      final done = switch (session.state) {
        SessionStudying(:final progress) => progress.done,
        SessionComplete(:final progress) => progress.done,
        final state => fail('unexpected $state'),
      };
      expect(done, day['done']);
    });
  }

  test('a known card comes back once its time has passed, with no answer '
      'given since', () async {
    await store(['card']);
    now = DateTime.utc(2026, 10, 14, 8);
    final first = await open();
    first.answer(Answer.dontKnow);
    now = now.add(const Duration(minutes: 5));
    first.answer(Answer.know);
    await first.settled;
    expect(current(first), isNull);

    now = now.add(const Duration(minutes: 15));
    expect(current(await open()), isNull);
    now = now.add(const Duration(minutes: 42));
    expect(current(await open()), 'card');
  });

  test('past today\'s cards, a card missed and then known does not come back, '
      'and their answers\' time leaves the day\'s minutes for a card known '
      'today', () async {
    await store([for (var i = 10; i < 60; i++) 'c$i']);
    await study.setDailyMinutes(5, at: DateTime.utc(2026, 9));
    now = DateTime.utc(2026, 10, 14, 8);
    var session = await open();

    // The day's first card is missed, then known, which holds it for nearly
    // an hour.
    session.answer(Answer.dontKnow);
    while (current(session) != 'c10') {
      session.answer(Answer.know);
    }
    now = now.add(const Duration(minutes: 5));
    session.answer(Answer.know);
    expect(session.state, isA<SessionComplete>());

    await session.settled;
    session = await open();
    final missed = current(session);
    session.answer(Answer.dontKnow);
    final shown = <String?>[];
    // More than the day's minutes, past the day's cards.
    for (var i = 0; i < 12; i++) {
      shown.add(current(session));
      now = now.add(const Duration(seconds: 30));
      session.answer(Answer.know);
    }
    expect(shown.where((card) => card == missed), hasLength(1));
    expect(shown, isNot(contains('c10')));

    now = now.add(const Duration(hours: 1));
    session.answer(Answer.know);
    expect(current(session), 'c10');
    await session.settled;
    // Opened again, the stored answers tell the same.
    expect(current(await open()), 'c10');
  });

  test('with the clock set back before the study day, an answer '
      'counts in it', () async {
    await store(['card']);
    now = DateTime.utc(2026, 10, 14, 8);
    final session = await open();
    now = DateTime.utc(2026, 10, 13, 8);
    session.answer(Answer.know);
    await session.settled;
    expect((session.state as SessionComplete).progress.done, 1);
  });
}
