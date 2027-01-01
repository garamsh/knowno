import 'dart:math';

import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart' hide Card;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/database/database.dart';
import 'package:knowno/deck/deck.dart';
import 'package:knowno/design/theme.dart';
import 'package:knowno/design/word_break.dart';
import 'package:knowno/l10n/app_localizations.dart';
import 'package:knowno/study/src/model.dart';
import 'package:knowno/study/src/analysis_read.dart';
import 'package:knowno/study/src/providers.dart';
import 'package:knowno/study/src/scheduler.dart';
import 'package:knowno/study/src/study_goals.dart';
import 'package:knowno/study/src/study_repository.dart';
import 'package:knowno/study/study.dart' show AnalysisView, Model;

import 'study_storage.dart';

/// 09:00 UTC on Thursday 15 October, five hours into the study day.
final _now = DateTime.utc(2026, 10, 15, 9);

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
  Future<double> retrievability(CardState state, DateTime at) async =>
      state.difficulty / 10;

  /// Knows every card, to come back after a month.
  @override
  Future<List<StudiedCard>> studyAhead(
    List<CardState?> cards,
    Model model, {
    required DateTime at,
    required DateTime until,
    required DateTime dayEnd,
    required double misses,
    required int before,
  }) async => [
    for (final _ in cards)
      (
        state: CardState(
          stability: 30,
          difficulty: 5,
          lastReview: at,
          due: at.add(const Duration(days: 30)),
        ),
        missed: false,
        answers: 1,
      ),
  ];
}

/// A note in an in-memory database whose cards hold [answers], each answered
/// card recalled at [recall] and due in five days.
Future<(AppDatabase, DeckRepository)> _seed(
  Map<String, List<(String, DateTime)>> answers, {
  double recall = 0.9,
}) async {
  final db = AppDatabase(NativeDatabase.memory());
  addTearDown(db.close);
  var ids = 0;
  final cards = DeckRepository(
    db,
    clock: () => DateTime.utc(2026, 8, 1),
    newId: () => 'id${ids++}',
  );
  final deck = await cards.createDeck('French');
  for (final MapEntry(key: name, value: given) in answers.entries) {
    final card = switch (await cards.addCard(
      deck.id,
      front: [TextContent(name)],
      back: [TextContent('$name back')],
    )) {
      CardSaved(:final card) => card.id,
      DuplicateFront() => fail('the setup saved a duplicate'),
    };
    for (final (rating, at) in given) {
      await db
          .into(db.reviews)
          .insert(
            ReviewsCompanion.insert(
              id: 'review${ids++}',
              cardId: card.value,
              rating: rating,
              reviewedAt: at,
              durationMs: 30000,
              fuzzFactor: const Value(0),
              updatedAt: at,
            ),
          );
    }
    if (given.isNotEmpty) {
      await db
          .into(db.cardMemories)
          .insert(
            CardMemoriesCompanion.insert(
              cardId: card.value,
              model: 6,
              reviewCount: given.length,
              stability: 5,
              difficulty: recall * 10,
              lastReview: given.last.$2,
              due: _now.add(const Duration(days: 5)),
              updatedAt: given.last.$2,
            ),
          );
    }
  }
  return (db, cards);
}

