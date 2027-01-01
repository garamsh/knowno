import 'dart:math';

import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart' hide Card;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/database/database.dart';
import 'package:knowno/deck/deck.dart';
import 'package:knowno/l10n/app_localizations.dart';
import 'package:knowno/study/src/model.dart';
import 'package:knowno/study/src/providers.dart';
import 'package:knowno/study/src/scheduler.dart';
import 'package:knowno/study/src/rust/api/engine.dart';
import 'package:knowno/study/src/analysis_read.dart';
import 'package:knowno/study/src/study_days.dart';
import 'package:knowno/study/src/study_goals.dart';
import 'package:knowno/study/src/study_repository.dart';
import 'package:knowno/study/src/today_overview.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'study_storage.dart';

/// 09:00 on 15 October 2026 at UTC: today's study day runs from 04:00.
final _now = DateTime.utc(2026, 10, 15, 9);

/// Folds nothing and recalls everything, for the 기록 tab's read.
class _Scheduler extends Fake implements Scheduler {
  /// A card is due five days after its last answer.
  @override
  Future<CardState?> fold(
    List<ReviewRow> reviews,
    List<ScheduleModelRow> models,
  ) async {
    final at = reviews
        .map((review) => review.reviewedAt)
        .reduce((a, b) => a.isAfter(b) ? a : b);
    return CardState(
      stability: 1,
      difficulty: 5,
      lastReview: at,
      due: at.add(const Duration(days: 5)),
    );
  }

  @override
  Future<List<CardState>> history(
    List<ReviewRow> reviews,
    List<ScheduleModelRow> models,
  ) async => [];

  @override
  Future<double> retrievability(CardState state, DateTime at) async => 0.9;
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets(
    "홈's last seven days count each study day's distinct cards as 기록 does",
    (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      var ids = 0;
      final cards = DeckRepository(
        db,
        clock: () => _now,
        newId: () => 'id${ids++}',
      );
      final study = StudyRepository(db, newId: () => 'review${ids++}');
      late DeckId deck;
      final card = <CardId>[];
      Future<void> answer(CardId id, DateTime at) => db
          .into(db.reviews)
          .insert(
            ReviewsCompanion.insert(
              id: 'answer${ids++}',
              cardId: id.value,
              rating: 'good',
              reviewedAt: at,
              durationMs: 3000,
              fuzzFactor: const Value(0),
              updatedAt: at,
            ),
          );
      await tester.runAsync(() async {
        deck = (await cards.createDeck('Deck')).id;
        for (var i = 0; i < 3; i++) {
          switch (await cards.addCard(
            deck,
            front: [TextContent('front $i')],
            back: [TextContent('back $i')],
          )) {
            case CardSaved(card: final saved):
              card.add(saved.id);
            case DuplicateFront():
              throw StateError('no duplicate');
          }
        }
        // Today: two cards, one of them twice.
        await answer(card[0], DateTime.utc(2026, 10, 15, 5));
        await answer(card[0], DateTime.utc(2026, 10, 15, 6));
        await answer(card[1], DateTime.utc(2026, 10, 15, 7));
        // Yesterday's study day, the last at 03:00 today, before 04:00.
        await answer(card[2], DateTime.utc(2026, 10, 14, 9));
        await answer(card[1], DateTime.utc(2026, 10, 15, 3));
        // Six study days back, the week's first, and seven, outside it.
        await answer(card[0], DateTime.utc(2026, 10, 9, 12));
        await answer(card[1], DateTime.utc(2026, 10, 8, 12));
      });
      final storage = await openStudyStorage(tester);

      TodayOverview? read;
      await _pumpReader(
        tester,
        cards: cards,
        study: study,
        deck: deck,
        storage: storage,
        onRead: (overview) => read = overview,
      );
      final analysis = (await tester.runAsync(
        () => readAnalysis(
          const [],
          cards: cards,
          repository: study,
          scheduler: _Scheduler(),
          now: _now,
          offsetAt: (_) => Duration.zero,
        ),
      ))!;

      expect(read, isNotNull, reason: 'the overview was read');
      final week = read!.week;
      // No goal is kept on these days, so one with an answer is met, and today
      // stands as its plan does.
      expect(
        [for (final day in week) day.state],
        [
          isA<DayMet>(),
          for (var day = 0; day < 4; day++) isA<DayMissed>(),
          isA<DayMet>(),
          isA<DayPartly>(),
        ],
      );
      expect(read!.progress.finished, 2);
      expect(week.first.date, DateTime.utc(2026, 10, 9));
      expect(week.last.date, DateTime.utc(2026, 10, 15));
      // 분석 counts the same streak.
      expect((read!.streak, analysis.streak), (2, 2));

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    },
  );

