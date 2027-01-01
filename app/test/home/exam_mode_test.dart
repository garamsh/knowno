import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart' hide Card;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/database/database.dart' hide DeckRow;
import 'package:knowno/deck/deck.dart';
import 'package:knowno/design/app_button.dart';
import 'package:knowno/design/theme.dart';
import 'package:knowno/home/src/exam_button.dart';
import 'package:knowno/home/src/exam_dates.dart';
import 'package:knowno/home/src/goal_chip.dart';
import 'package:knowno/home/src/home_screen.dart';
import 'package:knowno/l10n/app_localizations.dart';
import 'package:knowno/study/study.dart';

import '../study/study_storage.dart';
import '../word_breaks.dart';
import 'exam_data.dart';
import 'home_data.dart';

/// The study day [homeNow] falls in, and an exam 30 study days from it.
final _today = DateTime.utc(2026, 10, 15);
final _examDate = DateTime.utc(2026, 11, 14);

final _ko = lookupAppLocalizations(const Locale('ko'));

/// Lets what a tap opens read in turns of the real event loop.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await _settle(tester);
}

/// The home screen with the notes 'Alpha', of two cards, 'Beta', of one, and
/// 'Empty', of none, over [exam]. Returns each note's id by name.
Future<Map<String, DeckId>> _open(
  WidgetTester tester,
  FakeExam exam, {
  bool open = true,
  bool locked = false,
  Size screen = const Size(390, 844),
  List<String> notes = const ['Alpha', 'Beta', 'Empty'],
}) async {
  tester.view.physicalSize = screen;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final db = AppDatabase(NativeDatabase.memory());
  addTearDown(db.close);
  var ids = 0;
  final repository = DeckRepository(
    db,
    clock: () => _today,
    newId: () => 'id${ids++}',
  );
  final decks = <String, DeckId>{};
  await tester.runAsync(() async {
    // The study time reads the opening from what is stored.
    await db
        .into(db.examAccess)
        .insert(ExamAccessRow(id: 0, openEarly: open, plus: !locked));
    for (final name in notes) {
      decks[name] = (await repository.createDeck(name)).id;
      final cards = switch (name) {
        'Alpha' => 2,
        'Beta' => 1,
        _ => 0,
      };
      for (var i = 0; i < cards; i++) {
        await repository.addCard(
          decks[name]!,
          front: [TextContent('$name $i')],
          back: [TextContent('$name $i')],
        );
      }
    }
  });
  final storage = await openStudyStorage(tester);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        deckRepositoryProvider.overrideWithValue(repository),
        ...homeOverrides(db, storage: storage),
        ...examOverrides(exam, open: open, locked: locked),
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
  return decks;
}

Future<void> _notes(WidgetTester tester) => _tap(
  tester,
  find.descendant(
    of: find.bySemanticsLabel(_ko.tabsLabel),
    matching: shownText(_ko.tabNotes),
  ),
);

/// Opens the study time's sheet by 홈's chip over today's goal.
Future<void> _studyTime(WidgetTester tester) =>
    _tap(tester, find.byType(GoalChip));

/// Opens exam mode by its button in the study time's sheet.
Future<void> _examSheet(WidgetTester tester) async {
  await _studyTime(tester);
  await _tap(tester, find.byType(ExamButton));
}

Finder _button(String label) => widgetWithShownText(AppButton, label);

bool _enabled(WidgetTester tester, String label) =>
    tester.widget<AppButton>(_button(label)).onPressed != null;

Finder _day(int day) =>
    find.descendant(of: find.byType(ExamDates), matching: find.text('$day'));

