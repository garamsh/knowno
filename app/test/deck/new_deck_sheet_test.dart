import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/database/database.dart' hide DeckRow;
import 'package:knowno/deck/deck.dart';
import 'package:knowno/design/app_button.dart';
import 'package:knowno/design/theme.dart';
import 'package:knowno/l10n/app_localizations.dart';
import 'package:knowno/media/media.dart';
import 'package:uuid/uuid.dart';

import '../media/fakes.dart';
import '../word_breaks.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late AppDatabase db;
  late Directory directory;
  late MediaStore media;
  late DeckRepository decks;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    directory = newMediaDirectory();
    media = MediaStore(
      db,
      FakeMediaServer(),
      directory: directory,
      clock: () => DateTime.utc(2026, 11, 3),
      newId: const Uuid().v4,
    );
    decks = DeckRepository(
      db,
      clock: DateTime.now,
      newId: const Uuid().v4,
      media: media,
    );
  });

  tearDown(() async {
    await db.close();
    await deleteMediaDirectory(directory);
  });

  /// Opens 새 노트 from a button, at [textScale], and returns what it pops
  /// with once it closes.
  Future<List<Deck?>> open(
    WidgetTester tester, {
    double textScale = 1,
    ThemeData? theme,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final result = <Deck?>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          deckRepositoryProvider.overrideWithValue(decks),
          mediaStoreProvider.overrideWithValue(media),
        ],
        child: MaterialApp(
          theme: theme ?? lightTheme,
          locale: const Locale('ko'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery.withClampedTextScaling(
            minScaleFactor: textScale,
            maxScaleFactor: textScale,
            child: child!,
          ),
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async =>
                  result.add(await showNewDeckSheet(context)),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(shownText('open'));
    await tester.pumpAndSettle();
    return result;
  }

  /// Taps [finder] and lets the real file and database work it starts
  /// finish.
  Future<void> tapAndFinish(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    // A scroll still running, such as the focused field's reveal, takes the
    // tap from the form, so the tap waits for the form to settle.
    await tester.pumpAndSettle();
    await tester.tap(finder);
    for (var step = 0; step < 20; step++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  /// The one cover over the name.
  CoverTile shown(WidgetTester tester) =>
      tester.widget<CoverTile>(find.byType(CoverTile));

  bool canMake(WidgetTester tester) =>
      tester
          .widget<AppButton>(widgetWithShownText(AppButton, '만들기'))
          .onPressed !=
      null;

  testWidgets(
    'opens on its cover unpainted and the name focused, with 만들기 waiting for a name',
    (tester) async {
      await open(tester);
      final editable = tester.widget<EditableText>(find.byType(EditableText));
      expect(editable.focusNode.hasFocus, isTrue);
      expect(shown(tester).painted, 0);
      expect(tester.getSize(find.byType(CoverTile)).width, 96);
      expect(find.textContaining('사진'), findsNothing);
      expect(canMake(tester), isFalse);
      await tester.enterText(find.byType(EditableText), '  ');
      await tester.pump();
      expect(canMake(tester), isFalse);
      await tester.enterText(find.byType(EditableText), '토익');
      await tester.pump();
      expect(canMake(tester), isTrue);
      await tester.pumpAndSettle(const Duration(milliseconds: 300));
    },
  );

  testWidgets(
    'the cover changes once the typing has rested 0.3 seconds, and not before',
    (tester) async {
      await open(tester);
      final before = shown(tester).cover;
      expect(before, isNot(Cover.candle));
      await tester.enterText(find.byType(EditableText), '화학');
      await tester.pump(const Duration(milliseconds: 200));
      await tester.enterText(find.byType(EditableText), '화학 기초');
      await tester.pump(const Duration(milliseconds: 299));
      expect(shown(tester).cover, before);
      await tester.pump(const Duration(milliseconds: 1));
      expect(shown(tester).cover, Cover.candle);
    },
  );

  testWidgets(
    'the cover goes back to the one it opened on while the name is cleared, and follows the name written again',
    (tester) async {
      await open(tester);
      final before = shown(tester).cover;
      for (final (name, cover) in [
        ('화학 기초', Cover.candle),
        ('', before),
        ('영어 단어', Cover.teapot),
      ]) {
        await tester.enterText(find.byType(EditableText), name);
        await tester.pump(const Duration(milliseconds: 300));
        expect(shown(tester).cover, cover, reason: name);
      }
    },
  );

  testWidgets(
    'a cover tapped returns to the name and stays whatever the name then says; 만들기 stores it',
    (tester) async {
      final result = await open(tester);
      await tester.enterText(find.byType(EditableText), '화학 기초');
      await tester.pump();
      await tester.tap(find.byType(CoverTile));
      await tester.pumpAndSettle();
      expect(find.byType(CoverTile), findsNWidgets(Cover.values.length));
      // The cover the name says is ringed at once, the typing rested or not.
      expect(
        tester.getSemantics(find.bySemanticsLabel('양초')),
        isSemantics(isButton: true, hasSelectedState: true, isSelected: true),
      );
      await tester.tap(find.bySemanticsLabel('달팽이'));
      await tester.pumpAndSettle();

      expect(find.text('화학 기초'), findsOneWidget);
      final editable = tester.widget<EditableText>(find.byType(EditableText));
      expect(editable.focusNode.hasFocus, isTrue);
      // Cleared, then written again as another subject.
      for (final name in ['', '토익']) {
        await tester.enterText(find.byType(EditableText), name);
        await tester.pump(const Duration(seconds: 1));
        expect(shown(tester).cover, Cover.snail);
      }
      await tapAndFinish(tester, shownText('만들기'));
      final made = (await tester.runAsync(
        () => decks.getDeck(result.single!.id),
      ))!;
      expect((made.name, made.icon), ('토익', chosenCoverKey(Cover.snail)));
    },
  );

  testWidgets(
    'back and ✕ on the covers lead to the name as typed, and ✕ there makes no note',
    (tester) async {
      final result = await open(tester);
      await tester.enterText(find.byType(EditableText), '화학 기초');
      for (final leave in [
        () => tester.binding.handlePopRoute(),
        () => tester.tap(find.byTooltip('닫기')),
      ]) {
        await tester.tap(find.bySemanticsLabel('표지 바꾸기'));
        await tester.pumpAndSettle();
        expect(find.bySemanticsLabel('달팽이'), findsOneWidget);
        await leave();
        await tester.pumpAndSettle();
        expect(find.text('화학 기초'), findsOneWidget);
      }
      await tester.tap(find.byTooltip('닫기'));
      await tester.pumpAndSettle();
      expect(result, [null]);
      final stored = await tester.runAsync(() => db.select(db.decks).get());
      expect(stored, isEmpty);
    },
  );

  testWidgets(
    'a note of no known subject is made with the cover it showed, and none stored',
    (tester) async {
      final result = await open(tester);
      await tester.enterText(find.byType(EditableText), '3단원');
      await tester.pump(const Duration(milliseconds: 300));
      final before = shown(tester).cover;
      await tapAndFinish(tester, shownText('만들기'));
      final made = (await tester.runAsync(
        () => decks.getDeck(result.single!.id),
      ))!;
      expect(made.icon, isNull);
      expect(coverOf(id: made.id, name: made.name), before);
    },
  );

  for (final (theme, name) in [(lightTheme, 'light'), (darkTheme, 'dark')]) {
    testWidgets(
      'at the largest text size in the $name theme, the name and the covers lay out with nothing clipped',
      (tester) async {
        await open(tester, textScale: 3.12, theme: theme);
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.bySemanticsLabel('표지 바꾸기'));
        await tester.tap(find.bySemanticsLabel('표지 바꾸기'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(CoverTile), findsNWidgets(Cover.values.length));
      },
    );
  }
}
