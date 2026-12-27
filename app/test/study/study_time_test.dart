import 'dart:math';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/database/database.dart';
import 'package:knowno/deck/deck.dart';
import 'package:knowno/study/src/failure.dart';
import 'package:knowno/study/src/model.dart';
import 'package:knowno/study/src/queue.dart';
import 'package:knowno/study/src/rust/api/engine.dart';
import 'package:knowno/study/src/study_repository.dart';
import 'package:knowno/study/src/study_time.dart';

import 'fixtures.dart';

/// A study day of [reviews] review cards at [reviewMs] each and [firsts] new
/// cards at [firstMs] each, every card answered once, with [firstMisses] and
/// [reviewMisses] of them missed.
StudyDayTotal _day({
  int reviews = 20,
  int reviewMs = 4000,
  int firsts = 20,
  int firstMs = 8000,
  int firstMisses = 0,
  int reviewMisses = 0,
}) => (
  reviewMs: reviews * reviewMs,
  reviews: reviews,
  firstMs: firsts * firstMs,
  firstAnswers: firsts,
  reviewCards: reviews,
  firstMisses: firstMisses,
  reviewMisses: reviewMisses,
);

Pace _pace(List<StudyDayTotal> days) => paceOf(days, model: Model.fsrs7);

DayLoad _load(List<StudyDayTotal> days, {required int due}) =>
    DayLoad.of(days, due: due, model: Model.fsrs7);

/// The time of one answer over [days] by ADR 0085: the mean, each day weighted.
int _answerMs(
  List<StudyDayTotal> days,
  int Function(StudyDayTotal) ms,
  int Function(StudyDayTotal) n,
) {
  var time = 0.0;
  var number = 0.0;
  for (final (index, day) in days.indexed) {
    final weight = pow(0.5, (days.length - 1 - index) / paceHalfLife);
    time += weight * ms(day);
    number += weight * n(day);
  }
  return days.isEmpty ? defaultAnswerMs : (time / number).round();
}

/// UTC as the device's time zone.
Duration _utc(DateTime _) => Duration.zero;

/// 09:00 UTC on 14 October, five hours into the study day.
final _now = DateTime.utc(2026, 10, 14, 9);

/// Counts the reads of every stored state, one for each read of the day, and
/// [fails] them.
class _CountedReads extends StudyRepository {
  _CountedReads(super.db, {required super.newId});

  var reads = 0;
  var fails = false;

