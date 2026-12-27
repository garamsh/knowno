import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/database/database.dart' hide DeckRow;
import 'package:knowno/deck/deck.dart';
import 'package:knowno/deck/src/editor_group.dart';
import 'package:knowno/design/app_text_field.dart';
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
  Future<List<NewDeck?>> open(
    WidgetTester tester, {
    double textScale = 1,
    ThemeData? theme,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final result = <NewDeck?>[];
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
              onPressed: () async => result.add(
                await Navigator.of(context).push(
                  MaterialPageRoute<NewDeck>(
                    builder: (_) => const NewDeckScreen(),
                  ),
                ),
              ),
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

  Finder field() => widgetWithShownText(AppTextField, '노트 이름');

  /// The label of the name field, not the preview's placeholder.
  Finder label() => find.descendant(of: field(), matching: shownText('노트 이름'));

  /// The white group holding [finder].
  Rect groupOf(WidgetTester tester, Finder finder) => tester.getRect(
    find.ancestor(of: finder, matching: find.byType(EditorGroup)).first,
  );

  testWidgets(
    'the name field opens focused with its hint, its label inside its group at the group\'s inset, one line high on the ground fill',
    (tester) async {
      await open(tester);

      final editable = tester.widget<EditableText>(find.byType(EditableText));
      expect(editable.focusNode.hasFocus, isTrue);
      expect(find.text('예: 토익 단어'), findsOneWidget);
      final group = groupOf(tester, label());
      final shown = tester.getRect(label());
      expect(shown.left - group.left, AppSpace.s16);
      expect(shown.top - group.top, AppSpace.s16);
      final input = tester.getRect(find.byType(TextField));
      expect(input.height, AppSize.field);
      final decorator = tester.widget<InputDecorator>(
        find.byType(InputDecorator),
      );
      final colors = AppColors.of(tester.element(field()));
      expect(decorator.decoration.fillColor, colors.ground);
      // Control: the group itself is drawn on the surface, so the field
      // shows inside it.
      expect(colors.ground, isNot(colors.surface));
    },
  );

  for (final (theme, name) in [(lightTheme, 'light'), (darkTheme, 'dark')]) {
    testWidgets(
      'at the largest text size in the $name theme, 새 노트 lays out with nothing clipped, the label inset as at 1.0',
      (tester) async {
        await open(tester, textScale: 3.12, theme: theme);
        expect(tester.takeException(), isNull);
        final group = groupOf(tester, label());
        expect(tester.getRect(label()).left - group.left, AppSpace.s16);
        // The label keeps its words on its lines: it is not cut.
        final painted = tester.renderObject<RenderParagraph>(
          find.descendant(of: label(), matching: find.byType(RichText)),
        );
        expect(painted.didExceedMaxLines, isFalse);
        await tester.drag(
          find.byType(CustomScrollView),
          const Offset(0, -2000),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  }

  Cover previewed(WidgetTester tester) =>
      tester.widget<NoteCover>(find.byType(NoteCover)).cover;

  testWidgets(
    'the preview shows the cover the name as typed says, and the one chosen over it; 저장 stores the choice',
    (tester) async {
      final result = await open(tester);
      expect(tester.getSize(find.byType(NoteCover)).width, AppSize.cover * 2);
      await tester.enterText(find.byType(EditableText), '화학 기초');
      await tester.pump();
      expect(find.text('화학 기초'), findsNWidgets(2));
      expect(previewed(tester), Cover.candle);
      expect(find.textContaining('사진'), findsNothing);

      await tapAndFinish(tester, find.bySemanticsLabel('달팽이'));
      // The choices are long enough to have scrolled the preview away.
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 4000));
      await tester.pumpAndSettle();
      expect(previewed(tester), Cover.snail);
      await tapAndFinish(tester, shownText('저장'));
      final made = (await tester.runAsync(
        () => decks.getDeck(result.single!.deck.id),
      ))!;
      expect(made.icon, chosenCoverKey(Cover.snail));
    },
  );

  testWidgets(
    'a note of no known subject is made with the cover its preview showed, and none stored',
    (tester) async {
      final result = await open(tester);
      await tester.enterText(find.byType(EditableText), '3단원');
      await tester.pump();
      final shown = previewed(tester);
      await tapAndFinish(tester, shownText('저장'));
      final made = (await tester.runAsync(
        () => decks.getDeck(result.single!.deck.id),
      ))!;
      expect(made.icon, isNull);
      expect(coverOf(id: made.id, name: made.name), shown);
    },
  );
}
