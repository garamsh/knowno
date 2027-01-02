import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:knowno/account/account.dart' show paidPlanProvider;
import 'package:knowno/database/database.dart';
import 'package:knowno/deck/deck.dart';
import 'package:knowno/design/app_button.dart';
import 'package:knowno/design/theme.dart';
import 'package:knowno/home/src/exam_button.dart';
import 'package:knowno/home/src/exam_sheet.dart';
import 'package:knowno/home/src/goal_chip.dart';
import 'package:knowno/home/src/home_screen.dart';
import 'package:knowno/home/src/open_study_time.dart';
import 'package:knowno/home/src/study_time_ask.dart';
import 'package:knowno/home/src/study_time_row.dart';
import 'package:knowno/home/src/study_time_sheet.dart';
import 'package:knowno/l10n/app_localizations.dart';
import 'package:knowno/study/study.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../study/study_storage.dart';
import '../word_breaks.dart';
import 'exam_data.dart';
import 'home_data.dart';

final _ko = lookupAppLocalizations(const Locale('ko'));

const TimeBasis _basis = (
  due: (today: 20, overdue: 0, week: 40),
  unstarted: 500,
  pace: Pace(reviewMs: 8000, firstMs: 20000),
);

DayTime _time({int chosen = 10, TimeAsk? ask}) =>
    (chosen: chosen, stretched: false, basis: _basis, ask: ask);

const DayProgress _today = (
  goal: 40,
  finished: 0,
  drawn: 0,
  cards: 520,
  due: 20,
  reviews: 20,
  head: (reviews: 0, fresh: 0),
  met: false,
  minutes: 10,
  time: null,
  studyMinutes: null,
);

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.pumpAndSettle();
}

Finder _button(String label) => find.byWidgetPredicate(
  (widget) => widget is AppButton && widget.label == label,
);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await _settle(tester);
}

