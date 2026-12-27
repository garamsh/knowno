import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/database/database.dart';
import 'package:knowno/deck/deck.dart';
import 'package:knowno/design/app_choice.dart';
import 'package:knowno/design/app_icon.dart';
import 'package:knowno/design/screen_skeleton.dart' show ScreenTitle;
import 'package:knowno/design/theme.dart';
import 'package:knowno/l10n/app_localizations.dart';
import 'package:knowno/study/src/daily_minutes.dart';
import 'package:knowno/study/src/daily_minutes_sheet.dart';
import 'package:knowno/study/src/rust/api/engine.dart' show Model;
import 'package:knowno/study/src/study_repository.dart';
import 'package:knowno/study/src/study_time.dart';

import '../find_glyph.dart';
import '../home/home_data.dart';
import 'minutes_sheet.dart';
import 'study_storage.dart';
import '../word_breaks.dart';

/// A plan at the unknown pace, with [unstarted] cards never answered.
MinutesPlan _plan({int due = 0, int started = 0, required int unstarted}) =>
    MinutesPlan(
      today: DateTime.utc(2026, 10, 15),
      minutes: null,
      load: DayLoad.of(const [], due: due, model: Model.fsrs7),
      started: started,
      unstarted: unstarted,
    );

/// Shows [DailyMinutesRow] over an in-memory database at [homeNow], on a
/// phone's screen, in [locale], over [unstarted] cards never answered and
/// [due] reviews due today.
Future<AppDatabase> _pumpRow(
  WidgetTester tester, {
  Locale locale = const Locale('en'),
  int unstarted = 0,
  int due = 0,
}) async {
  // A phone's screen, so the sheet's choices are on it.
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final db = AppDatabase(NativeDatabase.memory());
  addTearDown(db.close);
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
  final storage = await openStudyStorage(tester);
  var ids = 0;
  final decks = DeckRepository(
    db,
    clock: () => homeNow,
    newId: () => 'id${ids++}',
  );
  if (unstarted + due > 0) {
    await tester.runAsync(() async {
      final cards = await storeNewCards(decks, unstarted + due);
      for (final card in cards.take(due)) {
        await storeState(db, card, due: homeNow);
      }
    });
  }
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        deckRepositoryProvider.overrideWithValue(decks),
        ...homeOverrides(db, storage: storage),
      ],
      child: MaterialApp(
        theme: lightTheme,
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(body: DailyMinutesRow()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return db;
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('what a choice of minutes means', () {
    test('today takes the new cards the minutes leave room for, less those started today', () {
      // 20 min take 19 a day, of which 8 were started today.
      final (:fresh, :after) = _plan(started: 8, unstarted: 80).at(20);
      expect(fresh, 11);
      // 69 left after today, 19 a day: four more days.
      expect(after, 4);
    });

    test('due reviews come first, so a backlog of them leaves no new card', () {
      // 60 due reviews at 11.2 s take over 11 minutes.
      expect(_plan(due: 60, unstarted: 50).at(10), (fresh: 0, after: null));
      // Control: five more minutes leave room for more.
      expect(_plan(due: 60, unstarted: 50).at(15).fresh, 14);
    });

    test('today takes no more than the cards left, and with none left no day is counted', () {
      expect(_plan(unstarted: 7).at(20), (fresh: 7, after: 0));
      expect(_plan(unstarted: 0).at(20), (fresh: 0, after: null));
    });
  });

  testWidgets(
    "the account screen's row, with no icon, shows the minutes and opens the picker as a screen with a back button, which stores nothing, then shows those saved",
    (tester) async {
      final db = await _pumpRow(tester);
      Future<int?> stored() => tester.runAsync<int?>(
        () => StudyRepository(db, newId: () => 'unused').dailyMinutes(),
      );

      expect(shownText('Daily study time'), findsOneWidget);
      expect(shownText('20 min'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AppChoiceRow),
          matching: find.byType(AppIcon),
        ),
        findsOneWidget,
        reason: 'its chevron alone',
      );

      await tester.tap(shownText('Daily study time'));
      await tester.pumpAndSettle();
      await waitForPicker(tester);
      // A screen of its own, not a sheet, titled as the row.
      expect(find.byType(BottomSheet), findsNothing);
      expect(
        find.descendant(
          of: find.byType(ScreenTitle),
          matching: shownText('Daily study time'),
        ),
        findsOneWidget,
      );
      // Back leaves the minutes as they were.
      await tester.tap(find.byTooltip('5 minutes more'));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(DailyMinutesPicker), findsNothing);
      expect(await stored(), isNull);
      expect(shownText('20 min'), findsOneWidget);

      await tester.tap(shownText('Daily study time'));
      await tester.pumpAndSettle();
      await waitForPicker(tester);
      await tester.tap(find.bySemanticsLabel('20 minutes a day, tap to type'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '45');
      await tester.pumpAndSettle();
      await tester.tap(shownText('Save'));
      await tester.pumpAndSettle();

      expect(find.byType(DailyMinutesPicker), findsNothing);
      expect(await stored(), 45);
      expect(shownText('45 min'), findsOneWidget);
    },
  );

  /// Opens the picker from the row in Korean and sets [minutes] in it.
  Future<void> typeMinutes(WidgetTester tester, int minutes) async {
    await tester.tap(find.bySemanticsLabel(RegExp('눌러서 직접 입력')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '$minutes');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
  }

  Future<void> openPicker(WidgetTester tester) async {
    await tester.tap(shownText('하루 학습 시간'));
    await tester.pumpAndSettle();
    await waitForPicker(tester, more: '5분 늘리기');
  }

  testWidgets(
    'the date the last new card starts on follows the minutes, with its year from a year away',
    (tester) async {
      await _pumpRow(tester, locale: const Locale('ko'), unstarted: 1600);
      await openPicker(tester);

      expect(shownText('새 카드를 다 시작하는 날'), findsOneWidget);
      // 19 on October 15, the other 1581 at 19 a day: 84 more days.
      expect(shownText('1월 7일'), findsOneWidget);
      await typeMinutes(tester, 5);
      // 4 a day: 399 more days.
      expect(shownText('2027년 11월 18일'), findsOneWidget);
      expect(shownText('1월 7일'), findsNothing);
    },
  );

  testWidgets(
    'one line takes the place of the tiles where every new card is started, or where the reviews fill the minutes',
    (tester) async {
      await _pumpRow(tester, locale: const Locale('ko'));
      await openPicker(tester);
      expect(shownText('새 카드는 모두 시작했어요'), findsOneWidget);
      expect(shownText('하루 새 카드'), findsNothing);
      expect(shownText('새 카드를 다 시작하는 날'), findsNothing);
      await tester.pumpWidget(const SizedBox());

      await _pumpRow(
        tester,
        locale: const Locale('ko'),
        unstarted: 30,
        due: 60,
      );
      await openPicker(tester);
      await typeMinutes(tester, 5);
      expect(shownText('이 시간은 복습으로 차서 새 카드는 시작하지 않아요'), findsOneWidget);
      expect(shownText('하루 새 카드'), findsNothing);
      // Control: with time left after the reviews the tiles are back.
      await typeMinutes(tester, 60);
      expect(shownText('하루 새 카드'), findsOneWidget);
      expect(shownText('오늘'), findsOneWidget);
    },
  );

  testWidgets('in Korean the row reads 하루 학습 시간 and 20분', (tester) async {
    await _pumpRow(tester, locale: const Locale('ko'));

    expect(shownText('하루 학습 시간'), findsOneWidget);
    expect(shownText('20분'), findsOneWidget);
  });

  testWidgets(
    'the − and + move the minutes by 5 within 5 to 180, each disabled at its bound, read by their names',
    (tester) async {
      await _pumpRow(tester);
      await tester.tap(shownText('Daily study time'));
      await tester.pumpAndSettle();
      await waitForPicker(tester);
      IconButton step(String tooltip) => tester.widget<IconButton>(
        find.ancestor(
          of: findGlyph(switch (tooltip) {
            '5 minutes less' => AppGlyph.minus,
            _ => AppGlyph.plus,
          }),
          matching: find.byType(IconButton),
        ),
      );

      expect(find.byTooltip('5 minutes less'), findsOneWidget);
      expect(find.byTooltip('5 minutes more'), findsOneWidget);
      await tester.tap(find.byTooltip('5 minutes more'));
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel('25 minutes a day, tap to type'),
        findsOneWidget,
      );
      for (var i = 0; i < 4; i++) {
        await tester.tap(find.byTooltip('5 minutes less'));
        await tester.pumpAndSettle();
      }
      expect(shownText('5'), findsOneWidget);
      expect(step('5 minutes less').onPressed, isNull);
      // A tap gives no step the focus, so reaching the bound hands none.
      expect(step('5 minutes more').focusNode!.hasFocus, isFalse);
      // Control: the other step stays enabled.
      expect(step('5 minutes more').onPressed, isNotNull);

      await tester.tap(find.bySemanticsLabel('5 minutes a day, tap to type'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '180');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(shownText('180'), findsOneWidget);
      expect(step('5 minutes more').onPressed, isNull);
      expect(step('5 minutes less').onPressed, isNotNull);
    },
  );

  testWidgets(
    'a step disabled at its bound under the keyboard focus hands the focus to the other',
    (tester) async {
      await _pumpRow(tester);
      await tester.tap(shownText('Daily study time'));
      await tester.pumpAndSettle();
      await waitForPicker(tester);
      await tester.tap(find.bySemanticsLabel('20 minutes a day, tap to type'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '175');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      FocusNode node(AppGlyph glyph) => tester
          .widget<IconButton>(
            find.ancestor(
              of: findGlyph(glyph),
              matching: find.byType(IconButton),
            ),
          )
          .focusNode!;
      node(AppGlyph.plus).requestFocus();
      await tester.pump();
      expect(node(AppGlyph.plus).hasFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      expect(shownText('180'), findsOneWidget);
      expect(node(AppGlyph.minus).hasFocus, isTrue);
      // Control: a step that does not reach a bound keeps the focus.
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(shownText('175'), findsOneWidget);
      expect(node(AppGlyph.minus).hasFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(shownText('170'), findsOneWidget);
      expect(node(AppGlyph.minus).hasFocus, isTrue);
    },
  );

  testWidgets(
    'at twice the text size the sheet and its keypad field lay out without overflow',
    (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _pumpRow(tester);

      await tester.tap(shownText('Daily study time'));
      await tester.pumpAndSettle();
      await waitForPicker(tester);
      await tester.tap(find.bySemanticsLabel('20 minutes a day, tap to type'));
      await tester.pumpAndSettle();

      expect(find.byType(TextField), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
