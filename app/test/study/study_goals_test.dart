import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/database/database.dart';
import 'package:knowno/deck/deck.dart';
import 'package:knowno/study/src/card_memory.dart';
import 'package:knowno/study/src/day_progress.dart';
import 'package:knowno/study/src/failure.dart';
import 'package:knowno/study/src/model.dart';
import 'package:knowno/study/src/overview.dart' show chartDays;
import 'package:knowno/study/src/rust/api/engine.dart';
import 'package:knowno/study/src/scheduler.dart';
import 'package:knowno/study/src/session.dart';
import 'package:knowno/study/src/study_days.dart';
import 'package:knowno/study/src/study_goals.dart';
import 'package:knowno/study/src/study_repository.dart';

import 'fixtures.dart';

/// Each study day's goal and what was finished of it (ADR 0331).

/// 09:00 UTC on 14 October, five hours into the study day.
final _now = DateTime.utc(2026, 10, 14, 9);

Duration _utc(DateTime _) => Duration.zero;

/// Schedules a card one day out, or refuses every one where [refuses].
class _Scheduler extends Fake implements Scheduler {
  bool refuses = false;

  /// How many days out a card is due.
  int days = 1;

  @override
  DayRepeat? repeatAt(
    CardState? before,
    List<GivenAnswer> answers,
    List<ScheduleModelRow> models, {
    required DateTime dayStart,
    required DateTime dayEnd,
  }) => null;

  @override
  Future<CardState?> fold(
    List<ReviewRow> reviews,
    List<ScheduleModelRow> models,
  ) async {
    if (refuses) throw const StudyStorageFailure(FormatException('refused'));
    final last = latestOf(reviews);
    return CardState(
      stability: 1,
      difficulty: 5,
      lastReview: last.reviewedAt,
      due: last.reviewedAt.add(Duration(days: days)),
    );
  }
}

/// A database whose decks are added by name, and whose sessions read [now].
class _Device {
  _Device() {
    addTearDown(db.close);
  }

  final db = AppDatabase(NativeDatabase.memory());
  final scheduler = _Scheduler();
  final failures = <StudyFailure>[];
  DateTime now = _now;
  var _ids = 0;
  var _created = DateTime.utc(2026, 9, 1);

  late final cards = DeckRepository(
    db,
    clock: () => _created = _created.add(const Duration(minutes: 1)),
    newId: () => 'id${_ids++}',
  );
  late final study = StudyRepository(db, newId: () => 'review${_ids++}');

  /// A new deck of [count] cards.
  Future<DeckSelection> deck(String name, int count) async {
    final deck = await cards.createDeck(name);
    for (var i = 0; i < count; i++) {
      await cards.addCard(
        deck.id,
        front: [TextContent('$name $i')],
        back: [TextContent('$name $i')],
      );
    }
    return DeckSelection(deck.id);
  }

  Future<StudySession> session(DeckSelection decks) async {
    final session = StudySession(
      decks: decks,
      cards: cards,
      repository: study,
      scheduler: scheduler,
      clock: () => now,
      random: FirstDraw(),
      onFailure: failures.add,
      offsetAt: _utc,
    );
    addTearDown(session.dispose);
    addTearDown(() => session.settled);
    await untilLoaded(session);
    return session;
  }

  /// Every stored day, as its goal, the cards finished and whether it is met.
  Future<Map<String, (int, int, bool)>> days() async => {
    for (final row in await db.select(db.studyGoals).get())
      row.day: (row.goal, row.finished, row.met),
  };

  /// Every card answered [at], "Know" unless [rating] says otherwise, due
  /// [due].
  Future<void> answerAll(
    DateTime at, {
    required DateTime due,
    String rating = 'good',
  }) async {
    for (final card in await db.select(db.cards).get()) {
      await db
          .into(db.reviews)
          .insert(
            ReviewsCompanion.insert(
              id: 'stored${_ids++}',
              cardId: card.id,
              rating: rating,
              reviewedAt: at,
              durationMs: 1000,
              fuzzFactor: const Value(0),
              updatedAt: at,
            ),
          );
      await db.transaction(
        () => storeMemory(
          db,
          card.id,
          (_, _) async =>
              CardState(stability: 1, difficulty: 5, lastReview: at, due: due),
          at: at,
        ),
      );
    }
  }

