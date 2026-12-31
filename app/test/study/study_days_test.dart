import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/database/database.dart';
import 'package:knowno/study/src/queue.dart';
import 'package:knowno/study/src/study_days.dart';
import 'package:knowno/study/src/study_goals.dart';
import 'package:knowno/study/src/study_repository.dart';

/// The days a streak counts (ADR 0331), on the cases the web and the server
/// count too: supabase/fixtures/study-goals/streak.json.

Duration _utc(DateTime _) => Duration.zero;

final _edited = DateTime.utc(2027, 2, 28);

StudyGoalRow _row(String day, List<Object?> parts) => StudyGoalRow(
  day: day,
  goal: parts[0]! as int,
  finished: parts[1]! as int,
  met: parts[2]! as bool,
  updatedAt: _edited,
  dirty: false,
);

DateTime _date(String day) => DateTime.parse('${day}T00:00:00Z');

/// [state] as the fixture writes it.
Object _named(DayState state) => switch (state) {
  DayMet() => 'met',
  DayPartly(:final share) => share,
  DayRest() => 'rest',
  DayMissed() => 'missed',
};

typedef _Device = ({AppDatabase db, StudyRepository study});

/// A database holding the one card every answer is to.
Future<_Device> _device() async {
  final db = AppDatabase(NativeDatabase.memory());
  addTearDown(db.close);
  final at = DateTime.utc(2026);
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
  await db
      .into(db.cards)
      .insert(
        CardsCompanion.insert(
          id: 'card',
          deckId: 'deck',
          front: '[]',
          back: '[]',
          cardKey: 'card',
          source: 'manual',
          createdAt: at,
          updatedAt: at,
        ),
      );
  return (db: db, study: StudyRepository(db, newId: () => 'unused'));
}

Future<void> _answer(AppDatabase db, DateTime at) => db
    .into(db.reviews)
    .insert(
      ReviewsCompanion.insert(
        id: 'at $at',
        cardId: 'card',
        rating: 'good',
        reviewedAt: at,
        durationMs: 1000,
        fuzzFactor: const Value(0),
        updatedAt: at,
      ),
    );

