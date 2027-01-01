import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart' hide Card;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/database/database.dart';
import 'package:knowno/deck/deck.dart';
import 'package:knowno/design/theme.dart';
import 'package:knowno/l10n/app_localizations.dart';
import 'package:knowno/study/src/analysis_read.dart';
import 'package:knowno/study/src/current_card.dart';
import 'package:knowno/study/src/day_progress.dart';
import 'package:knowno/study/src/model.dart';
import 'package:knowno/study/src/moment_card.dart';
import 'package:knowno/study/src/previous_card.dart';
import 'package:knowno/study/src/providers.dart';
import 'package:knowno/study/src/rust/api/engine.dart' show Answer;
import 'package:knowno/study/src/scheduler.dart';
import 'package:knowno/study/src/study_goals.dart';
import 'package:knowno/study/src/study_repository.dart';
import 'package:knowno/study/src/study_screen.dart';
import 'package:knowno/study/src/today_counter.dart';
import 'package:knowno/study/src/today_overview.dart';

import 'fixtures.dart';
import 'study_storage.dart';

/// 09:00 on 14 October 2026 at UTC, five hours into the study day.
final _now = DateTime.utc(2026, 10, 14, 9);

Duration _utc(DateTime _) => Duration.zero;

/// A deck of [names] on a device of its own.
final class _Device {
  _Device(this.db, this.cards, this.study, this.deck, this.ids);

  final AppDatabase db;
  final DeckRepository cards;
  final StudyRepository study;
  final DeckId deck;
  final List<CardId> ids;

  Future<(List<ReviewRow>, List<CardMemoryRow>)> rows() async => (
    await db.select(db.reviews).get(),
    await db.select(db.cardMemories).get(),
  );

  /// Stores a "Know" to [card] at [at], next due at [due].
  Future<void> answer(CardId card, DateTime at, {required DateTime due}) =>
      study.record(
        card,
        [
          Review(
            id: study.newReviewId(),
            cardId: card,
            answer: Answer.know,
            reviewedAt: at,
            duration: const Duration(seconds: 2),
            fuzzFactor: FuzzFactor.draw(FirstDraw()),
          ),
        ],
        (_, _) async =>
            CardState(stability: 3, difficulty: 5, lastReview: at, due: due),
        at: at,
      );
}

Future<_Device> _device(WidgetTester tester, List<String> names) async {
  final db = AppDatabase(NativeDatabase.memory());
  addTearDown(db.close);
  var ids = 0;
  final cards = DeckRepository(
    db,
    clock: () => DateTime.utc(2026, 9, 1).add(Duration(minutes: ids)),
    newId: () => 'id${ids++}',
  );
  final study = StudyRepository(db, newId: () => 'review${ids++}');
  return (await tester.runAsync(() async {
    final deck = await cards.createDeck('French');
    final added = <CardId>[];
    for (final name in names) {
      final saved = await cards.addCard(
        deck.id,
        front: [TextContent('$name front')],
        back: [TextContent('$name back')],
      );
      added.add((saved as CardSaved).card.id);
    }
    return _Device(db, cards, study, deck.id, added);
  }))!;
}

/// Lets the reads and writes under way end, and what follows them show.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pump(const Duration(milliseconds: 400));
  }
}

Future<void> _pump(
  WidgetTester tester,
  _Device device,
  Widget home, {
  bool disableAnimations = false,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final scheduler = (await tester.runAsync(Scheduler.load))!;
  final storage = await openStudyStorage(tester);
  await tester.runAsync(() => storage.setBool(studyCoachShownKey, true));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        deckRepositoryProvider.overrideWithValue(device.cards),
        studyRepositoryProvider.overrideWithValue(device.study),
        schedulerProvider.overrideWithValue(scheduler),
        studyClockProvider.overrideWithValue(() => _now),
        studyZoneProvider.overrideWithValue(_utc),
        studyRandomProvider.overrideWithValue((_) => FirstDraw()),
        studyStorageProvider.overrideWithValue(storage),
        deckStorageProvider.overrideWithValue(storage),
      ],
      child: MaterialApp(
        theme: lightTheme,
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(disableAnimations: disableAnimations),
          child: child!,
        ),
        home: home,
      ),
    ),
  );
  await _settle(tester);
}

/// Takes the screen down and lets its timers end.
Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