  Future<void> settle() => study.settleGoals(now, _utc);

  Future<DayProgress> progress() =>
      readDayProgress(cards, study, scheduler, now, _utc);
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  // As the app ships it, read before a test moves it.
  final shippedFirstDay = firstGoalDay;
  setUp(() => firstGoalDay = DateTime.utc(2026, 10));
  tearDown(() => firstGoalDay = shippedGoalDay);

  group('two copies of a day make one, as the server makes it', () {
    final cases = (jsonDecode(
      File('../supabase/fixtures/study-goals/day-merge.json')
          .readAsStringSync(),
    ) as List).cast<Map<String, dynamic>>();
    for (final item in cases) {
      test(item['name'] as String, () {
        StudyGoalRow copy(String key) {
          final copy = item[key] as Map<String, dynamic>;
          return StudyGoalRow(
            day: '2026-12-01',
            goal: copy['goal'] as int,
            finished: copy['finished'] as int,
            met: copy['met'] as bool,
            updatedAt: DateTime.parse(copy['updatedAt'] as String),
            dirty: false,
          );
        }

        expect(mergeStudyGoals(copy('stored'), copy('saved')), copy('kept'));
      });
    }
  });

  group('a session', () {
    test('keeps the goal over every deck with each answer, met once the '
        'whole of it is done', () async {
      final device = _Device();
      final french = await device.deck('French', 2);
      final spanish = await device.deck('Spanish', 1);
      await device.answerAll(DateTime.utc(2026, 10, 13, 9), due: _now);

      final first = await device.session(french);
      expect(await device.days(), isEmpty);
      first.answer(Answer.know);
      await first.settled;
      expect(await device.days(), {'2026-10-14': (3, 1, false)});
      first.answer(Answer.know);
      await first.settled;
      expect(first.state, isA<SessionAllSeen>());
      expect(await device.days(), {'2026-10-14': (3, 2, false)});

      final second = await device.session(spanish);
      second.answer(Answer.know);
      await second.settled;
      expect(await device.days(), {'2026-10-14': (3, 3, true)});
      expect(device.failures, isEmpty);
    });

    test('counts a card answered "Don\'t know" as finished', () async {
      final device = _Device();
      final session = await device.session(await device.deck('French', 1));

      session.answer(Answer.dontKnow);
      await session.settled;
      expect(await device.days(), {'2026-10-14': (1, 1, true)});
      session
        ..goOn()
        ..answer(Answer.know);
      await session.settled;
      expect(await device.days(), {'2026-10-14': (1, 1, true)});
    });

    test('leaves a day as finished as it was when an answer is changed after '
        'it', () async {
      final device = _Device();
      final session = await device.session(await device.deck('French', 2));
      session
        ..answer(Answer.know)
        ..answer(Answer.know);
      await session.settled;

      session.toggle(0);
      await session.settled;

      expect(await device.days(), {'2026-10-14': (2, 2, true)});
    });

    test('tells the finish how far the day was done when it opened, where it '
        'then met it', () async {
      double? metFrom(StudySession session) => session.finish().metFrom;
      final device = _Device();
      final french = await device.deck('French', 1);
      final spanish = await device.deck('Spanish', 3);
      await device.answerAll(DateTime.utc(2026, 10, 13, 9), due: _now);
      final first = await device.session(french);
      first.answer(Answer.know);
      await first.settled;
      // The other deck's three are left.
      expect(metFrom(first), isNull);

      final second = await device.session(spanish);
      for (var card = 0; card < 3; card++) {
        second.answer(Answer.know);
      }
      await second.settled;
      expect(metFrom(second), 0.25);

      // Opened again on a day met, it has nothing to fill.
      final again = await device.session(french);
      expect(metFrom(again), isNull);
    });

    test('open past 04:00 goes on with the day it opened in', () async {
      final device = _Device()..now = DateTime.utc(2026, 10, 15, 3, 59);
      final session = await device.session(await device.deck('French', 2));
      session.answer(Answer.know);
      device.now = DateTime.utc(2026, 10, 15, 4, 1);
      session.answer(Answer.know);
      await session.settled;

      expect(await device.days(), {
        '2026-10-14': (2, 2, true),
        '2026-10-15': (2, 1, false),
      });
    });

    group('open since the evening before', () {
      /// The days once a session of two cards has one answered at 22:00 and
      /// the other at [last].
      Future<(_Device, StudySession)> finish(
        DateTime last, {
        int days = 1,
      }) async {
        final device = _Device()..now = DateTime.utc(2026, 10, 14, 22);
        device.scheduler.days = days;
        // Answered the day before, so both are due, and that day is met.
        final french = await device.deck('French', 2);
        await device.answerAll(
          DateTime.utc(2026, 10, 13, 9),
          due: DateTime.utc(2026, 10, 14, 9),
        );
        final session = await device.session(french);
        session.answer(Answer.know);
        await session.settled;
        device.now = last;
        session.answer(Answer.know);
        await session.settled;
        expect(device.failures, isEmpty);
        return (device, session);
      }

      test('finishes that day up to 06:59', () async {
        final (device, _) = await finish(DateTime.utc(2026, 10, 15, 6, 59, 59));
        // The card answered on the 14th is due again on the 15th.
        expect(await device.days(), {
          '2026-10-14': (2, 2, true),
          '2026-10-15': (2, 1, false),
        });
      });

      for (final (name, last, streak) in [
        ('06:59', DateTime.utc(2026, 10, 15, 6, 59), 3),
        ('the next evening', DateTime.utc(2026, 10, 15, 20), 1),
      ]) {
        test('counts the streak as 홈 does once the answer at $name finishes '
            'its own day', () async {
          final (device, session) = await finish(last, days: 3);
          expect((await device.days())['2026-10-15'], (1, 1, true));
          expect(session.finish().streak, streak);
          // What 홈 reads.
          final days = await readRecentDays(
            device.study,
            device.now,
            offsetAt: _utc,
            atLeast: chartDays,
          );
          expect(streakOf(days), streak);
          final shown = session.finish();
          expect(shown.met, isTrue);
          // Each of the days met grew the grass, the last just now.
          expect((shown.grass, shown.grew), (streak, true));
          expect(
            grassWith(
              await readGrassBefore(device.study, device.now, offsetAt: _utc),
              days.last,
            ),
            streak,
          );
          final week = shown.week!;
          expect(week.last.date, DateTime.utc(2026, 10, 15));
          expect(
            [for (final day in week) day.state.runtimeType],
            [
              for (final state in days.sublist(days.length - chartDays))
                state.runtimeType,
            ],
          );
        });
      }

      for (final (name, last) in [
        ('at 07:00', DateTime.utc(2026, 10, 15, 7)),
        ('the next evening', DateTime.utc(2026, 10, 15, 20)),
      ]) {
        test('finishes it no more $name, and the answer counts in its own '
            'day', () async {
          final (device, session) = await finish(last);
          // The card answered on the 14th is due again on the 15th.
          expect(await device.days(), {
            '2026-10-14': (2, 1, false),
            '2026-10-15': (2, 1, false),
          });
          final shown = session.finish();
          // Its own day has the card answered on the 14th left, whatever the
          // session finished.
          expect((shown.met, shown.streak), (false, 0));

          // A change of the evening's own answer meets the 14th no more either.
          session
            ..toggle(0)
            ..toggle(0);
          await session.settled;
          expect((await device.days())['2026-10-14'], (2, 1, false));
        });
      }
    });

    test('counts the day it opened in for the streak once every deck is done, '
        'and ends the streak once that day is over and not met', () async {
      int streak(StudySession session) => session.finish().streak;
      final device = _Device();
      final french = await device.deck('French', 1);
      final spanish = await device.deck('Spanish', 1);
      await device.answerAll(DateTime.utc(2026, 10, 13, 9), due: _now);
      // Met the day before.
      await storeGoal(
        device.db,
        DayGoal.counted(
          date: DateTime.utc(2026, 10, 13),
          goal: 2,
          finished: 2,
          met: true,
        ),
        at: _now,
      );

      final first = await device.session(french);
      first.answer(Answer.know);
      await first.settled;
      expect(streak(first), 1);
      device.now = DateTime.utc(2026, 10, 15, 4, 1);
      expect(streak(first), 0);

      device.now = _now;
      final second = await device.session(spanish);
      second.answer(Answer.know);
      await second.settled;
      expect(streak(second), 2);
      device.now = DateTime.utc(2026, 10, 15, 4, 1);
      expect(streak(second), 2);
    });

    test(
      'leaves the new day unknown while its first answer is not stored',
      () async {
        final device = _Device()..now = DateTime.utc(2026, 10, 14, 22);
        final session = await device.session(await device.deck('French', 2));
        session.answer(Answer.know);
        await session.settled;
        device
          ..now = DateTime.utc(2026, 10, 15, 20)
          ..scheduler.refuses = true;
        session.answer(Answer.know);
        await session.settled;

        expect(device.failures, hasLength(1));
        final finish = session.finish();
        expect((finish.met, finish.week, finish.streak), (false, null, 0));
      },
    );

    test('stores no goal for an answer that was not stored', () async {
      final device = _Device();
      final session = await device.session(await device.deck('French', 1));
      device.scheduler.refuses = true;
      session.answer(Answer.know);
      await session.settled;

      expect(device.failures, hasLength(1));
      expect(await device.db.select(device.db.reviews).get(), isEmpty);
      expect(await device.days(), isEmpty);
    });

    test(
      'keeps them from 2027-01-04 as the app ships, as the server does',
      () async {
        firstGoalDay = shippedFirstDay;
        final device = _Device()..now = DateTime.utc(2027, 1, 3, 9);
        final french = await device.deck('French', 2);
        Future<void> answerOne() async {
          final session = await device.session(french);
          session.answer(Answer.know);
          await session.settled;
        }

        await answerOne();
        expect(await device.days(), isEmpty);
        device.now = DateTime.utc(2027, 1, 4, 9);
        await answerOne();
        expect(await device.db.select(device.db.reviews).get(), hasLength(2));
        expect((await device.days()).keys, ['2027-01-04']);
      },
    );

    test('keeps none before the first day a goal is kept', () async {
      firstGoalDay = DateTime.utc(2026, 10, 15);
      final device = _Device();
      final session = await device.session(await device.deck('French', 2));
      session.answer(Answer.know);
      await session.settled;
      expect(await device.db.select(device.db.reviews).get(), hasLength(1));
      expect(await device.days(), isEmpty);

      // Control: the next day is kept.
      device.now = DateTime.utc(2026, 10, 15, 9);
      final next = await device.session(
        DeckSelection.of([
          for (final deck in await device.cards.watchDecks().first) deck.id,
        ])!,
      );
      next.answer(Answer.know);
      await next.settled;
      expect((await device.days()).keys, ['2026-10-15']);
    });
  });