void main() {
  setUp(() => firstGoalDay = DateTime.utc(2025));
  tearDown(() => firstGoalDay = shippedGoalDay);

  final cases = (jsonDecode(
    File('../supabase/fixtures/study-goals/streak.json').readAsStringSync(),
  ) as List).cast<Map<String, Object?>>();

  test('the fixture holds cases', () => expect(cases, isNotEmpty));

  for (final each in cases) {
    final name = each['name']! as String;
    final today = _date(each['today']! as String);
    final goals = {
      for (final MapEntry(:key, :value)
          in (each['goals']! as Map<String, Object?>).entries)
        key: _row(key, value! as List),
    };
    final answered = {
      for (final day in each['answered']! as List) _date(day as String),
    };

    test('counts $name', () {
      final days = dayStates(
        goals: goals,
        answered: answered,
        first: DateTime.utc(today.year, today.month, today.day - 20),
        today: today,
      );
      expect(streakOf(days), each['streak']);
      expect(bestStreakOf(days), each['best']);
      expect(days.sublist(days.length - 7).map(_named), each['week']);
    });

    test('reads $name', () async {
      final (:db, :study) = await _device();
      for (final row in goals.values) {
        await db.into(db.studyGoals).insert(row);
      }
      for (final day in answered) {
        await _answer(db, day.add(const Duration(hours: 12)));
      }

      final now = today.add(const Duration(hours: 20));
      final week = await readRecentDays(study, now, offsetAt: _utc, atLeast: 7);
      expect(week.length, greaterThanOrEqualTo(7));
      expect(week.sublist(week.length - 7).map(_named), each['week']);
      expect(streakOf(week), each['streak']);
      expect(
        grassWith(await readGrassBefore(study, now, offsetAt: _utc), week.last),
        each['grass'],
      );
      final fewest = await readRecentDays(study, now, offsetAt: _utc);
      expect(streakOf(fewest), each['streak']);
    });
  }

  for (final each in (jsonDecode(
    File('../supabase/fixtures/study-goals/grass.json').readAsStringSync(),
  ) as List).cast<Map<String, Object?>>()) {
    test('grow the grass: ${each['name']}', () {
      final days = [
        for (final [state, times]
            in (each['days']! as List).cast<List<Object?>>())
          for (var i = 0; i < (times as int); i++)
            switch (state) {
              'met' => const DayMet(),
              'rest' => const DayRest(),
              'missed' => const DayMissed(),
              final num share => DayPartly(
                finished: (share * 100).round(),
                goal: 100,
              ),
              _ => throw StateError('$state'),
            },
      ];
      expect(
        grassWith(grassOver(days.sublist(0, days.length - 1)), days.last),
        each['grass'],
      );
    });
  }

  test('the grass is counted over a year, a day before it left out', () async {
    final (:db, :study) = await _device();
    final now = DateTime.utc(2027, 2, 10, 12);
    final first = DateTime.utc(2027, 2, 10 - 364, 4);
    // Every day since is one that held no card, so what it adds stays.
    for (var day = 1; day < 364; day++) {
      await db
          .into(db.studyGoals)
          .insert(_row(goalDay(first.add(Duration(days: day))), [0, 0, false]));
    }
    await _answer(db, first.subtract(const Duration(minutes: 1)));
    expect(await readGrassBefore(study, now, offsetAt: _utc), 0);
    await _answer(db, first);
    expect(await readGrassBefore(study, now, offsetAt: _utc), 1);
  });

  test('a goal an earlier build stored is not read while none is kept, and a '
      'day with an answer is met', () async {
    final (:db, :study) = await _device();
    final now = DateTime.utc(2027, 1, 6, 12);
    for (final day in [4, 5, 6]) {
      await _answer(db, DateTime.utc(2027, 1, day, 12));
    }
    await db.into(db.studyGoals).insert(_row('2027-01-05', [20, 1, false]));
    Future<int> streak() async =>
        streakOf(await readRecentDays(study, now, offsetAt: _utc));

    expect(await streak(), 1);
    firstGoalDay = DateTime.utc(9999);
    expect(await streak(), 3);
    expect(await readGrassBefore(study, now, offsetAt: _utc), 2);
  });

  group('the days read back', () {
    Future<int> streakAfter(
      DateTime answer,
      DateTime now,
      UtcOffsetAt offsetAt,
    ) async {
      final (:db, :study) = await _device();
      await _answer(db, answer);
      return streakOf(await readRecentDays(study, now, offsetAt: offsetAt));
    }

    test(
      'count 03:59 for the day before and 04:00 for its own, in Seoul',
      () async {
        Duration seoul(DateTime _) => const Duration(hours: 9);
        // 11:00 on 16 October in Seoul; 03:59 and 04:00 the morning before.
        final now = DateTime.utc(2026, 10, 16, 2);
        expect(
          await streakAfter(DateTime.utc(2026, 10, 14, 18, 59), now, seoul),
          0,
        );
        expect(
          await streakAfter(DateTime.utc(2026, 10, 14, 19), now, seoul),
          1,
        );
      },
    );

    test('run 25 hours over a change of offset', () async {
      // Clocks go back from UTC-7 to UTC-8 at 09:00 UTC on 1 November, so
      // 31 October runs from 11:00 UTC to 12:00 UTC the next day.
      Duration pacific(DateTime instant) =>
          instant.isBefore(DateTime.utc(2026, 11, 1, 9))
          ? const Duration(hours: -7)
          : const Duration(hours: -8);
      // On 1 November, and on 2 November, when an answer on 1 November counts.
      final first = DateTime.utc(2026, 11, 1, 20);
      final second = DateTime.utc(2026, 11, 2, 20);
      final late = DateTime.utc(2026, 11, 1, 11, 30);
      expect(await streakAfter(late, first, pacific), 1);
      expect(await streakAfter(late, second, pacific), 0);
      expect(
        await streakAfter(DateTime.utc(2026, 11, 1, 12), second, pacific),
        1,
      );
      final start = DateTime.utc(2026, 10, 31, 11);
      expect(await streakAfter(start, first, pacific), 1);
      expect(
        await streakAfter(
          start.subtract(const Duration(minutes: 1)),
          first,
          pacific,
        ),
        0,
      );
    });
  });
}