  @override
  Future<Map<CardId, CardState>> allStates() {
    reads++;
    if (fails) throw const StudyStorageFailure(FormatException('unreadable'));
    return super.allStates();
  }
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  // The figures themselves are held to the shared fixture, in
  // study_plan_fixture_test.dart.
  group('the figure', () {
    test('a card is expected to take the answers the user\'s misses bring, at the user\'s own times, a new card and a review apart', () {
      // 980 of each kind with the 20 the defaults count as: a first answer
      // takes 8.04 s and a later one 4.12 s; 49.2% of the review cards are
      // missed, and 10.28% of the new.
      final days = [
        _day(reviews: 980, firsts: 980, reviewMisses: 490, firstMisses: 98),
      ];

      // 4.12 s x (1 + 0.492 / 0.85), and
      // 8.04 s + 4.12 s x 0.1028 x (1 / 0.85 + 1 + 0.1 / 0.85).
      expect(_pace(days), const Pace(reviewMs: 6505, firstMs: 9012));
      // Under FSRS-6 a new card known after a miss does not come once more.
      expect(
        paceOf(days, model: Model.fsrs6),
        const Pace(reviewMs: 6505, firstMs: 8538),
      );
      // Control: with none missed each takes little more than its one answer.
      expect(
        _pace([_day(reviews: 980, firsts: 980)]),
        const Pace(reviewMs: 4130, firstMs: 8085),
      );
    });

    test('the default is 20 minutes, the minutes run from 5 to 180 in steps of 5, and with no history the first day takes 19 new cards', () {
      expect(defaultDailyMinutes, 20);
      expect((minDailyMinutes, maxDailyMinutes), (5, 180));
      expect(dailyMinuteStep, 5);
      expect(_pace(const []), const Pace(reviewMs: 11176, firstMs: 15506));
      final load = _load(const [], due: 0);
      expect(load.newCards(defaultDailyMinutes), 19);
    });

    test('a day finished by ADR 0085\'s figure is finished by this one, whatever the history', () {
      final random = Random(1);
      var closer = 0;
      for (var each = 0; each < 500; each++) {
        final days = [
          for (var day = random.nextInt(30); day > 0; day--)
            _day(
              reviews: 20 + random.nextInt(60),
              reviewMs: 3000 + random.nextInt(12000),
              firsts: 20,
              firstMs: 3000 + random.nextInt(12000),
            ),
        ];
        final due = random.nextInt(120);
        final minutes = 5 + random.nextInt(30);
        final review = _answerMs(
          days,
          (day) => day.reviewMs,
          (day) => day.reviews,
        );
        final first = _answerMs(
          days,
          (day) => day.firstMs,
          (day) => day.firstAnswers,
        );
        final before = max(0, (minutes * 60000 - due * review) ~/ first);
        final load = _load(days, due: due);
        final day = StudyDay.at(
          _now,
          firstAnswers: {
            for (var card = 0; card < before; card++) CardId('new $card'): _now,
          },
          newCards: load.newCards(minutes),
          offsetAt: _utc,
        );

        expect(day.newCardsLeft, 0, reason: '$due due, $minutes minutes');
        if (load.newCards(minutes) == before) closer++;
      }
      // Control: some days are held by that figure alone.
      expect(closer, greaterThan(0));
    });

    test('the days until the last new card is first answered: none when today takes them all, then as many days of the daily figure as the rest needs, and never with none a day', () {
      int? days(int remaining, int todayTakes, int perDay) => daysToStartAll(
        remaining: remaining,
        today: todayTakes,
        perDay: perDay,
      );

      expect(days(10, 15, 15), 0);
      expect(days(15, 15, 15), 0);
      // 85 left after today, 15 a day: the sixth day after today.
      expect(days(100, 15, 15), 6);
      expect(days(16, 15, 15), 1);
      // 30 left after today, 15 a day: exactly two more days.
      expect(days(45, 15, 15), 2);
      // Control: none a day after today never takes them all.
      expect(days(16, 15, 0), isNull);
      expect(days(15, 15, 0), 0);
    });

    test(
      'a recent fast week outweighs an older slow month in the review pace',
      () {
        // 23 study days of reviews at 8 s, then 7 at 4 s, ten reviews each.
        final days = [
          ...List.filled(23, _day(reviews: 10, reviewMs: 8000)),
          ...List.filled(7, _day(reviews: 10)),
        ];

        // Nearer the 4.4 s of a month like the week than the 8.2 s of one like
        // the month.
        expect(_pace(days).reviewMs, 6194);
      },
    );

    test(
      'the pace moves from the defaults to the user\'s own as the answers come',
      () {
        int after(int count) =>
            _pace([_day(reviews: count, firsts: count)]).reviewMs;

        // 11.2 s with no answer, half way at as many as the defaults count as,
        // then the user's 4 s.
        expect([0, 20, 980, 100000].map(after), [11176, 7412, 4130, 4001]);
      },
    );

    test('a day takes one review at least, however long a card takes', () {
      expect(_load([_day(reviewMs: 100000)], due: 9).reviews(5), 5);
      expect(_load([_day(reviewMs: 800000)], due: 9).reviews(5), 1);
    });

    test('answers of no time still give a day its cards', () {
      final load = _load([_day(reviewMs: 0, firstMs: 0)], due: 0);

      expect(load.newCards(5), 10);
    });
  });

  group('the study days read', () {
    late AppDatabase db;
    late StudyRepository study;
    var ids = 0;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      study = StudyRepository(db, newId: () => 'review${ids++}');
      await db
          .into(db.decks)
          .insert(
            DecksCompanion.insert(
              id: 'deck',
              name: 'French',
              createdAt: _now,
              updatedAt: _now,
            ),
          );
    });
    tearDown(() => db.close());

