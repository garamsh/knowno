import 'dart:math';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/database/database.dart';
import 'package:knowno/deck/deck.dart';
import 'package:knowno/study/src/analysis_read.dart';
import 'package:knowno/study/src/daily_goal.dart';
import 'package:knowno/study/src/queue.dart';
import 'package:knowno/study/src/rust/api/engine.dart' show Answer;
import 'package:knowno/study/src/scheduler.dart';
import 'package:knowno/study/src/session.dart';
import 'package:knowno/study/src/study_repository.dart';
import 'package:knowno/study/src/study_time.dart';

import 'fixtures.dart';

// The days ahead 분석 shows against the cards a session then gives, in its own
// order and up to each day's reviews and new cards: made-up notes studied day
// after day through the session itself.

Duration _seoul(DateTime _) => const Duration(hours: 9);

/// The first evening studied, 20:00 in Seoul.
final _start = DateTime.utc(2026, 10, 5, 11);

/// A made-up user: the notes' cards, the cards answered on each day studied, the
/// days then away before the count is read, whether today is studied
/// first, by forty new cards on the first day of all and by its reviews on any
/// other, and whether the reviews of the days ahead are past their goal on
/// every day, on the first ones alone, or on none.
typedef _User = ({
  String name,
  int cards,
  List<int> days,
  int away,
  bool todayDone,
  _Behind behind,
});

enum _Behind { always, atFirst, never }