  group('signing out as a day is being stored', () {
    Future<void> clear(_Device device) async {
      await device.db.delete(device.db.reviews).go();
      await device.db.delete(device.db.studyGoals).go();
    }

    Future<_Device> answered() async {
      final device = _Device();
      await device.deck('French', 1);
      await device.answerAll(
        DateTime.utc(2026, 10, 14, 8),
        due: DateTime.utc(2026, 11, 1),
      );
      return device;
    }

    test('stores no goal for a day whose answers it cleared', () async {
      final device = await answered();
      Future<void> save() => device.study.saveGoal(
        DayGoal.counted(
          date: DateTime.utc(2026, 10, 14),
          goal: 1,
          finished: 1,
          met: true,
        ),
        at: _now,
        offsetAt: _utc,
      );
      // Control: with its answer there the day is stored.
      await save();
      expect(await device.days(), {'2026-10-14': (1, 1, true)});

      await clear(device);
      await save();
      expect(await device.days(), isEmpty);
    });

    test('settles no day once they are cleared', () async {
      final device = await answered();
      device.now = DateTime.utc(2026, 10, 18, 9);
      // The zone is first asked about the 16th once the cards are read, just
      // before the 15th is stored.
      Future<void>? cleared;
      await device.study.settleGoals(device.now, (instant) {
        if (instant.day == 16) {
          cleared ??= device.db.transaction(() => clear(device));
        }
        return Duration.zero;
      });
      expect(cleared, isNotNull);
      await cleared;
      expect(await device.days(), isEmpty);
    });
  });

