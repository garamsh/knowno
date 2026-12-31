import 'dart:math';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/database/database.dart';
import 'package:knowno/deck/deck.dart';
import 'package:knowno/study/src/analysis_read.dart';
import 'package:knowno/study/src/rust/api/engine.dart' show Answer;
import 'package:knowno/study/src/scheduler.dart';
import 'package:knowno/study/src/session.dart';
import 'package:knowno/study/src/study_repository.dart';

import 'fixtures.dart';

// The days ahead 분석 shows against the cards a session then holds: made-up
// notes studied day after day through the session itself, each day finished.

Duration _seoul(DateTime _) => const Duration(hours: 9);

/// The first evening studied, 20:00 in Seoul.
final _start = DateTime.utc(2026, 10, 5, 11);

/// A made-up user: the notes' cards, the minutes a day, the days studied and
/// then away before the count is read, and whether today is studied first.
typedef _User = ({
  String name,
  int cards,
  int minutes,
  int studied,
  int away,
  bool todayDone,
});

const _users = <_User>[
  (
    name: 'many overdue',
    cards: 260,
    minutes: 30,
    studied: 14,
    away: 25,
    todayDone: true,
  ),
  (
    name: 'many new cards',
    cards: 600,
    minutes: 20,
    studied: 6,
    away: 0,
    todayDone: true,
  ),
  (
    name: 'few minutes a day',
    cards: 300,
    minutes: 5,
    studied: 14,
    away: 0,
    todayDone: true,
  ),
  (
    name: 'just started',
    cards: 200,
    minutes: 20,
    studied: 0,
    away: 0,
    todayDone: true,
  ),
  (
    name: 'today not studied yet',
    cards: 260,
    minutes: 15,
    studied: 10,
    away: 0,
    todayDone: false,
  ),
  (
    name: 'every card started',
    cards: 90,
    minutes: 20,
    studied: 14,
    away: 0,
    todayDone: true,
  ),
];

final class _Study {
  _Study(this.scheduler, this.user, int seed)
    : random = Random(seed),
      db = AppDatabase(NativeDatabase.memory()) {
    study = StudyRepository(db, newId: () => 'review${ids++}');
  }

  final Scheduler scheduler;
  final _User user;
  final Random random;
  final AppDatabase db;
  late final StudyRepository study;
  var ids = 0;
  var now = _start;

  DeckRepository get decks =>
      DeckRepository(db, clock: () => now, newId: () => 'unused');

  Future<void> store() async {
    final at = _start.subtract(const Duration(days: 30));
    await db.batch((batch) {
      batch.insert(
        db.decks,
        DecksCompanion.insert(
          id: 'deck',
          name: 'French',
          createdAt: at,
          updatedAt: at,
        ),
      );
      batch.insertAll(db.cards, [
        for (var n = 0; n < user.cards; n++)
          CardsCompanion.insert(
            id: 'card$n',
            deckId: 'deck',
            front: '[]',
            back: '[]',
            source: 'manual',
            cardKey: 'card$n',
            createdAt: at.add(Duration(minutes: n)),
            updatedAt: at,
          ),
      ]);
    });
    await study.setDailyMinutes(user.minutes, at: at);
  }

  /// Studies the day on [day] days after the first until it is finished, and
  /// returns the cards the session's count says it held.
  Future<int> studyOn(int day) async {
    now = _start.add(Duration(days: day));
    final session = StudySession(
      decks: DeckSelection(const DeckId('deck')),
      cards: decks,
      repository: study,
      scheduler: scheduler,
      clock: () => now,
      random: random,
      onFailure: (failure) => fail('unexpected $failure'),
      offsetAt: _seoul,
    );
    await untilLoaded(session);
    final states = await study.allStates();
    final held = switch (session.state) {
      _ when session.size.cards == 0 => 0,
      SessionStudying(:final progress) => progress.total,
      _ => 0,
    };
    final seen = <CardId>{};
    while (held > 0) {
      if (session.state case SessionStudying(:final current)) {
        now = now.add(Duration(milliseconds: 5000 + random.nextInt(6000)));
        final state = states[current.id];
        // A card shown again in the day is remembered as often as the day
        // expects one to be.
        final recall = !seen.add(current.id)
            ? 0.85
            : state == null
            ? 0.76
            : await scheduler.retrievability(state, now);
        session.answer(
          random.nextDouble() < recall ? Answer.know : Answer.dontKnow,
        );
      } else {
        break;
      }
    }
    await session.settled;
    session.dispose();
    return held;
  }

  Future<List<int>> shown() async {
    final read = await readAnalysis(
      await decks.watchDecks().first,
      cards: decks,
      repository: study,
      scheduler: scheduler,
      now: now,
      offsetAt: _seoul,
    );
    return [for (final day in read.analysis.upcoming) day.cards];
  }
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late Scheduler scheduler;
  setUpAll(() async => scheduler = await Scheduler.load());

  for (final user in _users) {
    test(user.name, () async {
      const runs = 5;
      final shown = List.filled(7, 0.0);
      final held = List.filled(7, 0.0);
      for (var seed = 1; seed <= runs; seed++) {
        final run = _Study(scheduler, user, seed);
        await run.store();
        for (var day = 0; day < user.studied; day++) {
          await run.studyOn(day);
        }
        final today = user.studied + user.away;
        if (user.todayDone) {
          await run.studyOn(today);
        } else {
          run.now = _start.add(Duration(days: today));
        }
        final days = await run.shown();
        if (!user.todayDone) await run.studyOn(today);
        for (var day = 0; day < 7; day++) {
          final cards = await run.studyOn(today + 1 + day);
          // With today finished, tomorrow is known to the card.
          if (day == 0 && user.todayDone) expect(days.first, cards);
          shown[day] += days[day] / runs;
          held[day] += cards / runs;
        }
        await run.db.close();
      }
      String row(List<double> days) =>
          days.map((day) => day.toStringAsFixed(1).padLeft(6)).join();
      printOnFailure('shown${row(shown)}\nheld ${row(held)}');
      for (var day = 0; day < 7; day++) {
        // What a user will miss is not known, so a day may differ by a few
        // cards and by a share of what it holds.
        expect(
          shown[day],
          closeTo(held[day], 3 + 0.15 * held[day]),
          reason: 'day ${day + 1}',
        );
      }
    });
  }
}
