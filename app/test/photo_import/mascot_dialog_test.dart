import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/design/app_button.dart';
import 'package:knowno/design/mascot.dart';
import 'package:knowno/photo_import/src/mascot_dialog.dart';
import 'package:knowno/design/theme.dart';
import 'package:knowno/l10n/app_localizations.dart';

import '../word_breaks.dart';

const _title = '이번 달 사진을 다 썼어요';
const _line = '플러스를 구독하면 더 많이 쓸 수 있어요';
const _action = '플러스 알아보기';

void main() {
  Future<List<bool>> open(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double scale = 1,
    ThemeData? theme,
    String? action = _action,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final answers = <bool>[];
    await tester.pumpWidget(
      MaterialApp(
        // A second one in a test starts with no dialog open.
        key: UniqueKey(),
        theme: theme ?? lightTheme,
        locale: const Locale('ko'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => answers.add(
              await showMascotDialog(
                context,
                title: _title,
                line: _line,
                action: action,
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return answers;
  }

  testWidgets(
    'only its action answers yes; closing, a tap beside it and the back do not',
    (tester) async {
      final answers = await open(tester);
      await tester.tap(shownText(_action));
      await tester.pumpAndSettle();
      expect(answers, [true]);
      for (final leave in <Future<void> Function()>[
        () => tester.tap(shownText('닫기')),
        () => tester.tapAt(const Offset(4, 4)),
        () async => tester.binding.handlePopRoute(),
      ]) {
        final answers = await open(tester);
        expect(shownText(_title), findsOneWidget);
        await leave();
        await tester.pumpAndSettle();
        expect(answers, [false]);
        expect(shownText(_title), findsNothing);
      }
    },
  );

  testWidgets(
    'the mascot stands as far over the buttons at a larger text size, on a small phone too',
    (tester) async {
      double over() =>
          tester.getRect(find.byType(AppButton).first).top -
          tester.getRect(find.byType(Mascot)).bottom;
      await open(tester);
      final before = over();
      await open(tester, size: const Size(360, 640), scale: 1.4);
      expect(over(), before);
      for (final text in [_title, _line, _action, '닫기']) {
        expect(shownText(text).hitTestable(), findsOneWidget, reason: text);
      }
    },
  );

  testWidgets('without an action it only closes', (tester) async {
    await open(tester, action: null);
    expect(find.byType(AppButton), findsOneWidget);
    expect(shownText('닫기'), findsOneWidget);
  });

  testWidgets(
    'the mascot stands still inside the card, over the buttons, and a screen reader does not hear it',
    (tester) async {
      mascotsMove = true;
      addTearDown(() => mascotsMove = false);
      final semantics = tester.ensureSemantics();
      await open(tester);
      expect(
        find.descendant(of: find.byType(Mascot), matching: find.byType(Image)),
        findsOneWidget,
        reason: 'the still image, not the drawing that blinks',
      );
      final card = tester.getRect(
        find
            .descendant(
              of: find.byType(Dialog),
              matching: find.byType(Material),
            )
            .first,
      );
      final mascot = tester.getRect(find.byType(Mascot));
      expect(card.expandToInclude(mascot), card);
      expect(
        mascot.bottom,
        lessThan(tester.getRect(find.byType(AppButton).first).top),
      );
      expect(mascot.top, greaterThan(tester.getRect(shownText(_line)).bottom));
      expect(
        find.semantics.byPredicate((node) => node.flagsCollection.isImage),
        findsNothing,
      );
      semantics.dispose();
    },
  );

  testWidgets(
    'at a large text size and on a low screen the words and the buttons take its room, and all of them can be reached',
    (tester) async {
      for (final (size, scale) in [
        (const Size(390, 844), 2.0),
        (const Size(360, 640), 2.0),
        (const Size(844, 390), 1.0),
        (const Size(320, 568), 3.0),
      ]) {
        await open(tester, size: size, scale: scale);
        expect(find.byType(Mascot), findsNothing);
        expect(tester.takeException(), isNull);
        final card = find.descendant(
          of: find.byType(Dialog),
          matching: find.byType(Scrollable),
        );
        for (final text in [_title, _line, _action, '닫기']) {
          for (
            var drags = 0;
            drags < 20 && shownText(text).hitTestable().evaluate().isEmpty;
            drags++
          ) {
            await tester.drag(card, const Offset(0, -100));
            await tester.pumpAndSettle();
          }
          expect(
            shownText(text).hitTestable(),
            findsOneWidget,
            reason: '$size at $scale: $text',
          );
        }
      }
    },
  );

  for (final (name, theme) in [('light', lightTheme), ('dark', darkTheme)]) {
    testWidgets(
      'in the $name theme it meets the tap target and contrast guidelines',
      (tester) async {
        for (final action in [_action, null]) {
          await open(tester, theme: theme, action: action);
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        }
      },
    );
  }
}