/// The 분석 view over [seed]'s notes, at a height that shows every panel.
Future<List<Deck>> _pump(
  WidgetTester tester,
  (AppDatabase, DeckRepository) seed, {
  double textScale = 1,
  ThemeData? theme,
  Size size = const Size(390, 2400),
}) async {
  final (db, cards) = seed;
  final opened = <Deck>[];
  final decks = await tester.runAsync(() => cards.watchDecks().first);
  final storage = await openStudyStorage(tester);
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        deckRepositoryProvider.overrideWithValue(cards),
        studyRepositoryProvider.overrideWithValue(
          StudyRepository(db, newId: () => 'unused'),
        ),
        schedulerProvider.overrideWithValue(_Scheduler()),
        studyClockProvider.overrideWithValue(() => _now),
        studyZoneProvider.overrideWithValue((_) => Duration.zero),
        studyRandomProvider.overrideWithValue((_) => Random(0)),
        studyStorageProvider.overrideWithValue(storage),
        deckStorageProvider.overrideWithValue(storage),
      ],
      child: MaterialApp(
        theme: theme ?? lightTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: CustomScrollView(
            slivers: [AnalysisView(all: decks!, onOpenDeck: opened.add)],
          ),
        ),
      ),
    ),
  );
  await _settle(tester);
  return opened;
}

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 200)),
  );
  await tester.pumpAndSettle();
}

/// The answers of a card first answered on 1 October, then "Don't know" on
/// [missed] of the five days after and "Know" on the others.
List<(String, DateTime)> _answers(int missed) => [
  for (var day = 0; day <= 5; day++)
    (
      day > 0 && day <= missed ? 'again' : 'good',
      DateTime.utc(2026, 10, 1 + day, 9),
    ),
];

/// Six cards with five reviews each: 30 reviews, the first [missing] cards
/// missed on three of them.
Map<String, List<(String, DateTime)>> _thirty(int missing) => {
  for (var card = 0; card < 6; card++)
    'card$card': _answers(card < missing ? 3 : 0),
};

/// The text [value] as the screen draws it, its words kept whole.
Finder _words(String value) => find.text(keepWords(value));