    /// Stores answers to [card] at [times], each of [duration], with
    /// [state] after them.
    Future<void> answer(
      String card,
      List<DateTime> times, {
      Duration duration = const Duration(seconds: 6),
      CardState? state,
    }) async {
      await db
          .into(db.cards)
          .insertOnConflictUpdate(
            CardsCompanion.insert(
              id: card,
              deckId: 'deck',
              front: '[]',
              back: '[]',
              cardKey: card,
              source: 'manual',
              createdAt: _now,
              updatedAt: _now,
            ),
          );
      await study.record(
        CardId(card),
        [
          for (final at in times)
            Review(
              id: study.newReviewId(),
              cardId: CardId(card),
              answer: Answer.know,
              reviewedAt: at,
              duration: duration,
              fuzzFactor: FuzzFactor.draw(FirstDraw()),
            ),
        ],
        (_, _) async =>
            state ??
            CardState(
              stability: 30,
              difficulty: 5,
              lastReview: times.last,
              due: times.last.add(const Duration(days: 30)),
            ),
        at: times.last,
      );
    }

    /// 10:00 UTC [days] study days before [_now]'s.
    DateTime daysAgo(int days) => DateTime.utc(2026, 10, 14 - days, 10);

    test('days without an answer are left out, so the window holds the latest study days whatever rest lies between them', () async {
      // An answer of 6 s on every other day: five study days, four rests.
      for (final days in [9, 7, 5, 3, 1]) {
        await answer('card $days', [daysAgo(days)]);
      }

      final read = await readStudyDays(study, studyDayStart(_now, _utc), _utc);

      expect(read, hasLength(5));
      expect(read.first.firstMs, 6000);
    });

    test('each answer counts at most 30 s, and the stored one keeps its whole time', () async {
      await answer('idle', [daysAgo(1)], duration: const Duration(minutes: 10));

      final read = await readStudyDays(study, studyDayStart(_now, _utc), _utc);

      expect(read.single.firstMs, 30000);
      final stored = await db.select(db.reviews).getSingle();
      expect(stored.durationMs, 600000);
    });

    test('only the latest 30 study days are read, so a device holding more history computes the same figure', () async {
      // 30 study days, each of two cards answered twice in 6 s.
      for (var days = 1; days <= 30; days++) {
        for (final name in ['a', 'b']) {
          await answer('card $days $name', [
            daysAgo(days),
            daysAgo(days).add(const Duration(minutes: 1)),
          ]);
        }
      }
      final window = await readStudyDays(
        study,
        studyDayStart(_now, _utc),
        _utc,
      );
      final (:day, :load, started: _, dailyMinutes: _) = await readStudyDay(
        study,
        _now,
        _utc,
      );
      expect(window, hasLength(30));
      // 20 min / (8 s a new card + 4 reviews at 7.8 s).
      expect(day.newCardsLeft, 30);

      // Ten earlier study days of 25 s answers, before the window: the longer
      // history another device holds, of a card with no state, so only the
      // reviews differ.
      await db.batch((batch) {
        batch.insert(
          db.cards,
          CardsCompanion.insert(
            id: 'old',
            deckId: 'deck',
            front: '[]',
            back: '[]',
            cardKey: 'old',
            source: 'manual',
            createdAt: _now,
            updatedAt: _now,
          ),
        );
        for (var days = 31; days <= 40; days++) {
          batch.insert(
            db.reviews,
            ReviewsCompanion.insert(
              id: 'old $days',
              cardId: 'old',
              rating: 'good',
              reviewedAt: daysAgo(days),
              durationMs: 25000,
              updatedAt: daysAgo(days),
            ),
          );
        }
      });

      expect(
        await readStudyDays(study, studyDayStart(_now, _utc), _utc),
        window,
      );
      final (day: same, load: sameLoad, started: _, dailyMinutes: _) =
          await readStudyDay(study, _now, _utc);
      expect(same.newCardsLeft, day.newCardsLeft);
      expect(sameLoad.pace, load.pace);
      // Control: an answer inside the window is read.
      await answer('inside', [
        daysAgo(1),
      ], duration: const Duration(seconds: 25));
      expect(
        await readStudyDays(study, studyDayStart(_now, _utc), _utc),
        isNot(window),
      );
    });