  group('settling the days before today', () {
    test('stores each day that held no card, up to the first that held '
        'one', () async {
      final device = _Device();
      await device.deck('French', 1);
      await device.answerAll(
        DateTime.utc(2026, 10, 9, 9),
        due: DateTime.utc(2026, 10, 12, 9),
      );

      await device.settle();

      // The 12th held the card and was missed, as the 13th was.
      expect(await device.days(), {
        '2026-10-10': (0, 0, false),
        '2026-10-11': (0, 0, false),
      });
    });

    test('stores each day a new card alone waited in, and none before the '
        'first answer', () async {
      final device = _Device();
      await device.settle();
      expect(await device.days(), isEmpty);

      await device.deck('French', 1);
      await device.answerAll(
        DateTime.utc(2026, 10, 9, 9),
        due: DateTime.utc(2026, 11, 1),
      );
      await device.deck('Spanish', 1);
      await device.settle();
      expect(await device.days(), {
        for (var day = 10; day < 14; day++) '2026-10-$day': (0, 0, false),
      });
    });

    test('counts a day again from the answers of two devices, met once they '
        'reach its goal', () async {
      final device = _Device();
      await device.deck('French', 2);
      for (final day in [12, 13]) {
        await device.answerAll(
          DateTime.utc(2026, 10, day, 9),
          due: DateTime.utc(2026, 11, 1),
          rating: 'again',
        );
      }
      for (final (day, goal) in [(11, 3), (12, 3), (13, 2)]) {
        await storeGoal(
          device.db,
          DayGoal.counted(
            date: DateTime.utc(2026, 10, day),
            goal: goal,
            finished: 1,
            met: false,
          ),
          at: DateTime.utc(2026, 10, day, 10),
        );
      }

      await device.settle();

      expect(await device.days(), {
        '2026-10-11': (3, 1, false),
        '2026-10-12': (3, 2, false),
        '2026-10-13': (2, 2, true),
      });
    });
  });

