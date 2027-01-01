import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/material.dart' hide Card;
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/design/app_search_field.dart';
import 'package:knowno/design/raised_icon_button.dart';
import 'package:knowno/design/screen_skeleton.dart';
import 'package:knowno/home/src/deck_screen.dart';

import 'package:knowno/deck/deck.dart';
import 'package:knowno/sharing/sharing.dart';

import '../app_fonts.dart';
import '../sharing/fakes.dart';
import '../word_breaks.dart';
import 'deck_screens.dart';

/// Where [screen]'s title, buttons and search stand, down the screen.
({double title, List<double> buttons, double search}) _heights(
  WidgetTester tester,
  Finder screen,
) {
  Finder within(Finder of) => find.descendant(of: screen, matching: of);
  return (
    title: tester.getRect(within(find.byType(ScreenTitle))).top,
    buttons: [
      for (final button in within(find.byType(RaisedIconButton)).evaluate())
        tester.getRect(find.byWidget(button.widget)).top,
    ],
    search: tester.getRect(within(find.byType(AppSearchField))).top,
  );
}

final _sharing = sharingServiceProvider.overrideWith(
  (ref) => SharingService(
    server: FakeSharingServer(),
    decks: ref.watch(deckRepositoryProvider),
    reachability: FakeReachability(),
    clock: DateTime.now,
  ),
);

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  setUpAll(loadAppFonts);

  for (final width in [320.0, 390.0]) {
    for (final scale in [1.0, 1.4]) {
      testWidgets(
        'on a $width wide phone at text scale $scale, the 노트 tab and a note '
        'stand their title, buttons and search at the same heights',
        (tester) async {
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          final screens = await DeckScreens.open(
            tester,
            cards: {'Chat': 'cat'},
            locale: const Locale('ko'),
            fromHome: true,
            overrides: [_sharing],
          );
          tester.view.physicalSize = Size(width, 844);
          tester.view.padding = const FakeViewPadding(top: 44);
          await screens.tap(shownText('노트').last);
          final tab = _heights(tester, find.byType(ScreenSkeleton).last);

          await screens.tap(shownText('French'));
          final note = _heights(
            tester,
            find.descendant(
              of: find.byType(DeckScreen),
              matching: find.byType(ScreenSkeleton),
            ),
          );

          expect(note.title, moreOrLessEquals(tab.title));
          expect(tab.buttons, hasLength(2));
          expect(note.buttons, tab.buttons);
          expect(note.search, moreOrLessEquals(tab.search));
          await screens.close();
        },
      );
    }
  }
}
