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
  Stream<void> get examChanges => throw UnimplementedError();

  @override
  Future<({ExamRow? row, bool openEarly, bool plus})> exam() =>
      throw UnimplementedError();

  @override
  Future<Set<DeckId>> liveDecks(Set<DeckId> decks) =>
      throw UnimplementedError();

  @override
  Future<List<CardId>> liveCards(Set<DeckId> decks) =>
      throw UnimplementedError();

  @override
  Future<Map<CardId, GivenAnswer>> latestAnswers() =>
      throw UnimplementedError();

  @override
  Future<void> saveExam(
    String? date,
    Set<DeckId> decks, {
    required DateTime at,
  }) => throw UnimplementedError();

  @override
  Future<void> saveExamPlus(bool plus) => throw UnimplementedError();

  @override
  Future<int?> studyTimeChoice() => throw UnimplementedError();

  @override
  Future<DateTime?> studyTimeChosenAt() => throw UnimplementedError();

  @override
  Future<void> saveStudyTimeChoice(int minutes, {required DateTime at}) =>
      throw UnimplementedError();

  @override
  Stream<void> get changes => const Stream.empty();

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
  Future<Map<CardId, List<ReviewRow>>> reviewsBefore(
    List<CardId> cards,
    DateTime end,
  ) async => {};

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
/// "b" holds a card due yesterday and a new one.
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

/// Shows a [TodayCounter] over both decks of [decks], as the count's text.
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
                  TodayCounted(:final due) => '$due due',
                  TodayUnavailable(:final message) => message,
                  TodayPending() => 'pending',
                }),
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

  testWidgets('the count is the cards due before the study day ends', (
    tester,
  ) async {
    final decks = await _seed(tester);
    await _pump(tester, decks);

    expect(find.text('2 due'), findsOneWidget);
  });

  testWidgets(
    'a card answered "Know" today leaves the count, one answered "Don\'t know" '
    'stays in it',
    (tester) async {
      final decks = await _seed(tester);
      await tester.runAsync(() async {
        final cards = await decks.cards.listCards(decks.a);
        for (final (front, answer) in [
          ('a new 1', Answer.know),
          ('a new 2', Answer.dontKnow),
        ]) {
          final card = cards.firstWhere(
            (card) => plainText(card.front) == front,
          );
          final at = DateTime.utc(2026, 10, 14, 5);
          await decks.study.record(
            card.id,
            [
              Review(
                id: decks.study.newReviewId(),
                cardId: card.id,
                answer: answer,
                reviewedAt: at,
                duration: const Duration(seconds: 10),
                fuzzFactor: FuzzFactor.draw(FirstDraw()),
              ),
            ],
            (_, _) async => CardState(
              stability: 7,
              difficulty: 5,
              lastReview: at,
              due: at.add(const Duration(days: 7)),
            ),
            at: at,
          );
        }
      });
      await _pump(tester, decks);

      expect(find.text('3 due'), findsOneWidget);
    },
  );

  testWidgets(
    'the count is read again for the new study day once it starts, in an app left open or come back to',
    (tester) async {
      final decks = await _seed(tester);
      const today = '2 due';
      const tomorrow = '3 due';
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
      expect(find.text('4 due'), findsOneWidget);
    },
  );

  testWidgets('the count is read again when its route comes back on top', (
    tester,
  ) async {
    final decks = await _seed(tester);
    final navigator = await _pump(tester, decks);
    expect(find.text('2 due'), findsOneWidget);

    navigator.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => const Scaffold()),
    );
    await tester.pumpAndSettle();
    await tester.runAsync(() => decks.add(decks.b, 'b due 2', due: _now));
    await tester.pumpAndSettle();
    // Control: nothing reads the count while another route covers it.
    expect(find.text('2 due', skipOffstage: false), findsOneWidget);

    navigator.currentState!.pop();
    await tester.pumpAndSettle();

    expect(find.text('3 due'), findsOneWidget);
  });

  testWidgets('a count that cannot be read says why', (tester) async {
    final decks = await _seed(tester);
    await _pump(tester, decks, study: _UnreadableStates());

    expect(
      find.text(
        "Couldn't read or write the device's storage. Please try again.",
      ),
      findsOneWidget,
    );
  });
}
