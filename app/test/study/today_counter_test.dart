import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart' hide Card;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/database/database.dart';
import 'package:knowno/deck/deck.dart';
import 'package:knowno/design/theme.dart';
import 'package:knowno/l10n/app_localizations.dart';
import 'package:knowno/study/src/card_memory.dart';
import 'package:knowno/study/src/failure.dart';
import 'package:knowno/study/src/model.dart';
import 'package:knowno/study/src/providers.dart';
import 'package:knowno/study/src/rust/api/engine.dart';
import 'package:knowno/study/src/scheduler.dart';
import 'package:knowno/study/src/study_repository.dart';
import 'package:knowno/study/src/study_screen.dart';
import 'package:knowno/study/src/today_counter.dart';
import 'package:knowno/study/src/study_goals.dart';
import 'package:knowno/study/src/queue.dart';

import 'fixtures.dart';
import 'study_storage.dart';

/// Schedules every review one day out, at once.
class _InstantScheduler implements Scheduler {
  @override
  Future<List<StudiedCard>> studyAhead(
    List<CardState?> cards,
    Model model, {
    required DateTime at,
    required DateTime until,
    required DateTime dayEnd,
    required double misses,
    required int before,
  }) => throw UnimplementedError('sessions read no days ahead');

  @override
  DayRepeat? repeatAt(
    CardState? before,
    List<GivenAnswer> answers,
    List<ScheduleModelRow> models, {
    required DateTime dayStart,
    required DateTime dayEnd,
  }) => null;

  @override
  Future<List<CardState>> history(
    List<ReviewRow> reviews,
    List<ScheduleModelRow> models,
  ) => throw UnimplementedError('sessions read no history');

  @override
  Future<double> retrievability(CardState state, DateTime at) =>
      throw UnimplementedError('sessions read no recall');

  @override
  Future<CardState?> fold(
    List<ReviewRow> reviews,
    List<ScheduleModelRow> models,
  ) async {
    final last = latestOf(reviews);
    return CardState(
      stability: 1,
      difficulty: 5,
      lastReview: last.reviewedAt,
      due: last.reviewedAt.add(const Duration(days: 1)),
    );
  }
}

/// Fails every read of the stored states.
class _UnreadableStates implements StudyRepository {
  @override
  Stream<void> get changes => const Stream.empty();

  @override
  Stream<void> get dayChanges => const Stream.empty();

  @override
  Future<void> get written async {}

  @override
  ReviewId newReviewId() => const ReviewId('unused');

  @override
  Future<void> queueWrite(Future<void> Function() write) =>
      throw UnimplementedError();

  @override
  Future<Map<CardId, CardState>> statesOf(List<CardId> cards) async =>
      throw const StudyStorageFailure(FormatException('unreadable'));

  @override
  Future<Map<CardId, CardState>> statesIn(DeckSelection decks) async =>
      throw const StudyStorageFailure(FormatException('unreadable'));

  @override
  Future<Map<CardId, List<GivenAnswer>>> answersTo(List<CardId> cards) =>
      throw UnimplementedError();

  @override
  Future<void> record(
    CardId card,
    List<Review> reviews,
    Fold fold, {
    required DateTime at,
    Future<List<DayGoal>> Function(StudyRepository repository)? goals,
  }) => throw UnimplementedError();

  @override
  Future<void> settleGoals(DateTime now, UtcOffsetAt offsetAt) async {}

  @override
  Future<void> saveGoal(
    DayGoal goal, {
    required DateTime at,
    UtcOffsetAt offsetAt = localOffsetAt,
  }) async {}

  @override
  Future<int?> dailyMinutes() => throw UnimplementedError();

  @override
  Future<void> setDailyMinutes(int minutes, {required DateTime at}) =>
      throw UnimplementedError();

  @override
  Future<Map<CardId, CardState>> allStates() => throw UnimplementedError();

  @override
  Future<Map<CardId, DateTime>> latestAnswersBefore(
    List<CardId> cards,
    DateTime end,
  ) => throw UnimplementedError();

  @override
  Future<List<TimedAnswer>> answersBetween(DateTime from, DateTime to) =>
      throw UnimplementedError();