Future<void> _swipe(WidgetTester tester, Finder card, double dx) async {
  await tester.timedDrag(card, Offset(dx, 0), const Duration(seconds: 1));
  await _settle(tester);
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets('opening 홈, the notes and 분석 changes no answer and no card\'s '
      'memory', (tester) async {
    firstGoalDay = DateTime.utc(2026, 10);
    addTearDown(() => firstGoalDay = shippedGoalDay);
    final device = await _device(tester, ['due', 'ahead', 'new']);
    await tester.runAsync(() async {
      await device.answer(
        device.ids[0],
        DateTime.utc(2026, 10, 10, 9),
        due: DateTime.utc(2026, 10, 14, 8),
      );
      await device.answer(
        device.ids[1],
        DateTime.utc(2026, 10, 10, 9),
        due: DateTime.utc(2026, 10, 30),
      );
    });
    final before = (await tester.runAsync(device.rows))!;
    expect((before.$1.length, before.$2.length), (2, 2));
    final decks = DeckSelection(device.deck);

    TodayOverview? home;
    TodayCounted? note;
    await _pump(
      tester,
      device,
      TodayOverviewReader(
        decks: decks,
        builder: (context, read) {
          if (read is TodayOverview) home = read;
          return TodayCounter(
            decks: decks,
            builder: (context, count) {
              if (count is TodayCounted) note = count;
              return const SizedBox();
            },
          );
        },
      ),
    );
    final scheduler = (await tester.runAsync(Scheduler.load))!;
    final analysis = await tester.runAsync(
      () async => readAnalysis(
        await device.cards.watchDecks().first,
        cards: device.cards,
        repository: device.study,
        scheduler: scheduler,
        now: _now,
        offsetAt: _utc,
      ),
    );

    // Control: each was read.
    expect(home?.progress.goal, isPositive);
    expect(note?.due, 1);
    expect(analysis, isNotNull);
    final after = (await tester.runAsync(device.rows))!;
    expect(after.$1, before.$1);
    expect(after.$2, before.$2);
    await _close(tester);
  });

  testWidgets('홈 keeps each day gone by with no review due as a rest', (
    tester,
  ) async {
    firstGoalDay = DateTime.utc(2026, 10);
    addTearDown(() => firstGoalDay = shippedGoalDay);
    final device = await _device(tester, ['a']);
    await tester.runAsync(
      () => device.answer(
        device.ids[0],
        DateTime.utc(2026, 10, 11, 9),
        due: DateTime.utc(2026, 10, 30),
      ),
    );

    await _pump(
      tester,
      device,
      TodayOverviewReader(
        decks: DeckSelection(device.deck),
        builder: (_, _) => const SizedBox(),
      ),
    );

    final kept = (await tester.runAsync(device.study.goals))!;
    expect(
      [
        for (final row
            in kept.values.toList()..sort((a, b) => a.day.compareTo(b.day)))
          (row.day, row.goal),
      ],
      [('2026-10-12', 0), ('2026-10-13', 0)],
    );
    await _close(tester);
  });

  testWidgets('the goal stored with the first answer of a day is the one the '
      'screen showed', (tester) async {
    firstGoalDay = DateTime.utc(2026, 10);
    addTearDown(() => firstGoalDay = shippedGoalDay);
    final device = await _device(tester, ['a', 'b', 'c']);
    final scheduler = (await tester.runAsync(Scheduler.load))!;
    final shown = (await tester.runAsync(
      () => readDayProgress(device.cards, device.study, scheduler, _now, _utc),
    ))!;
    expect(shown.goal, 3);

    await _pump(tester, device, StudyScreen(decks: DeckSelection(device.deck)));
    expect(find.textContaining('/ ${shown.goal}'), findsOneWidget);
    await _swipe(tester, find.byType(CurrentCard), 200);

    final row = (await tester.runAsync(device.study.goals))!['2026-10-14']!;
    expect((row.goal, row.finished, row.met), (shown.goal, 1, true));
    await _close(tester);
  });

  for (final still in [false, true]) {
    testWidgets(
      'the answer that reaches the goal says so once, and the last card still '
      'takes a change${still ? ', with motion reduced' : ''}',
      (tester) async {
        final device = await _device(tester, ['a', 'b']);
        await _pump(
          tester,
          device,
          StudyScreen(decks: DeckSelection(device.deck)),
          disableAnimations: still,
        );
        await _swipe(tester, find.byType(CurrentCard), 200);
        expect(find.byType(MomentCard), findsNothing);
        await tester.timedDrag(
          find.byType(CurrentCard),
          const Offset(200, 0),
          const Duration(seconds: 1),
        );
        // While the notice is still coming in.
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text("Today's goal met"), findsOneWidget);

        await _swipe(tester, find.byType(PreviousCardView).last, -200);

        expect(find.text("Today's goal met"), findsOneWidget);
        final ratings = (await tester.runAsync(device.rows))!.$1;
        expect([for (final review in ratings) review.rating]..sort(), [
          'again',
          'good',
        ]);
        await _close(tester);
      },
    );
  }
}
