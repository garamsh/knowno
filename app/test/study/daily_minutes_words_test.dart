import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/database/database.dart';
import 'package:knowno/deck/deck.dart';
import 'package:knowno/design/theme.dart';
import 'package:knowno/l10n/app_localizations.dart';
import 'package:knowno/study/src/daily_minutes_sheet.dart';

import '../app_fonts.dart';
import '../home/home_data.dart';
import '../word_breaks.dart';
import 'minutes_sheet.dart';
import 'study_storage.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  setUpAll(loadAppFonts);
  final ko = lookupAppLocalizations(const Locale('ko'));

  for (final scale in [1.0, 3.12]) {
    testWidgets(
      'on a 390 wide phone at text scale $scale, in the bundled fonts, 하루 학습 시간 '
      'says in two tiles how many cards start and on what date the last does',
      (tester) async {
        tester.view
          ..physicalSize = const Size(390, 844)
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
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
        await tester.runAsync(() => storeNewCards(decks, 40));
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              deckRepositoryProvider.overrideWithValue(decks),
              ...homeOverrides(db, storage: storage),
            ],
            child: MaterialApp(
              theme: lightTheme,
              locale: const Locale('ko'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: const Scaffold(body: DailyMinutesRow()),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(shownText(ko.dailyMinutesTitle));
        await tester.pumpAndSettle();
        await waitForPicker(tester, more: ko.dailyMinutesMore);

        // 19 of the 40 on October 15, the rest at 19 a day: two more days.
        expect(shownText('약 19장'), findsOneWidget);
        expect(shownText('10월 17일'), findsOneWidget);
        // At the default size the tiles still sit side by side.
        double top(String title) => tester.getTopLeft(shownText(title)).dy;
        expect(
          top(ko.dailyMinutesFreshTitle) == top(ko.dailyMinutesAllTitle),
          scale == 1.0,
        );
      },
    );
  }
}
