import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/material.dart' hide Card;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/home/src/deck_screen.dart';

import 'package:knowno/design/raised_icon_button.dart';

import '../app_fonts.dart';
import '../word_breaks.dart';
import 'deck_screens.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  setUpAll(loadAppFonts);

  for (final scale in [1.0, 3.12]) {
    testWidgets(
      'on a 390 wide phone at text scale $scale, in the bundled fonts, a long '
      'name keeps two lines beside the back arrow, its end elided, and is read '
      'whole',
      (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final screens = await DeckScreens.open(
          tester,
          cards: {'Chat': 'cat'},
          locale: const Locale('ko'),
        );
        const long = '공무원 영단어 3000: 하루 50개씩 외우는 기출 필수 어휘와 숙어 모음';
        await tester.runAsync(
          () => screens.repository.renameDeck(screens.deck.id, long),
        );
        await screens.push((deck) => DeckScreen(deck: deck));

        final name = tester.renderObject<RenderParagraph>(
          find.descendant(of: shownText(long), matching: find.byType(RichText)),
        );
        // The setup: the name is longer than two lines at this width.
        expect(name.didExceedMaxLines, isTrue);
        final line = TextPainter(
          text: TextSpan(text: '공', style: name.text.style),
          textDirection: TextDirection.ltr,
          textScaler: name.textScaler,
        )..layout();
        addTearDown(line.dispose);
        expect(name.size.height, moreOrLessEquals(line.height * 2));
        final title = tester.getRect(shownText(long));
        expect(
          title.left,
          greaterThanOrEqualTo(tester.getRect(find.byType(BackButton)).right),
        );
        expect(
          title.right,
          lessThanOrEqualTo(
            tester.getRect(find.byType(RaisedIconButton).first).left,
          ),
        );
        expect(find.bySemanticsLabel(long), findsOneWidget);
        await screens.close();
      },
    );
  }

  testWidgets(
    'on a 390 wide phone at text scale 3.12, in the bundled fonts, the name '
    '영단어 기본 wraps between its words, not inside one',
    (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 3.12;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final screens = await DeckScreens.open(
        tester,
        cards: {'Chat': 'cat'},
        locale: const Locale('ko'),
      );
      const name = '영단어 기본';
      await tester.runAsync(
        () => screens.repository.renameDeck(screens.deck.id, name),
      );
      await screens.push((deck) => DeckScreen(deck: deck));

      // The setup and the property: it wraps, and only at its space.
      expectBreaksBetweenWords(tester, name);
      // Read as typed, without the joiners that keep its words whole.
      expect(find.bySemanticsLabel(name), findsOneWidget);
      await screens.close();
    },
  );
}
