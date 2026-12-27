import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/database/database.dart';
import 'package:knowno/deck/deck.dart';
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
  late Deck deck;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    directory = newMediaDirectory();
    media = MediaStore(
      db,
      FakeMediaServer(),
      directory: directory,
      clock: () => DateTime.utc(2026, 10, 26),
      newId: const Uuid().v4,
    );
    decks = DeckRepository(
      db,
      clock: DateTime.now,
      newId: const Uuid().v4,
      media: media,
    );
    deck = await decks.createDeck('French');
  });

  tearDown(() async {
    await db.close();
    await deleteMediaDirectory(directory);
  });

  /// Opens the sheet over [shown] from a button.
  Future<void> open(WidgetTester tester, Deck shown) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          deckRepositoryProvider.overrideWithValue(decks),
          mediaStoreProvider.overrideWithValue(media),
        ],
        child: MaterialApp(
          theme: lightTheme,
          locale: const Locale('ko'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showDeckAppearanceSheet(context, deck: shown),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(shownText('open'));
    await tester.pumpAndSettle();
  }

  /// Taps [label] and lets what it starts finish: each step of real file and
  /// database work completes in real time, and its continuation on a pump.
  Future<void> tapAndFinish(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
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

  Future<Deck> stored(WidgetTester tester) async =>
      (await tester.runAsync(() => decks.getDeck(deck.id)))!;

  /// The cover previewed over the choices.
  Cover previewed(WidgetTester tester) =>
      tester.widget<NoteCover>(find.byType(NoteCover)).cover;

  testWidgets(
    'every cover is a named button painted whole, the one the name says selected, and 저장 stores the one chosen',
    (tester) async {
      await open(tester, deck);
      final ko = lookupAppLocalizations(const Locale('ko'));
      final names = {
        for (final cover in Cover.values) ko.coverName(cover.name),
      };
      expect(names, hasLength(Cover.values.length));
      for (final name in names) {
        expect(find.bySemanticsLabel(name), findsOneWidget, reason: name);
        final size = tester.getSize(find.bySemanticsLabel(name));
        expect(size.shortestSide, greaterThanOrEqualTo(48), reason: name);
      }
      for (final tile in tester.widgetList<CoverTile>(find.byType(CoverTile))) {
        expect(tile.painted, 1);
      }
      expect(previewed(tester), Cover.wordCards);
      expect(
        tester.getSemantics(find.bySemanticsLabel('낱말카드')),
        isSemantics(isButton: true, hasSelectedState: true, isSelected: true),
      );

      await tapAndFinish(tester, find.bySemanticsLabel('등대'));
      expect(previewed(tester), Cover.lighthouse);
      expect(
        tester.getSemantics(find.bySemanticsLabel('낱말카드')),
        isSemantics(isButton: true, hasSelectedState: true, isSelected: false),
      );
      expect((await stored(tester)).icon, isNull);
      await tapAndFinish(tester, shownText('저장'));

      expect(find.byType(BottomSheet), findsNothing);
      expect((await stored(tester)).icon, chosenCoverKey(Cover.lighthouse));
    },
  );

  testWidgets('저장 with nothing chosen stores no cover', (tester) async {
    await open(tester, deck);
    await tapAndFinish(tester, shownText('저장'));
    expect(find.byType(BottomSheet), findsNothing);
    expect((await stored(tester)).icon, isNull);
  });

  testWidgets('a dismissed sheet stores nothing', (tester) async {
    await open(tester, deck);
    await tapAndFinish(tester, find.bySemanticsLabel('등대'));
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect((await stored(tester)).icon, isNull);
  });

  testWidgets(
    'a deck with a photo shows it and no cover to choose until 사진 삭제, whose 저장 stores none and releases the photo; no photo can be added',
    (tester) async {
      final image = (await tester.runAsync(
        () => media.addImage(preparedImage(1)),
      ))!;
      await tester.runAsync(() => decks.setImage(deck.id, image));
      await open(tester, await stored(tester));
      expect(tester.widget<NoteCover>(find.byType(NoteCover)).photo, image);
      expect(find.bySemanticsLabel('등대'), findsNothing);

      await tapAndFinish(tester, shownText('사진 삭제'));
      expect(shownText('사진 삭제'), findsNothing);
      expect(find.textContaining('사진'), findsNothing);
      expect(find.bySemanticsLabel('등대'), findsOneWidget);
      expect((await stored(tester)).image, image);
      await tapAndFinish(tester, shownText('저장'));

      expect((await stored(tester)).image, isNull);
      final released = (await tester.runAsync(
        () => db.select(db.mediaDeletions).get(),
      ))!;
      expect(released.map((row) => row.id), [image.value]);
    },
  );
}