    test('the day\'s new cards are read as the day stood when it started, so answering in it changes them only by the new cards taken', () async {
      // Five study days of four cards, each answered twice in 25 s, and four
      // cards due today after a 2-day interval.
      for (var days = 1; days <= 5; days++) {
        for (final name in ['a', 'b', 'c', 'd']) {
          await answer('history $days $name', [
            daysAgo(days),
            daysAgo(days).add(const Duration(minutes: 1)),
          ], duration: const Duration(seconds: 25));
        }
      }
      final dueAt = DateTime.utc(2026, 10, 14, 6);
      final due = ['due 1', 'due 2', 'due 3', 'due 4'];
      for (final card in due) {
        await answer(
          card,
          [dueAt.subtract(const Duration(days: 2))],
          state: CardState(
            stability: 2,
            difficulty: 5,
            lastReview: dueAt.subtract(const Duration(days: 2)),
            due: dueAt,
          ),
        );
      }
      final (day: before, load: _, started: _, dailyMinutes: _) =
          await readStudyDay(study, _now, _utc);

      // Every due card answered at its due time, and a new card first answered.
      for (final card in due) {
        await answer(card, [dueAt]);
      }
      await answer('new', [dueAt.add(const Duration(minutes: 1))]);
      final (day: after, load: _, started: _, dailyMinutes: _) =
          await readStudyDay(study, _now, _utc);

      // The figure leaves room for more than the one new card taken, and is
      // the same before and after, less that card.
      expect(before.newCardsLeft, greaterThan(1));
      expect(after.newCardsLeft, before.newCardsLeft - 1);
    });

    test('the daily minutes the user stores apply to today at once, and the default holds until then', () async {
      await answer('known', [daysAgo(1)]);
      final (day: unset, :load, started: _, dailyMinutes: _) =
          await readStudyDay(study, _now, _utc);
      expect(await study.dailyMinutes(), isNull);
      expect(unset.newCardsLeft, load.newCards(defaultDailyMinutes));

      await study.setDailyMinutes(5, at: _now);
      final (day: changed, load: _, started: _, dailyMinutes: _) =
          await readStudyDay(study, _now, _utc);

      expect(await study.dailyMinutes(), 5);
      expect(changed.newCardsLeft, load.newCards(5));
      expect(changed.newCardsLeft, lessThan(unset.newCardsLeft));
      final row = await db.select(db.studySettings).getSingle();
      expect((row.dailyMinutes, row.dirty), (5, true));
    });

    test('the counts share one read of the day until a row it comes from is written or the next day starts', () async {
      var now = _now;
      final counted = _CountedReads(db, newId: () => 'unused');
      final reader = StudyDayReader(counted, () => now, _utc);
      addTearDown(reader.close);
      await answer('known', [daysAgo(1)]);

      final [first, second] = await Future.wait([reader.read(), reader.read()]);
      expect(await reader.read(), first);
      expect(second, first);
      expect(counted.reads, 1);

      await counted.setDailyMinutes(5, at: _now);
      expect((await reader.read()).dailyMinutes, 5);
      expect(counted.reads, 2);

      await answer('new', [_now]);
      expect((await reader.read()).started, first.started + 1);
      expect(counted.reads, 3);

      // An answer still being written when the day is asked for is in it.
      final written = counted.queueWrite(() => answer('newer', [_now]));
      expect((await reader.read()).started, first.started + 2);
      await written;

      final reads = counted.reads;
      now = _now.add(const Duration(days: 1));
      expect((await reader.read()).started, 0);
      expect(counted.reads, reads + 1);
    });

    test('a day that could not be read is read again', () async {
      final counted = _CountedReads(db, newId: () => 'unused')..fails = true;
      final reader = StudyDayReader(counted, () => _now, _utc);
      addTearDown(reader.close);

      await expectLater(reader.read(), throwsA(isA<StudyStorageFailure>()));
      counted.fails = false;
      expect((await reader.read()).started, 0);
    });
  });
}
