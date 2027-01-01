import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/design/app_button.dart';
import 'package:knowno/design/app_icon.dart';
import 'package:knowno/design/app_sheet.dart';
import 'package:knowno/design/theme.dart';
import 'package:knowno/home/src/exam_button.dart';
import 'package:knowno/home/src/study_time_sheet.dart';
import 'package:knowno/home/src/study_time_steps.dart';
import 'package:knowno/l10n/app_localizations.dart';
import 'package:knowno/study/study.dart';

import '../app_fonts.dart';
import '../word_breaks.dart';

final _ko = lookupAppLocalizations(const Locale('ko'));

/// What the sheet told its opener.
class _Calls {
  final saved = <int>[];
  var ended = 0;
  var failing = false;
  StudyTimeNext? next;
  var closed = false;
}

/// A stand-in's count: 5 cards a minute of 704.
Future<StudyTimePreview> _preview(int minutes) async =>
    (cards: (minutes * 5).clamp(0, 704), all: minutes * 5 >= 704);

Future<_Calls> _open(
  WidgetTester tester, {
  int minutes = 10,
  bool startedToday = false,
  StudyTimeExam? exam,
  bool plus = true,
  Size screen = const Size(390, 844),
  double scale = 1,
}) async {
  tester.view.physicalSize = screen;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final calls = _Calls();
  Future<void> write(void Function() done) async {
    if (calls.failing) throw StudyStorageFailure(Exception('full'));
    done();
  }

  await tester.pumpWidget(
    MaterialApp(
      theme: lightTheme,
      locale: const Locale('ko'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async {
            calls.next = await showAppSheet<StudyTimeNext>(
              context,
              builder: (_) => StudyTimeSheet(
                minutes: minutes,
                startedToday: startedToday,
                exam: exam,
                plus: plus,
                preview: _preview,
                onSave: (value) => write(() => calls.saved.add(value)),
                onEndExam: () => write(() => calls.ended++),
              ),
            );
            calls.closed = true;
          },
          child: const Text('open'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return calls;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder _step(String label) => find.bySemanticsLabel(label);

/// The large time, by what a screen reader reads of it.
Finder _figure(int minutes) =>
    find.bySemanticsLabel(_ko.studyTimeType(studyTimeWords(_ko, minutes)));

Finder _button(String label) => find.byWidgetPredicate(
  (widget) => widget is AppButton && widget.label == label,
);

StudyTimeExam _exam({
  required int daysLeft,
  required int cards,
  bool short = false,
}) => (
  date: DateTime.utc(2026, 11, 14),
  notes: 2,
  daysLeft: daysLeft,
  cards: cards,
  short: short,
);

void main() {
  setUpAll(loadAppFonts);

  test('− and + stop every 5 minutes to an hour, every 30 to three, then '
      'every hour, and a typed time is the nearest that can be picked', () {
    final up = [10];
    for (
      var next = studyTimeStep(10, forward: true);
      next != null;
      next = studyTimeStep(next, forward: true)
    ) {
      up.add(next);
    }
    expect(up.take(11), [10, 15, 20, 25, 30, 35, 40, 45, 50, 55, 60]);
    expect(up.skip(11).take(4), [90, 120, 150, 180]);
    expect(up.skip(15).first, 240);
    expect(up.last, 1440);
    expect(studyTimeStep(10, forward: false), isNull);
    // Between two stops it goes to the next one over.
    expect(studyTimeStep(85, forward: true), 90);
    expect(studyTimeStep(85, forward: false), 60);
    expect(nearestStudyTime(0), 10);
    expect(nearestStudyTime(12), 10);
    expect(nearestStudyTime(13), 15);
    expect(nearestStudyTime(9999), 1440);
  });

  testWidgets('a press of + steps and recounts, a held one goes on, and only '
      '저장 saves', (tester) async {
    final handle = tester.ensureSemantics();
    final calls = await _open(tester);
    expect(shownText(_ko.studyTimeCards(50)), findsOneWidget);
    expect(
      tester.getSemantics(_step(_ko.studyTimeLess)),
      matchesSemantics(
        label: _ko.studyTimeLess,
        isButton: true,
        hasEnabledState: true,
      ),
    );

    await _tap(tester, _step(_ko.studyTimeMore));
    expect(_figure(15), findsOneWidget);
    expect(shownText(_ko.studyTimeCards(75)), findsOneWidget);
    expect(calls.saved, isEmpty);

    final held = await tester.startGesture(
      tester.getCenter(_step(_ko.studyTimeMore)),
    );
    await tester.pump(const Duration(milliseconds: 500));
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 130));
    }
    await held.up();
    await tester.pumpAndSettle();
    // Four steps past 15, and no more once let go.
    expect(_figure(35), findsOneWidget);

    await _tap(tester, _button(_ko.save));
    expect(calls.saved, [35]);
    expect(find.byType(StudyTimeSheet), findsNothing);
    handle.dispose();
  });

  testWidgets('a quick time is picked at a press, and closing saves nothing', (
    tester,
  ) async {
    final calls = await _open(tester);
    await _tap(tester, find.text('1시간'));
    expect(shownText(_ko.studyTimeCards(300)), findsOneWidget);
    await _tap(tester, find.text('2시간'));
    expect(shownText(_ko.studyTimeCards(600)), findsOneWidget);
    await _tap(
      tester,
      find.byTooltip(
        MaterialLocalizations.of(tester.element(find.byType(StudyTimeSheet)))
            .closeButtonTooltip,
      ),
    );
    expect(calls.closed, isTrue);
    expect(calls.saved, isEmpty);
  });

  testWidgets('the large time is pressed and typed, recounts as it is, and is '
      'the nearest that can be picked', (tester) async {
    final handle = tester.ensureSemantics();
    final calls = await _open(tester);
    await _tap(tester, _figure(10));
    await tester.enterText(find.byType(TextField).first, '1');
    await tester.enterText(find.byType(TextField).last, '27');
    await tester.pumpAndSettle();
    expect(shownText(_ko.studyTimeCards(425)), findsOneWidget);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(_figure(85), findsOneWidget);

    await _tap(tester, _figure(85));
    await tester.enterText(find.byType(TextField).first, '99');
    await tester.pumpAndSettle();
    expect(shownText(_ko.studyTimeAllCards(704)), findsOneWidget);
    // Saved with the fields still open.
    await _tap(tester, _button(_ko.save));
    expect(calls.saved, [1440]);
    handle.dispose();
  });

  testWidgets('a day with an answer says the new time counts from tomorrow', (
    tester,
  ) async {
    await _open(tester);
    expect(shownText(_ko.studyTimeTomorrow), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await _open(tester, startedToday: true);
    expect(shownText(_ko.studyTimeTomorrow), findsOneWidget);
  });

  testWidgets('a save that fails is said, keeps the time and can be tried '
      'again', (tester) async {
    final calls = await _open(tester);
    await _tap(tester, find.text('30분'));
    calls.failing = true;
    await _tap(tester, _button(_ko.save));
    expect(
      shownText(
        describeStudyFailure(_ko, StudyStorageFailure(Exception('full'))),
      ),
      findsOneWidget,
    );
    expect(shownText(_ko.studyTimeCards(150)), findsOneWidget);
    calls.failing = false;
    await _tap(tester, _button(_ko.save));
    expect(calls.saved, [30]);
    expect(find.byType(StudyTimeSheet), findsNothing);
  });

  testWidgets('the 시험 모드 button closes the sheet for the exam sheet', (
    tester,
  ) async {
    final calls = await _open(tester);
    await _tap(tester, find.byType(ExamButton));
    expect(calls.next, StudyTimeNext.exam);
    expect(calls.saved, isEmpty);
  });

  testWidgets('while an exam sets the day its button closes the sheet for the '
      'exam sheet', (tester) async {
    final calls = await _open(tester, exam: _exam(daysLeft: 30, cards: 44));
    await _tap(tester, find.byType(ExamButton));
    expect(calls.next, StudyTimeNext.exam);
    expect(calls.ended, 0);
  });

  testWidgets('without 플러스 the button says it is 플러스\'s', (tester) async {
    await _open(tester, plus: false);
    expect(shownText(_ko.planPlus), findsOneWidget);
  });

  testWidgets('while an exam sets the day it shows instead, and a time takes '
      'its place only after asking', (tester) async {
    final calls = await _open(tester, exam: _exam(daysLeft: 30, cards: 44));
    expect(shownText(_ko.examDaysLeft(30)), findsOneWidget);
    expect(shownText(_ko.studyTimeExamCards(44)), findsOneWidget);
    expect(_button(_ko.save), findsNothing);
    expect(shownText(_ko.examRowOn('11월 14일', 2)), findsOneWidget);
    expect(shownText(_ko.planPlus), findsNothing);

    await _tap(tester, shownText(_ko.studyTimeByTime));
    expect(shownText(_ko.studyTimeEndExamTitle), findsOneWidget);
    expect(
      shownText(_ko.studyTimeEndExamLine(studyTimeWords(_ko, 10))),
      findsOneWidget,
    );
    await _tap(tester, _button(_ko.cancel));
    expect(calls.ended, 0);
    expect(shownText(_ko.examDaysLeft(30)), findsOneWidget);

    await _tap(tester, shownText(_ko.studyTimeByTime));
    calls.failing = true;
    await _tap(tester, _button(_ko.studyTimeEndExam));
    expect(calls.ended, 0);
    expect(shownText(_ko.studyTimeEndExamTitle), findsOneWidget);
    calls.failing = false;
    await _tap(tester, _button(_ko.studyTimeEndExam));
    expect(calls.ended, 1);
    // Back on the time, which can now be saved.
    expect(_button(_ko.save), findsOneWidget);
  });

  for (final (exam, line) in [
    (
      _exam(daysLeft: 30, cards: 80, short: true),
      _ko.studyTimeExamShortCards(80),
    ),
    (_exam(daysLeft: 0, cards: 12), _ko.studyTimeExamDayCards(12)),
  ]) {
    testWidgets('short of time or on the exam\'s day the cards are no average: '
        '$line', (tester) async {
      await _open(tester, exam: exam);
      expect(shownText(line), findsOneWidget);
    });
  }

  testWidgets('the keyboard reaches + and presses it', (tester) async {
    final handle = tester.ensureSemantics();
    await _open(tester);
    final plus = find.byWidgetPredicate(
      (widget) => widget is AppIcon && widget.glyph == AppGlyph.plus,
    );
    for (var i = 0; i < 12; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      if (Focus.of(tester.element(plus)).hasPrimaryFocus) break;
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(_figure(15), findsOneWidget);
    handle.dispose();
  });

  for (final (screen, scale) in [
    (const Size(320, 568), 1.0),
    (const Size(360, 640), 1.0),
    (const Size(320, 568), 3.12),
    (const Size(390, 844), 2.0),
  ]) {
    testWidgets('it lays out whole on $screen at text $scale', (tester) async {
      await _open(
        tester,
        minutes: 23 * 60 + 55,
        startedToday: true,
        screen: screen,
        scale: scale,
      );
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(_button(_ko.save));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(_button(_ko.save)).bottom,
        lessThanOrEqualTo(screen.height),
      );
    });
  }

  testWidgets('at the largest text on a small phone the time, − and + stand '
      'over 저장 unscrolled', (tester) async {
    final handle = tester.ensureSemantics();
    const screen = Size(320, 568);
    await _open(tester, minutes: 90, screen: screen, scale: 3.12);
    final save = tester.getRect(_button(_ko.save)).top;
    for (final part in [
      _figure(90),
      _step(_ko.studyTimeLess),
      _step(_ko.studyTimeMore),
    ]) {
      expect(tester.getRect(part).bottom, lessThanOrEqualTo(save));
    }
    handle.dispose();
  });
}