  group("today's progress", () {
    /// The goal, the cards finished and whether the day is met.
    Future<(int, int, bool)> shown(_Device device) async {
      final (
        :goal,
        :finished,
        :met,
        due: _,
        reviews: _,
        head: _,
        minutes: _,
        time: _,
        studyMinutes: _,
      ) = await device
          .progress();
      return (goal, finished, met);
    }

    Future<void> store(_Device device, int day, int goal, int finished) =>
        storeGoal(
          device.db,
          DayGoal.counted(
            date: DateTime.utc(2026, 10, day),
            goal: goal,
            finished: finished,
            met: finished >= goal,
          ),
          at: DateTime.utc(2026, 10, day, 8),
        );

    test('counts each card answered once, whatever the answer, towards a goal '
        'answering does not move, and stores nothing', () async {
      firstGoalDay = DateTime.utc(9999);
      final device = _Device();
      final french = await device.deck('French', 3);
      await device.answerAll(DateTime.utc(2026, 10, 13, 9), due: _now);
      final session = await device.session(french);
      expect(await shown(device), (3, 0, false));

      session.answer(Answer.dontKnow);
      await session.settled;
      expect(await shown(device), (3, 1, false));
      session
        ..answer(Answer.know)
        ..answer(Answer.know);
      await session.settled;
      expect(await shown(device), (3, 3, true));
      expect(await device.days(), isEmpty);
    });

    test('keeps the goal stored for the day, down to the cards it still has, '
        'and counts the cards past it', () async {
      final device = _Device();
      await device.deck('Spanish', 3);
      await device.answerAll(DateTime.utc(2026, 10, 13, 9), due: _now);
      await device.answerAll(_now, due: DateTime.utc(2026, 11, 1));
      final french = await device.deck('French', 4);
      await store(device, 14, 6, 3);
      expect(await shown(device), (6, 3, false));

      final cards = await device.cards.listDatedCards(french);
      for (final card in cards.skip(1)) {
        await device.cards.deleteCard(card.id);
      }
      expect(await shown(device), (4, 3, false));

      await device.db.delete(device.db.studyGoals).go();
      await store(device, 14, 2, 2);
      expect(await shown(device), (2, 3, true));
      expect(await device.days(), {'2026-10-14': (2, 2, true)});
    });

    test('is met by one card on a day with no review due, and stays met '
        'whatever is added', () async {
      final device = _Device();
      await device.deck('Spanish', 1);
      await device.answerAll(
        DateTime.utc(2026, 10, 12, 9),
        due: DateTime.utc(2026, 11, 1),
      );
      final session = await device.session(await device.deck('French', 4));
      expect(await shown(device), (4, 0, false));
      session.answer(Answer.know);
      await session.settled;
      expect(await shown(device), (4, 1, true));

      final none = _Device();
      expect(await none.progress(), (
        goal: 0,
        finished: 0,
        met: false,
        minutes: 0,
        due: 0,
        reviews: 0,
        head: (reviews: 0, fresh: 0),
        time: null,
        studyMinutes: null,
      ));
      await storeGoal(
        none.db,
        DayGoal.counted(
          date: DateTime.utc(2026, 10, 14),
          goal: 0,
          finished: 1,
          met: true,
        ),
        at: _now,
      );
      await none.deck('French', 2);
      expect(await shown(none), (2, 0, true));
    });

    test('met at a goal the cards deleted brought down stays met when the day '
        'is counted again', () async {
      final device = _Device();
      final french = await device.deck('French', 4);
      await device.answerAll(DateTime.utc(2026, 10, 13, 9), due: _now);
      final session = await device.session(french);
      session.answer(Answer.know);
      await session.settled;
      expect(await device.days(), {'2026-10-14': (4, 1, false)});

      final answered = await device.db.select(device.db.reviews).get();
      final today = answered.last.cardId;
      for (final card in await device.cards.listDatedCards(french)) {
        if (card.id.value != today) await device.cards.deleteCard(card.id);
      }
      final (
        :goal,
        :finished,
        :met,
        due: _,
        reviews: _,
        head: _,
        minutes: _,
        time: _,
        studyMinutes: _,
      ) = await device
          .progress();
      expect((goal, finished, met), (1, 1, true));
      await device.study.saveGoal(
        DayGoal.counted(
          date: DateTime.utc(2026, 10, 14),
          goal: goal,
          finished: finished,
          met: met,
        ),
        at: _now,
        offsetAt: _utc,
      );

      device.now = DateTime.utc(2026, 10, 15, 9);
      await device.settle();
      expect((await device.days())['2026-10-14'], (4, 1, true));
    });

    test('raises the least of a day with new cards once each of the last seven '
        'days with a goal reached it', () async {
      final device = _Device();
      await device.deck('Spanish', 6);
      for (var day = 6; day < 14; day++) {
        await device.answerAll(
          DateTime.utc(2026, 10, day, 9),
          due: DateTime.utc(2026, 11, 1),
        );
      }
      await device.deck('French', 40);
      // The day before the seven does not count, nor do days of rest.
      await store(device, 5, 9, 1);
      for (var day = 6; day < 13; day++) {
        await store(device, day, 6, 6);
      }
      await storeGoal(
        device.db,
        DayGoal.rest(DateTime.utc(2026, 10, 13)),
        at: _now,
      );
      final (raised, _, _) = await shown(device);

      await device.db.delete(device.db.studyGoals).go();
      await store(device, 12, 7, 6);
      final (kept, _, _) = await shown(device);

      expect(kept, 6);
      expect(raised, greaterThan(kept));

      // Control: a day with no goal stored counts as reached.
      await device.db.delete(device.db.studyGoals).go();
      expect((await shown(device)).$1, raised);
    });
  });