void main() {
  // Past the size of one read and of what is computed beside the screen.
  test('every answer of a long history is read and counted', () async {
    final (db, cards) = await _seed({
      for (var card = 0; card < 3; card++)
        'card $card': [
          for (var n = 0; n < 700; n++)
            ('good', _now.subtract(Duration(days: n % 50, seconds: n))),
        ],
    });

    final read = await readAnalysis(
      await cards.watchDecks().first,
      cards: cards,
      repository: StudyRepository(db, newId: () => 'none'),
      scheduler: _Scheduler(),
      now: _now,
      offsetAt: (_) => Duration.zero,
    );

    final time = read.analysis.studied.values
        .map((day) => day.time)
        .reduce((a, b) => a + b);
    expect(time, const Duration(seconds: 2100 * 30));
    expect(read.analysis.reviewed, 3);
  });

  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  testWidgets('a note under 90% is named with its share rounded down, and its '
      'cards missed three days with their counts', (tester) async {
    final seed = (await tester.runAsync(() => _seed(_thirty(2))))!;
    await _pump(tester, seed);

    expect(_words('You miss French most often'), findsOneWidget);
    expect(_words('Notes you get stuck on'), findsOneWidget);
    // 24 of 30 known.
    expect(find.textContaining('80%', findRichText: true), findsOneWidget);
    expect(_words('card0 back'), findsOneWidget);
    expect(
      find.textContaining('3× missed', findRichText: true),
      findsNWidgets(2),
    );
    expect(find.textContaining(keepWords('See all')), findsNothing);
    expect(_words('Still getting to know you'), findsNothing);
    expect(find.text('About to be forgotten'), findsNothing);
  });

  testWidgets('a note at 90% or more hides the stuck notes and keeps the '
      'missed cards', (tester) async {
    final seed = (await tester.runAsync(() => _seed(_thirty(1))))!;
    await _pump(tester, seed);

    expect(_words('Notes you get stuck on'), findsNothing);
    expect(_words('Cards you often miss'), findsOneWidget);
  });

  testWidgets('the streak ends at a day whose goal was not met', (
    tester,
  ) async {
    firstGoalDay = DateTime.utc(2026, 10);
    addTearDown(() => firstGoalDay = shippedGoalDay);
    final seed = (await tester.runAsync(
      () => _seed({
        'a': [
          for (var day = 13; day <= 15; day++)
            ('good', DateTime.utc(2026, 10, day, 6)),
        ],
      }),
    ))!;
    await tester.runAsync(
      () => seed.$1
          .into(seed.$1.studyGoals)
          .insert(
            StudyGoalsCompanion.insert(
              day: '2026-10-14',
              goal: 2,
              finished: 1,
              met: false,
              updatedAt: _now,
            ),
          ),
    );
    await _pump(tester, seed);

    // Three days in a row hold an answer; only today counts.
    expect(find.text('1 day'), findsOneWidget);
    expect(find.text('3 days'), findsNothing);
  });

  testWidgets('too few reviews show that it is still learning', (tester) async {
    final seed = (await tester.runAsync(() => _seed({'a': _answers(3)})))!;
    await _pump(tester, seed);

    expect(_words('Still getting to know you'), findsOneWidget);
    expect(_words('Notes you get stuck on'), findsNothing);
    expect(_words('Cards you often miss'), findsOneWidget);
  });

  testWidgets('more than three missed cards are all listed one screen on', (
    tester,
  ) async {
    final seed = (await tester.runAsync(() => _seed(_thirty(4))))!;
    await _pump(tester, seed);
    final missed = find.textContaining('3× missed', findRichText: true);
    expect(missed, findsNWidgets(3));

    await tester.tap(_words('See all 4'));
    await tester.pumpAndSettle();

    expect(missed, findsNWidgets(4));
  });

  testWidgets('fading cards have their own line', (tester) async {
    final seed = (await tester.runAsync(
      () => _seed({'a': _answers(0)}, recall: 0.5),
    ))!;
    await _pump(tester, seed);

    expect(find.text('About to be forgotten'), findsOneWidget);
  });

  testWidgets('with nothing left today, studying a stuck note opens it', (
    tester,
  ) async {
    final seed = (await tester.runAsync(() => _seed(_thirty(2))))!;
    final opened = await _pump(tester, seed);

    await tester.tap(_words('Study'));
    await _settle(tester);

    expect([for (final deck in opened) deck.name], ['French']);
  });

  testWidgets('nothing studied says so', (tester) async {
    final seed = (await tester.runAsync(() => _seed({'a': const []})))!;
    await _pump(tester, seed);

    expect(_words('Nothing studied yet'), findsOneWidget);
    expect(_words('Cards you remember now'), findsNothing);
  });

  testWidgets('the calendar shows the chosen day', (tester) async {
    final seed = (await tester.runAsync(() => _seed({'a': _answers(0)})))!;
    await _pump(tester, seed);

    await tester.tap(_words('Calendar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('3'));
    await tester.pumpAndSettle();

    expect(find.text('1 cards · 0 min'), findsOneWidget);
    expect(find.text('Oct 3'), findsOneWidget);
  });

  testWidgets('every panel holds the largest text on a narrow phone', (
    tester,
  ) async {
    final seed = (await tester.runAsync(() => _seed(_thirty(4), recall: 0.5)))!;
    await _pump(tester, seed, textScale: 3.12, size: const Size(320, 9000));

    expect(tester.takeException(), isNull);
  });

  for (final (mode, theme) in [('light', lightTheme), ('dark', darkTheme)]) {
    testWidgets('in the $mode theme the panels and the calendar meet the tap '
        'target and contrast guidelines', (tester) async {
      final semantics = tester.ensureSemantics();
      Future<void> meetsGuidelines() async {
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
      }

      final seed = (await tester.runAsync(
        () => _seed(_thirty(4), recall: 0.5),
      ))!;
      await _pump(tester, seed, theme: theme);
      await meetsGuidelines();
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));

      // Its days are not held to 48: seven of them, inside the gutters and the
      // panel, are narrower than that on a phone.
      await tester.tap(_words('Calendar'));
      await tester.pumpAndSettle();
      await meetsGuidelines();
      semantics.dispose();
    });
  }
}