var _ids = 0;

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;
  late SharedPreferencesWithCache storage;

  /// A screen that asks about [time] and opens the study time's sheet.
  Future<void> pump(
    WidgetTester tester,
    DayTime? time, {
    FakeExam? exam,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          deckRepositoryProvider.overrideWithValue(
            DeckRepository(db, clock: () => homeNow, newId: () => 'id'),
          ),
          ...homeOverrides(db, storage: storage),
          ...examOverrides(exam ?? FakeExam()),
        ],
        child: MaterialApp(
          theme: lightTheme,
          locale: const Locale('ko'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Consumer(
            builder: (context, ref, _) {
              ref.watch(examProvider);
              return Scaffold(
                body: StudyTimeAsking(
                  time: time,
                  child: TextButton(
                    onPressed: () => openStudyTime(context, ref, (
                      goal: _today.goal,
                      finished: _today.finished,
                      drawn: _today.drawn,
                      cards: _today.cards,
                      due: _today.due,
                      reviews: _today.reviews,
                      head: _today.head,
                      met: _today.met,
                      minutes: _today.minutes,
                      time: time,
                      studyMinutes: time!.chosen,
                    )),
                    child: const Text('open'),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    await _settle(tester);
  }

  Future<void> start(WidgetTester tester) async {
    db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    storage = await openStudyStorage(tester);
  }

  /// An exam 30 days past 2027-02-01 over [deck], on a paid account.
  Future<void> storeExam(DeckId deck) async {
    final study = StudyRepository(db, newId: () => 'e${_ids++}');
    await study.saveExamPlus(true);
    await study.saveExam('2027-03-03', {deck}, at: DateTime.utc(2027, 2));
  }

  Future<int?> picked(WidgetTester tester) => tester.runAsync<int?>(
    () => StudyRepository(db, newId: () => 'r').studyTimeChoice(),
  );

  testWidgets('a longer time is asked about once and taken by its button', (
    tester,
  ) async {
    await start(tester);
    final time = _time(ask: (up: true, minutes: 20));
    await pump(tester, time);
    expect(shownText(_ko.studyTimeAskUp('20분')), findsOneWidget);
    expect(
      shownText(_ko.studyTimeAskLine(timePreviewOf(20, _basis).cards)),
      findsOneWidget,
    );
    await _tap(tester, _button(_ko.studyTimeChange('20분')));
    expect(await picked(tester), 20);
    expect(find.byType(StudyTimeAskSheet), findsNothing);

    await pump(tester, time);
    expect(find.byType(StudyTimeAskSheet), findsNothing);
  });

  testWidgets('kept, it is not asked again, and a shorter one is asked about '
      'apart from it', (tester) async {
    await start(tester);
    await pump(tester, _time(chosen: 20, ask: (up: true, minutes: 30)));
    await _tap(tester, _button(_ko.studyTimeKeep('20분')));
    expect(await picked(tester), isNull);
    await pump(tester, _time(chosen: 20, ask: (up: true, minutes: 30)));
    expect(find.byType(StudyTimeAskSheet), findsNothing);
    await pump(tester, _time(chosen: 20, ask: (up: false, minutes: 10)));
    expect(shownText(_ko.studyTimeAskDown('10분')), findsOneWidget);
  });

  testWidgets('one account being asked leaves another to be', (tester) async {
    await start(tester);
    await keepTimeAsked(storage, 'someone else', up: true);
    await pump(tester, _time(ask: (up: true, minutes: 20)));
    expect(find.byType(StudyTimeAskSheet), findsOneWidget);
    expect(timeAsked(storage, 'someone else', up: true), isTrue);
  });

  testWidgets('nothing is asked over something open', (tester) async {
    await start(tester);
    await pump(tester, _time());
    await _tap(tester, find.text('open'));
    expect(find.byType(StudyTimeSheet), findsOneWidget);
    expect(find.byType(StudyTimeAskSheet), findsNothing);
  });

  testWidgets('the sheet saves what is picked and opens on it again', (
    tester,
  ) async {
    await start(tester);
    await pump(tester, _time());
    await _tap(tester, find.text('open'));
    await _tap(tester, find.text('30분'));
    await _tap(tester, _button(_ko.save));
    expect(await picked(tester), 30);
    await _tap(tester, find.text('open'));
    expect(
      shownText(_ko.studyTimeCards(timePreviewOf(30, _basis).cards)),
      findsOneWidget,
    );
  });

  testWidgets('its exam button opens the exam sheet', (tester) async {
    await start(tester);
    await pump(tester, _time());
    await _tap(tester, find.text('open'));
    await _tap(tester, find.byType(ExamButton));
    expect(find.byType(StudyTimeSheet), findsNothing);
    expect(find.byType(ExamSheet), findsOneWidget);
  });

  for (final on in [false, true]) {
    testWidgets('where exam mode is not open, 홈 shows nothing of the study '
        'time, an exam stored: $on', (tester) async {
      await start(tester);
      final repository = DeckRepository(
        db,
        clock: () => homeNow,
        newId: () => 'id${_ids++}',
      );
      await tester.runAsync(() async {
        final deck = (await repository.createDeck('영어')).id;
        await repository.addCard(
          deck,
          front: [const TextContent('a')],
          back: [const TextContent('b')],
        );
        if (on) await storeExam(deck);
      });
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            deckRepositoryProvider.overrideWithValue(repository),
            ...homeOverrides(db, storage: storage),
            ...examOverrides(FakeExam(), open: false),
          ],
          child: MaterialApp(
            theme: lightTheme,
            locale: const Locale('ko'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const HomeScreen(),
          ),
        ),
      );
      await _settle(tester);
      expect(shownText(_ko.homeGoal), findsOneWidget);
      expect(find.byType(GoalChip), findsNothing);
      expect(find.byType(StudyTimeAskSheet), findsNothing);
      expect(find.byType(StudyTimeRow), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 10));
    });
  }

  testWidgets('홈 counts today from the stored time and reads it again once the '
      'sheet saves another', (tester) async {
    await start(tester);
    final now = DateTime.utc(2027, 2, 1, 12);
    final repository = DeckRepository(
      db,
      clock: () => now,
      newId: () => 'id${_ids++}',
    );
    await tester.runAsync(() async {
      final deck = (await repository.createDeck('영어')).id;
      for (var i = 0; i < 200; i++) {
        await repository.addCard(
          deck,
          front: [TextContent('a$i')],
          back: [TextContent('b$i')],
        );
      }
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          deckRepositoryProvider.overrideWithValue(repository),
          ...homeOverrides(db, storage: storage, clock: () => now),
          ...examOverrides(FakeExam()),
        ],
        child: MaterialApp(
          theme: lightTheme,
          locale: const Locale('ko'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const HomeScreen(),
        ),
      ),
    );
    await _settle(tester);
    final before = tester.widget<GoalChip>(find.byType(GoalChip));
    expect(shownText(_ko.homeAboutTime('10분')), findsOneWidget);
    await _tap(tester, find.byWidget(before));
    await _tap(tester, shownText(studyTimeWords(_ko, 30)));
    await _tap(tester, _button(_ko.save));
    expect(find.byType(StudyTimeSheet), findsNothing);
    expect(await picked(tester), 30);
    expect(shownText(_ko.homeAboutTime('30분')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });

  /// 홈 at [now] over one note of [count] cards, set up by [seed].
  Future<void> pumpHome(
    WidgetTester tester,
    DateTime now, {
    required int count,
    Future<void> Function(List<CardId> cards)? seed,
    bool open = true,
    bool exam = false,
  }) async {
    final repository = DeckRepository(
      db,
      clock: () => now,
      newId: () => 'id${_ids++}',
    );
    await tester.runAsync(() async {
      final deck = (await repository.createDeck('영어')).id;
      for (var i = 0; i < count; i++) {
        await repository.addCard(
          deck,
          front: [TextContent('a$i')],
          back: [TextContent('b$i')],
        );
      }
      if (exam) await storeExam(deck);
      await seed?.call([
        for (final card in await repository.listCards(deck)) card.id,
      ]);
    });
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          deckRepositoryProvider.overrideWithValue(repository),
          ...homeOverrides(db, storage: storage, clock: () => now),
          examOpenProvider.overrideWithValue(open),
          paidPlanProvider.overrideWithValue(true),
        ],
        child: MaterialApp(
          theme: lightTheme,
          locale: const Locale('ko'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const HomeScreen(),
        ),
      ),
    );
    await _settle(tester);
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  }

  Finder chip(String label) => find.byWidgetPredicate(
    (widget) => widget is GoalChip && widget.label == label,
  );

  /// The button under the count, opened, saved at [minutes] and closed.
  Future<void> saveFrom(WidgetTester tester, String label, int minutes) async {
    await _tap(tester, chip(label));
    await _tap(tester, shownText(studyTimeWords(_ko, minutes)));
    await _tap(tester, _button(_ko.save));
  }

  testWidgets('once the goal is reached 홈 keeps the button, and a longer time '
      'leaves the day as it was met', (tester) async {
    await start(tester);
    final now = DateTime.utc(2027, 2, 1, 12);
    await pumpHome(
      tester,
      now,
      count: 200,
      seed: (cards) async {
        await db
            .into(db.studyGoals)
            .insert(
              StudyGoalsCompanion.insert(
                day: '2027-02-01',
                goal: 3,
                finished: 3,
                met: true,
                updatedAt: now,
              ),
            );
        for (final card in cards.take(3)) {
          await storeAnswerAt(db, card, now);
        }
      },
    );
    expect(shownText(_ko.homeFinished(3)), findsOneWidget);
    await saveFrom(tester, _ko.homeGoal, 60);
    expect(await picked(tester), 60);
    expect(chip(_ko.homeGoal), findsOneWidget);
    expect(shownText(_ko.homeCards(3)), findsOneWidget);
    expect(shownText(_ko.homeFinished(3)), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('a day studied with no goal names its count under it', (
    tester,
  ) async {
    // Tall enough that the days to the exam keep a line of their own.
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await start(tester);
    final now = DateTime.utc(2027, 2, 1, 12);
    await pumpHome(
      tester,
      now,
      count: 1,
      seed: (cards) async {
        // An exam over a note with no card leaves the day nothing to count.
        await storeExam(
          (await DeckRepository(
            db,
            clock: () => now,
            newId: () => 'empty',
          ).createDeck('빈 노트')).id,
        );
        await storeState(
          db,
          cards.single,
          due: now.add(const Duration(days: 1)),
        );
        await storeAnswerAt(db, cards.single, now);
      },
    );
    expect(chip(_ko.examMode), findsOneWidget);
    expect(shownText(_ko.homeCards(1)), findsOneWidget);
    expect(shownText(_ko.homeStudied), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('a four-figure goal stays on one line within a 320 wide screen '
      'at the largest text', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 3.12;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await start(tester);
    final now = DateTime.utc(2027, 2, 1, 12);
    await pumpHome(
      tester,
      now,
      count: 1234,
      seed: (cards) => db
          .into(db.studyGoals)
          .insert(
            StudyGoalsCompanion.insert(
              day: '2027-02-01',
              goal: 1234,
              finished: 0,
              met: false,
              updatedAt: now,
            ),
          ),
    );
    final figure = shownText(_ko.homeCards(1234));
    final paragraph = tester.renderObject<RenderParagraph>(
      find.descendant(of: figure, matching: find.byType(RichText)),
    );
    expect(
      paragraph
          .getBoxesForSelection(
            TextSelection(
              baseOffset: 0,
              extentOffset: paragraph.text.toPlainText().length,
            ),
          )
          .map((box) => box.top)
          .toSet(),
      hasLength(1),
    );
    expect(tester.getTopLeft(figure).dx, greaterThanOrEqualTo(AppSpace.gutter));
    expect(
      tester.getBottomRight(figure).dx,
      lessThanOrEqualTo(320 - AppSpace.gutter),
    );
    await unmount(tester);
  });

  for (final exam in [false, true]) {
    testWidgets('a day with no card to review keeps the button, an exam on: '
        '$exam', (tester) async {
      await start(tester);
      final now = DateTime.utc(2027, 2, 1, 12);
      await pumpHome(
        tester,
        now,
        count: 1,
        exam: exam,
        seed: (cards) => storeState(
          db,
          cards.single,
          due: now.add(const Duration(days: 60)),
        ),
      );
      expect(shownText(_ko.homeNoReviews), findsOneWidget);
      final label = exam ? _ko.examMode : _ko.homeDailyTime('10분');
      await _tap(tester, chip(label));
      expect(find.byType(StudyTimeSheet), findsOneWidget);
      await unmount(tester);
    });
  }

  testWidgets('홈 has no button with no card, or where the study time is not '
      'open', (tester) async {
    await start(tester);
    final now = DateTime.utc(2027, 2, 1, 12);
    await pumpHome(tester, now, count: 0);
    expect(find.byType(GoalChip), findsNothing);
    await unmount(tester);
    await start(tester);
    // Before the day it opens to all.
    await pumpHome(
      tester,
      homeNow,
      count: 1,
      open: false,
      seed: (cards) => storeState(
        db,
        cards.single,
        due: homeNow.add(const Duration(days: 60)),
      ),
    );
    expect(shownText(_ko.homeNoReviews), findsOneWidget);
    expect(find.byType(GoalChip), findsNothing);
    await unmount(tester);
  });

  testWidgets('on an exam day 홈 and 학습 keep the study time, whose sheet '
      'takes the exam off and then counts a picked one', (tester) async {
    await start(tester);
    final now = DateTime.utc(2027, 2, 1, 12);
    final repository = DeckRepository(
      db,
      clock: () => now,
      newId: () => 'id${_ids++}',
    );
    await tester.runAsync(() async {
      final deck = (await repository.createDeck('영어')).id;
      for (var i = 0; i < 200; i++) {
        await repository.addCard(
          deck,
          front: [TextContent('a$i')],
          back: [TextContent('b$i')],
        );
      }
      await storeExam(deck);
    });
    Future<void> pumpScreen(Widget screen) async {
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            deckRepositoryProvider.overrideWithValue(repository),
            ...homeOverrides(db, storage: storage, clock: () => now),
            examOpenProvider.overrideWithValue(true),
            paidPlanProvider.overrideWithValue(true),
          ],
          child: MaterialApp(
            theme: lightTheme,
            locale: const Locale('ko'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: screen,
          ),
        ),
      );
      await _settle(tester);
    }

    await pumpScreen(const Scaffold(body: StudyTimeRow()));
    expect(shownText(_ko.examDaysLeft(30)), findsOneWidget);

    await pumpScreen(const HomeScreen());
    expect(find.byType(StudyTimeAskSheet), findsNothing);
    await _tap(tester, find.byType(GoalChip));
    expect(find.byType(StudyTimeSheet), findsOneWidget);
    expect(_button(_ko.save), findsNothing);
    await _tap(tester, shownText(_ko.studyTimeByTime));
    await _tap(tester, _button(_ko.studyTimeEndExam));
    // Counted from the day as it is now the exam is off.
    expect(find.textContaining('장'), findsWidgets);
    expect(_button(_ko.save), findsOneWidget);
    await _tap(tester, shownText(studyTimeWords(_ko, 30)));
    await _tap(tester, _button(_ko.save));
    expect(await picked(tester), 30);
    expect(shownText(_ko.homeAboutTime('30분')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });
}