/// A test over [_open], which unmounts the app at its end: drift's stream
/// queries leave a timer that must fire before the test body ends.
void _test(String name, Future<void> Function(WidgetTester tester) body) =>
    testWidgets(name, (tester) async {
      await body(tester);
      await _close(tester);
    });

Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  _test('while exam mode is not open, neither the 노트 tab, a note\'s '
      'menu nor 홈 shows anything of it', (tester) async {
    final exam = FakeExam(exam: (date: _examDate, deckIds: const {}));
    await _open(tester, exam, open: false);
    expect(shownText(_ko.examDaysLeft(30)), findsNothing);
    await _notes(tester);
    await _tap(tester, shownText('Alpha'));
    await _tap(tester, find.byTooltip(_ko.deckActions));
    expect(find.text(_ko.examMode), findsNothing);
  });

  _test('off, its button opens a calendar alone; a day after today picked '
      'and notes chosen, it says what a day asks and turns exam mode on', (
    tester,
  ) async {
    final exam = FakeExam();
    final decks = await _open(tester, exam);
    await _studyTime(tester);
    expect(shownText(_ko.examRowOff), findsOneWidget);
    expect(shownText(_ko.planPlus), findsNothing);
    await _tap(tester, find.byType(ExamButton));

    // Only the calendar, whose past days and today cannot be picked.
    expect(find.text(_ko.examNotes), findsNothing);
    expect(_button(_ko.examTurnOn), findsNothing);
    await _tap(tester, _day(14));
    await _tap(tester, _day(15));
    expect(find.byType(ExamDates), findsOneWidget);

    await _tap(tester, find.byTooltip(_ko.examNextMonth));
    await _tap(tester, _day(14));
    expect(find.byType(ExamDates), findsNothing);
    expect(shownText('11월 14일 토요일'), findsOneWidget);
    expect(find.text(_ko.examRemaining(30)), findsOneWidget);

    // No note, or one with no card, turns nothing on.
    expect(_enabled(tester, _ko.examTurnOn), isFalse);
    await _tap(tester, shownText('Empty').last);
    expect(_enabled(tester, _ko.examTurnOn), isFalse);
    expect(exam.previewed, isEmpty);

    await _tap(tester, shownText('Alpha').last);
    expect(shownText(_ko.examPerDay(44, 9)), findsOneWidget);
    expect(shownText(_ko.examSpread), findsOneWidget);
    // Opened again, the calendar marks the day picked, for the eye and for a
    // screen reader.
    final semantics = tester.ensureSemantics();
    await _tap(tester, shownText('11월 14일 토요일'));
    expect(
      tester.getSemantics(find.bySemanticsLabel('11월 14일 토요일')),
      isSemantics(isSelected: true),
    );
    final mark = find.ancestor(of: _day(14), matching: find.byType(Material));
    expect(
      tester.widget<Material>(mark.first).color,
      AppColors.of(tester.element(mark.first)).accent,
    );
    semantics.dispose();
    await _tap(tester, _day(14));

    await _tap(tester, _button(_ko.examTurnOn));
    expect(exam.saved.single.date, _examDate);
    expect(exam.saved.single.deckIds, {decks['Empty'], decks['Alpha']});
    expect(find.text(_ko.examDate), findsNothing);
  });

  _test('on, the study time\'s button says the date and notes, and '
      'opens the sheet that saves or turns it off', (tester) async {
    final exam = FakeExam(
      exam: (date: _examDate, deckIds: {const DeckId('id0')}),
      plan: shortPlan,
    );
    await _open(tester, exam);
    await _studyTime(tester);
    expect(shownText(_ko.examRowOn('11월 14일', 1)), findsOneWidget);
    await _tap(tester, find.byType(ExamButton));
    expect(shownText(_ko.examShortPerDay(80)), findsOneWidget);
    expect(shownText(_ko.examShortCovers(656, 280)), findsOneWidget);
    expect(shownText(_ko.examShortForAll(170)), findsOneWidget);
    expect(_button(_ko.save), findsOneWidget);
    await _tap(tester, _button(_ko.examTurnOff));
    expect(exam.ended, 1);
    expect(exam.saved, isEmpty);
    expect(find.text(_ko.examDate), findsNothing);
  });

  _test('a read or a write that fails says why, and leaves the sheet as it '
      'was', (tester) async {
    final exam = FakeExam(
      exam: (date: _examDate, deckIds: const {}),
      failure: const StudyStorageFailure(FormatException()),
    );
    final decks = await _open(tester, exam);
    await _examSheet(tester);
    await _tap(tester, shownText('Alpha').last);
    expect(decks, isNotEmpty);
    // The plan's read.
    expect(shownText(_ko.storageFailure), findsOneWidget);
    await _tap(tester, _button(_ko.save));
    // And the write's.
    expect(shownText(_ko.storageFailure), findsNWidgets(2));
    await _tap(tester, _button(_ko.examTurnOff));
    expect(find.text(_ko.examDate), findsOneWidget);
    expect(exam.ended, 0);

    exam.failure = null;
    await _tap(tester, _button(_ko.examTurnOff));
    expect(exam.ended, 1);
    expect(find.text(_ko.examDate), findsNothing);
  });

  _test('on the exam\'s day the study time and 홈 say so, and the sheet asks '
      'for a new date', (tester) async {
    final exam = FakeExam(exam: (date: _today, deckIds: const {}));
    await _open(tester, exam);
    expect(shownText(_ko.examToday), findsOneWidget);
    await _examSheet(tester);
    expect(find.byType(ExamDates), findsOneWidget);
  });

  _test('without 플러스 its button says so and opens no sheet', (tester) async {
    await _open(tester, FakeExam(), locked: true);
    await _studyTime(tester);
    expect(shownText(_ko.planPlus), findsOneWidget);
    await _tap(tester, find.byType(ExamButton));
    expect(shownText(_ko.examPlusTitle), findsOneWidget);
    expect(shownText(_ko.examPlusLine), findsOneWidget);
    expect(find.text(_ko.examDate), findsNothing);
    // With nothing to sell it here, the popup only closes.
    expect(find.text(_ko.planLearnPlus), findsNothing);
  });

  for (final on in [false, true]) {
    _test('a note\'s menu opens the sheet with that note chosen'
        '${on ? ' beside the ones on the exam' : ''}', (tester) async {
      final exam = FakeExam(
        exam: on ? (date: _examDate, deckIds: {const DeckId('id0')}) : null,
      );
      final decks = await _open(tester, exam);
      await _notes(tester);
      await _tap(tester, shownText('Beta'));
      await _tap(tester, find.byTooltip(_ko.deckActions));
      await _tap(tester, shownText(_ko.examMode));
      if (!on) {
        await _tap(tester, find.byTooltip(_ko.examNextMonth));
        await _tap(tester, _day(14));
      }
      expect(exam.previewed.last.deckIds, {
        if (on) decks['Alpha'],
        decks['Beta'],
      });
    });
  }

  _test('홈 says the days left under the time, and on a short screen on '
      'its line', (tester) async {
    for (final (screen, short) in [
      (const Size(390, 844), false),
      (const Size(375, 667), true),
    ]) {
      final exam = FakeExam(exam: (date: _examDate, deckIds: const {}));
      await _open(tester, exam, screen: screen, notes: const ['Alpha']);
      final days = _ko.examDaysLeft(30);
      expect(shownText(days), short ? findsNothing : findsOneWidget);
      expect(
        find.textContaining(' · ', findRichText: true),
        short ? findsOneWidget : findsNothing,
      );
      await _close(tester);
    }
  });

  _test('the calendar and the notes are read, and picked by keyboard', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final exam = FakeExam();
    await _open(tester, exam);
    await _examSheet(tester);
    expect(
      tester.getSemantics(find.bySemanticsLabel('10월 15일 목요일')),
      isSemantics(isButton: true, hasEnabledState: true, isEnabled: false),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('10월 16일 금요일')),
      isSemantics(isButton: true, isEnabled: true, hasTapAction: true),
    );

    // Tab to a day and press Enter.
    for (var i = 0; i < 20; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final focused = FocusManager.instance.primaryFocus?.context;
      if (focused?.findAncestorWidgetOfExactType<ExamDates>() != null &&
          focused?.findAncestorWidgetOfExactType<IconButton>() == null) {
        break;
      }
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await _settle(tester);
    expect(find.byType(ExamDates), findsNothing);
    expect(
      tester.getSemantics(shownText('Alpha').last),
      isSemantics(hasSelectedState: true, isSelected: false),
    );
    semantics.dispose();
  });
}