  // web/src/app/study/__tests__/study-goals.test.tsx reads the same cases.
  group("today's progress, from the shared fixture:", () {
    final fixture = jsonDecode(
      File('../supabase/fixtures/study-day/progress.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final now = DateTime.parse(fixture['now'] as String);
    for (final spec
        in (fixture['cases'] as List).cast<Map<String, dynamic>>()) {
      test(spec['name'] as String, () async {
        firstGoalDay = DateTime.utc(2025);
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final created = now.subtract(const Duration(days: 60));
        final given = <String, List<DateTime>>{};
        final reviews = <ReviewsCompanion>[];
        await db.batch((batch) {
          batch.insert(
            db.decks,
            DecksCompanion.insert(
              id: 'deck',
              name: 'French',
              createdAt: created,
              updatedAt: created,
            ),
          );
          for (final entry
              in (spec['answers'] as List).cast<Map<String, dynamic>>()) {
            for (
              var ago = entry['from'] as int;
              ago >= (entry['to'] as int);
              ago--
            ) {
              final at = now.subtract(Duration(days: ago));
              for (var n = 0; n < (entry['count'] as int); n++) {
                final card = '${entry['group']}-$n';
                (given[card] ??= []).add(at);
                reviews.add(
                  ReviewsCompanion.insert(
                    id: '$card $ago',
                    cardId: card,
                    rating: 'good',
                    reviewedAt: at,
                    durationMs: entry['durationMs'] as int,
                    updatedAt: at,
                  ),
                );
              }
            }
          }
          for (final MapEntry(key: group, :value)
              in (spec['cards'] as Map<String, dynamic>).entries) {
            for (var n = 0; n < (value['count'] as int); n++) {
              final card = '$group-$n';
              batch
                ..insert(
                  db.cards,
                  CardsCompanion.insert(
                    id: card,
                    deckId: 'deck',
                    front: '[]',
                    back: '[]',
                    source: 'manual',
                    cardKey: card,
                    createdAt: created,
                    updatedAt: created,
                  ),
                )
                ..insert(
                  db.cardMemories,
                  CardMemoriesCompanion.insert(
                    cardId: card,
                    model: 7,
                    stability: 5,
                    stabilityFast: const Value(5),
                    difficulty: 5,
                    lastReview: given[card]!.last,
                    due: DateTime.parse(value['due'] as String),
                    reviewCount: given[card]!.length,
                    updatedAt: created,
                  ),
                );
            }
          }
          batch.insertAll(db.reviews, reviews);
        });
        for (final day
            in (spec['goals'] as List).cast<Map<String, dynamic>>()) {
          await storeGoal(
            db,
            DayGoal.counted(
              date: DateTime.utc(
                now.year,
                now.month,
                now.day - (day['daysAgo'] as int),
              ),
              goal: day['goal'] as int,
              finished: day['finished'] as int,
              met: day['met'] as bool,
            ),
            at: now,
          );
        }

        final (
          :goal,
          :finished,
          :met,
          due: _,
          reviews: _,
          head: _,
          :minutes,
          time: _,
          studyMinutes: _,
        ) = await readDayProgress(
          DeckRepository(db, clock: () => now, newId: () => 'unused'),
          StudyRepository(db, newId: () => 'unused'),
          _Scheduler(),
          now,
          (_) => const Duration(hours: 9),
        );
        expect({
          'goal': goal,
          'finished': finished,
          'met': met,
          'minutes': minutes,
        }, spec['progress']);
      });
    }
  });
}
