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

// When a missed card is shown again, on the shared fixture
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
      final missed = _as<List<Object?>>(day['missed']).map(_as<_Json>).toList();
      await store([
        ..._as<List<Object?>>(day['new']).map(_as<String>),
        for (final card in missed) _as<String>(card['card']),
      ]);
      for (final card in missed) {
        final id = _as<String>(card['card']);
        final at = DateTime.parse(_as<String>(card['lastReview']));
        await study.record(
          CardId(id),
          [
            Review(
              id: ReviewId('missed $id'),
              cardId: CardId(id),
              answer: Answer.dontKnow,
              reviewedAt: at,
              duration: Duration.zero,
              fuzzFactor: FuzzFactor.draw(FirstDraw()),
            ),
          ],
          (_, _) async => CardState(
            stability: _as<double>(card['stability']),
            stabilityFast: _as<double>(card['stabilityFast']),
            difficulty: _as<double>(card['difficulty']),
            lastReview: at,
            due: at.add(const Duration(days: 1)),
          ),
          at: at,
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
    });
  }
}