  @override
  Future<List<StoredAnswer>> answersSince(DateTime since) =>
      throw UnimplementedError();

  @override
  Future<DateTime?> latestAnswerBefore(DateTime end) =>
      throw UnimplementedError();

  @override
  Future<Map<String, StudyGoalRow>> goals() => throw UnimplementedError();

  @override
  Future<List<DateTime>> answerMinutesSince(DateTime since) =>
      throw UnimplementedError();

  @override
  Future<List<ScheduleModelRow>> scheduleModels() => throw UnimplementedError();

  @override
  Future<List<StoredAnswer>> allAnswers() => throw UnimplementedError();
}

final _now = DateTime.utc(2026, 10, 14, 9);

/// Two decks: "a" holds a card due now, one due tomorrow and two new ones;
/// "b" holds a card due yesterday and a new one. A session over both takes
/// five cards.
class _Decks {
  _Decks(this.db);

  final AppDatabase db;
  var _ids = 0;
  late final cards = DeckRepository(
    db,
    clock: () => _now,
    newId: () => 'id${_ids++}',
  );
  late final study = StudyRepository(db, newId: () => 'review${_ids++}');
  late DeckId a;
  late DeckId b;

  Future<void> seed() async {
    a = (await cards.createDeck('a')).id;
    b = (await cards.createDeck('b')).id;
    await add(a, 'a due', due: _now);
    await add(a, 'a later', due: _now.add(const Duration(days: 1)));
    await add(a, 'a new 1');
    await add(a, 'a new 2');
    await add(b, 'b due', due: _now.subtract(const Duration(days: 1)));
    await add(b, 'b new');
  }

  /// Adds a card to [deck], with a stored state due at [due] after an
  /// interval of [days] days when [due] is given.
  Future<void> add(
    DeckId deck,
    String front, {
    DateTime? due,
    int days = 3,
  }) async {
    final saved = await cards.addCard(
      deck,
      front: [TextContent(front)],
      back: [TextContent(front)],
    );
    final card = switch (saved) {
      CardSaved(:final card) => card,
      DuplicateFront() => fail('the deck held no duplicate'),
    };
    if (due == null) return;
    await review(
      card.id,
      CardState(
        stability: days.toDouble(),
        difficulty: 5,
        lastReview: due.subtract(Duration(days: days)),
        due: due,
      ),
      [const Duration(seconds: 10)],
    );
  }

  /// Records one review of [card] per entry of [durations], a minute apart
  /// and ending at [state]'s last review, with [state] after them.
  Future<void> review(
    CardId card,
    CardState state,
    List<Duration> durations,
  ) async {
    await study.record(
      card,
      [
        for (final (i, duration) in durations.indexed)
          Review(
            id: study.newReviewId(),
            cardId: card,
            answer: Answer.know,
            reviewedAt: state.lastReview.subtract(
              Duration(minutes: durations.length - 1 - i),
            ),
            duration: duration,
            fuzzFactor: FuzzFactor.draw(FirstDraw()),
          ),
      ],
      (_, _) async => state,
      at: DateTime.utc(2026, 9, 1),
    );
  }
}