  testWidgets(
    "today's goal stands from the first answer, and is met once the cards left "
    'are deleted',
    (tester) async {
      firstGoalDay = DateTime.utc(2026, 10);
      addTearDown(() => firstGoalDay = shippedGoalDay);
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      var ids = 0;
      final cards = DeckRepository(
        db,
        clock: () => _now,
        newId: () => 'id${ids++}',
      );
      final study = StudyRepository(db, newId: () => 'review${ids++}');
      final storage = await openStudyStorage(tester);
      late DeckId deck;
      final card = <CardId>[];
      await tester.runAsync(() async {
        deck = (await cards.createDeck('Deck')).id;
        for (final front in ['a', 'b']) {
          final saved = await cards.addCard(
            deck,
            front: [TextContent(front)],
            back: [TextContent(front)],
          );
          card.add((saved as CardSaved).card.id);
        }
        // b was answered the day before and is due, so one answer is not the
        // whole day.
        final at = _now.subtract(const Duration(days: 1));
        await study.record(
          card[1],
          [
            Review(
              id: study.newReviewId(),
              cardId: card[1],
              answer: Answer.know,
              reviewedAt: at,
              duration: const Duration(seconds: 2),
              fuzzFactor: FuzzFactor.draw(Random(0)),
            ),
          ],
          (_, _) async =>
              CardState(stability: 1, difficulty: 5, lastReview: at, due: _now),
          at: at,
        );
      });
      Future<List<(String, int, int, bool)>> days() async => [
        for (final row in (await tester.runAsync(
          () => db.select(db.studyGoals).get(),
        ))!)
          (row.day, row.goal, row.finished, row.met),
      ];

      await _pumpReader(
        tester,
        cards: cards,
        study: study,
        deck: deck,
        storage: storage,
      );
      expect(await days(), isEmpty);

      await tester.runAsync(
        () => study.record(
          card[0],
          [
            Review(
              id: study.newReviewId(),
              cardId: card[0],
              answer: Answer.know,
              reviewedAt: _now,
              duration: const Duration(seconds: 2),
              fuzzFactor: FuzzFactor.draw(Random(0)),
            ),
          ],
          (_, _) async => CardState(
            stability: 1,
            difficulty: 5,
            lastReview: _now,
            due: _now.add(const Duration(days: 2)),
          ),
          at: _now,
        ),
      );
      await _settle(tester);
      expect(await days(), [('2026-10-15', 2, 1, false)]);

      await tester.runAsync(() => cards.deleteCard(card[1]));
      await _settle(tester);
      expect(await days(), [('2026-10-15', 2, 1, true)]);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    },
  );
}

/// Draws a [TodayOverviewReader] over [deck] and waits for its read, which
/// [onRead] takes.
Future<void> _pumpReader(
  WidgetTester tester, {
  required DeckRepository cards,
  required StudyRepository study,
  required DeckId deck,
  required SharedPreferencesWithCache storage,
  void Function(TodayOverview overview)? onRead,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        deckRepositoryProvider.overrideWithValue(cards),
        studyRepositoryProvider.overrideWithValue(study),
        schedulerProvider.overrideWithValue(_Scheduler()),
        studyClockProvider.overrideWithValue(() => _now),
        studyZoneProvider.overrideWithValue((_) => Duration.zero),
        studyRandomProvider.overrideWithValue((_) => Random(0)),
        studyStorageProvider.overrideWithValue(storage),
        deckStorageProvider.overrideWithValue(storage),
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: TodayOverviewReader(
          decks: DeckSelection(deck),
          builder: (context, overview) {
            if (overview is TodayOverview) onRead?.call(overview);
            return const SizedBox();
          },
        ),
      ),
    ),
  );
  await _settle(tester);
}

/// Lets the reads and writes under way in [tester]'s real time end, and the
/// read a change asks for once it has been quiet (`StudyChanges`).
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pump(const Duration(milliseconds: 400));
  }
}