final _users = <_User>[
  (
    name: 'more reviews than the goal every day',
    cards: 300,
    days: [...List.filled(5, 60), ...List.filled(8, 12)],
    away: 20,
    todayDone: true,
    behind: _Behind.always,
  ),
  (
    name: 'more reviews than the goal and today not studied yet',
    cards: 300,
    days: [...List.filled(5, 60), ...List.filled(8, 12)],
    away: 20,
    todayDone: false,
    behind: _Behind.always,
  ),
  (
    name: 'more reviews than the goal until they are caught up',
    cards: 300,
    days: List.filled(14, 30),
    away: 25,
    todayDone: true,
    behind: _Behind.atFirst,
  ),
  (
    name: 'every review fits',
    cards: 600,
    days: List.filled(14, 40),
    away: 0,
    todayDone: true,
    behind: _Behind.never,
  ),
  (
    name: 'fewer study days than two weeks',
    cards: 600,
    days: List.filled(6, 40),
    away: 0,
    todayDone: true,
    behind: _Behind.never,
  ),
  (
    name: 'the first day of all',
    cards: 200,
    days: [],
    away: 0,
    todayDone: true,
    behind: _Behind.never,
  ),
  (
    name: 'every card started and today not studied yet',
    cards: 90,
    days: List.filled(14, 40),
    away: 0,
    todayDone: false,
    behind: _Behind.never,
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
  }

  void goTo(int day) => now = _start.add(Duration(days: day));

  /// The usual cards the days before today tell, which the days ahead are
  /// counted by.
  Future<int?> usual() async => usualCards(
    await readStudyDays(study, studyDayStart(now, _seoul), _seoul),
  );

  /// The reviews waiting today, none of them answered yet, and those of its goal
  /// by [usual], all of them with none, and the new cards it holds beside them.
  Future<({int due, int goal, int fresh})> reviews(int? usual) async {
    final states = await study.allStates();
    final due = dueCountsOf(
      states,
      start: studyDayStart(now, _seoul),
      answered: const {},
      before: const {},
      offsetAt: _seoul,
    );
    final shares = dayShares(
      due,
      usual: usual,
      unstarted: user.cards - states.length,
    );
    return (due: due.today, goal: shares.reviews, fresh: shares.fresh);
  }

  /// Studies the first [most] cards the session gives, the new ones only where
  /// [fresh], and then those of them missed until each is known; returns how
  /// many it gave.
  Future<int> studyFirst(int most, {required bool fresh}) async {
    final states = await study.allStates();
    final last = <CardId, Answer>{};
    int before;
    var answers = 0;
    do {
      before = answers;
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
      while (session.state is SessionStudying) {
        final SessionStudying(:current, :moment) =
            session.state as SessionStudying;
        if (moment != null) {
          session.goOn();
          continue;
        }
        final state = states[current.id];
        final again = last.containsKey(current.id);
        if (!again && (last.length == most || (state == null && !fresh))) break;
        now = now.add(Duration(milliseconds: 5000 + random.nextInt(6000)));
        // A card shown again in the day is remembered as often as the day
        // expects one to be.
        final recall = again
            ? 0.85
            : state == null
            ? 0.76
            : await scheduler.retrievability(state, now);
        final answer = random.nextDouble() < recall
            ? Answer.know
            : Answer.dontKnow;
        last[current.id] = answer;
        answers++;
        session.answer(answer);
      }
      await session.settled;
      session.dispose();
      // The missed cards left come first in a session opened later, but one
      // whose next time falls past the day.
      now = now.add(const Duration(hours: 1));
    } while (answers > before && last.values.contains(Answer.dontKnow));
    return last.length;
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
      const runs = 2;
      final shown = List.filled(7, 0.0);
      final held = List.filled(7, 0.0);
      var grows = false;
      for (var seed = 1; seed <= runs; seed++) {
        final run = _Study(scheduler, user, seed);
        await run.store();
        for (final (day, cards) in user.days.indexed) {
          run.goTo(day);
          await run.studyFirst(cards, fresh: true);
        }
        final today = user.days.length + user.away;
        run.goTo(today);
        final usual = await run.usual();
        final behind = <bool>[];
        Future<int> studyReviews() async {
          final (:due, :goal, :fresh) = await run.reviews(usual);
          final most = min(due, goal) + fresh;
          final given = await run.studyFirst(most, fresh: true);
          expect(given, most);
          behind.add(due > goal);
          return given;
        }

        if (user.days.isEmpty) {
          await run.studyFirst(40, fresh: true);
        } else if (user.todayDone) {
          await studyReviews();
        }
        final days = await run.shown();
        if (!user.todayDone) await studyReviews();
        behind.clear();
        for (var day = 0; day < 7; day++) {
          run.goTo(today + 1 + day);
          final cards = await studyReviews();
          // With today finished, tomorrow is known to the card, but past the
          // goal: today's goal is counted again without the reviews it took
          // from the overdue, a card or two higher.
          if (day == 0 && user.todayDone) {
            expect(
              days.first,
              closeTo(cards, user.behind == _Behind.never ? 0 : 2),
            );
          }
          shown[day] += days[day] / runs;
          held[day] += cards / runs;
        }
        // Where every review fits and new ones are still started, what is
        // missed of them comes back and adds up from day to day.
        grows =
            user.behind == _Behind.never &&
            (await run.study.allStates()).length < user.cards;
        await run.db.close();
        expect(behind.first, user.behind != _Behind.never);
        expect(behind.last, user.behind == _Behind.always);
      }
      String row(List<double> days) =>
          days.map((day) => day.toStringAsFixed(1).padLeft(6)).join();
      printOnFailure('shown${row(shown)}\nheld ${row(held)}');
      var shownSoFar = 0.0;
      var heldSoFar = 0.0;
      for (var day = 0; day < 7; day++) {
        shownSoFar += shown[day];
        heldSoFar += held[day];
        // What a user will miss is not known, so a day may differ by a few
        // cards and by a share of what it holds. The day the reviews are caught
        // up takes up to twice as many as the one before, so a few cards move it
        // by a day, and new cards move each day by those before it: then only
        // the cards up to each day are told.
        final (expected, actual) = user.behind == _Behind.atFirst || grows
            ? (heldSoFar, shownSoFar)
            : (held[day], shown[day]);
        expect(
          actual,
          closeTo(expected, 3 + 0.15 * expected),
          reason: 'day ${day + 1}',
        );
      }
    });
  }
}