/// Shows a [TodayCounter] over both decks of [decks], as the count's text and
/// a "Study all" button that opens the session over them.
Future<GlobalKey<NavigatorState>> _pump(
  WidgetTester tester,
  _Decks decks, {
  StudyRepository? study,
  DateTime Function()? clock,
}) async {
  final navigator = GlobalKey<NavigatorState>();
  final storage = await openStudyStorage(tester);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        studyStorageProvider.overrideWithValue(storage),
        deckRepositoryProvider.overrideWithValue(decks.cards),
        studyRepositoryProvider.overrideWithValue(study ?? decks.study),
        schedulerProvider.overrideWithValue(_InstantScheduler()),
        studyClockProvider.overrideWithValue(clock ?? () => _now),
        studyZoneProvider.overrideWithValue((_) => Duration.zero),
        studyRandomProvider.overrideWithValue((_) => FirstDraw()),
      ],
      child: MaterialApp(
        navigatorKey: navigator,
        theme: lightTheme,
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: TodayCounter(
            decks: DeckSelection(decks.a, [decks.b]),
            builder: (context, count) => Column(
              children: [
                Text(switch (count) {
                  TodayCounted(:final review, :final fresh, :final pace) =>
                    '$review due, $fresh new, ${pace.reviewMs ~/ 1000} s a review, ${pace.firstMs ~/ 1000} s a new card',
                  TodayUnavailable(:final message) => message,
                  TodayPending() => 'pending',
                }),
                TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          StudyScreen(decks: DeckSelection(decks.a, [decks.b])),
                    ),
                  ),
                  child: const Text('Study all'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return navigator;
}

Future<_Decks> _seed(WidgetTester tester) async {
  final decks = _Decks(AppDatabase(NativeDatabase.memory()));
  addTearDown(decks.db.close);
  await tester.runAsync(decks.seed);
  return decks;
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets(
    'the due and new counts add up to the length of the queue a session over the decks opens',
    (tester) async {
      final decks = await _seed(tester);
      await _pump(tester, decks);

      expect(
        find.text('2 due, 3 new, 11 s a review, 14 s a new card'),
        findsOneWidget,
      );

      await tester.tap(find.text('Study all'));
      await tester.pumpAndSettle();

      expect(find.text('0/5'), findsOneWidget);
    },
  );

  testWidgets(
    'new cards first answered today in another deck leave the count only the new cards the day has left',
    (tester) async {
      final decks = await _seed(tester);
      await tester.runAsync(() async {
        // 5 minutes take 5 new cards today, all but 2 of them first answered
        // in the other deck.
        await decks.study.setDailyMinutes(5, at: DateTime.utc(2026, 10, 14));
        final other = (await decks.cards.createDeck('other')).id;
        for (var index = 0; index < 3; index++) {
          await decks.add(other, 'other $index');
        }
        final answered = await decks.cards.listCards(other);
        for (final card in answered) {
          // First answered at 05:00 UTC today, due again in a week.
          final at = DateTime.utc(2026, 10, 14, 5);
          await decks.review(
            card.id,
            CardState(
              stability: 7,
              difficulty: 5,
              lastReview: at,
              due: at.add(const Duration(days: 7)),
            ),
            [const Duration(seconds: 10)],
          );
        }
      });
      await _pump(tester, decks);

      expect(
        find.text('2 due, 2 new, 11 s a review, 14 s a new card'),
        findsOneWidget,
      );

      await tester.tap(find.text('Study all'));
      await tester.pumpAndSettle();

      expect(find.text('0/4'), findsOneWidget);
    },
  );

  testWidgets(
    'the count is read again for the new study day once it starts, in an app left open or come back to',
    (tester) async {
      final decks = await _seed(tester);
      const today = '2 due, 3 new, 11 s a review, 14 s a new card';
      const tomorrow = '3 due, 3 new, 11 s a review, 14 s a new card';
      var now = _now;
      await _pump(tester, decks, clock: () => now);
      expect(find.text(today), findsOneWidget);

      final toDayEnd = studyDayEnd(
        studyDayStart(_now, (_) => Duration.zero),
        (_) => Duration.zero,
      ).difference(_now);
      // Control: a minute before the day ends, coming back reads nothing new.
      now = _now.add(toDayEnd - const Duration(minutes: 1));
      await tester.pump(toDayEnd - const Duration(minutes: 1));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.text(today), findsOneWidget);

      now = _now.add(toDayEnd);
      await tester.pump(const Duration(minutes: 1));
      await tester.pumpAndSettle();
      expect(find.text(tomorrow), findsOneWidget);

      // Away over the next day's start, no timer runs.
      await tester.runAsync(
        () => decks.add(
          decks.b,
          'b soon',
          due: now.add(const Duration(days: 1, hours: 1)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(tomorrow), findsOneWidget);
      now = now.add(const Duration(days: 1));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.textContaining('4 due'), findsOneWidget);
    },
  );

  testWidgets('the count is read again when its route comes back on top', (
    tester,
  ) async {
    final decks = await _seed(tester);
    final navigator = await _pump(tester, decks);
    expect(
      find.text('2 due, 3 new, 11 s a review, 14 s a new card'),
      findsOneWidget,
    );

    navigator.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => const Scaffold()),
    );
    await tester.pumpAndSettle();
    await tester.runAsync(() => decks.add(decks.b, 'b new 2'));
    await tester.pumpAndSettle();
    // Control: nothing reads the count while another route covers it.
    expect(
      find.text(
        '2 due, 3 new, 11 s a review, 14 s a new card',
        skipOffstage: false,
      ),
      findsOneWidget,
    );

    navigator.currentState!.pop();
    await tester.pumpAndSettle();

    expect(
      find.text('2 due, 4 new, 11 s a review, 14 s a new card'),
      findsOneWidget,
    );
  });

  testWidgets(
    'the count carries the paces of a review and a new card over the study days before today, the user\'s own answers counted with 20 at the default',
    (tester) async {
      final decks = _Decks(AppDatabase(NativeDatabase.memory()));
      addTearDown(decks.db.close);
      final yesterday = DateTime.utc(2026, 10, 13, 9);
      final cards = <CardId>[];
      await tester.runAsync(() async {
        decks.a = (await decks.cards.createDeck('a')).id;
        decks.b = (await decks.cards.createDeck('b')).id;
        await decks.add(decks.a, 'a new');
        final history = (await decks.cards.createDeck('history')).id;
        for (var index = 0; index < 20; index++) {
          await decks.add(history, 'history $index');
        }
        cards.addAll([
          for (final card in await decks.cards.listCards(history)) card.id,
        ]);
        // Each card first answered in 6 s two days ago, then reviewed
        // yesterday in 3 s and again in 1 s, and not due again within the
        // week; today holds no answer.
        for (final (index, card) in cards.indexed) {
          final reviewed = yesterday.add(Duration(minutes: 2 * index));
          for (final (at, durations) in [
            (
              reviewed.subtract(const Duration(days: 1)),
              [const Duration(seconds: 6)],
            ),
            (
              reviewed,
              [const Duration(seconds: 3), const Duration(seconds: 1)],
            ),
          ]) {
            await decks.review(
              card,
              CardState(
                stability: 7,
                difficulty: 5,
                lastReview: at,
                due: _now.add(const Duration(days: 7)),
              ),
              durations,
            );
          }
        }
      });
      await _pump(tester, decks);

      // Twenty answers of 6 s and forty of 2 s, each with 20 of the default's
      // 10 s: 8 s a first answer, 4.7 a later one, and half the default misses.
      expect(
        find.text('0 due, 1 new, 4 s a review, 9 s a new card'),
        findsOneWidget,
      );

      // With one review card fewer the default weighs a little more.
      await tester.runAsync(
        () => decks.db.customStatement(
          'DELETE FROM reviews WHERE card_id = ? AND duration_ms <> 6000',
          [cards[0].value],
        ),
      );
      await _pump(tester, decks);

      expect(
        find.text('0 due, 1 new, 5 s a review, 9 s a new card'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'with more than three days of reviews due, the count and the session it opens still take the new cards',
    (tester) async {
      final decks = await _seed(tester);
      final navigator = await _pump(tester, decks);
      expect(
        find.text('2 due, 3 new, 11 s a review, 14 s a new card'),
        findsOneWidget,
      );

      navigator.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => const Scaffold()),
      );
      await tester.pumpAndSettle();
      // Six more due after 30 days: eight due against a load of 1.2 a day.
      await tester.runAsync(() async {
        for (var index = 0; index < 6; index++) {
          await decks.add(
            decks.b,
            'b overdue $index',
            due: _now.subtract(const Duration(days: 1)),
            days: 30,
          );
        }
      });
      navigator.currentState!.pop();
      await tester.pumpAndSettle();

      expect(
        find.text('8 due, 3 new, 11 s a review, 13 s a new card'),
        findsOneWidget,
      );

      await tester.tap(find.text('Study all'));
      await tester.pumpAndSettle();

      expect(find.text('0/11'), findsOneWidget);
    },
  );

  testWidgets('a count that cannot be read says why', (tester) async {
    final decks = await _seed(tester);
    await _pump(tester, decks, study: _UnreadableStates());

    expect(
      find.text(
        "Couldn't read or write the device's storage. Please try again.",
      ),
      findsOneWidget,
    );
    expect(find.text('Study all'), findsOneWidget);
  });
}
