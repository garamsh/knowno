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

  testWidgets(
    'every cover is a named button painted whole, the one the name says selected, and a tap stores its cover and closes the sheet',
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
      expect(
        tester.getSemantics(find.bySemanticsLabel('낱말카드')),
        isSemantics(isButton: true, hasSelectedState: true, isSelected: true),
      );

      await tapAndFinish(tester, find.bySemanticsLabel('등대'));

      expect(find.byType(BottomSheet), findsNothing);
      expect((await stored(tester)).icon, chosenCoverKey(Cover.lighthouse));
    },
  );

  testWidgets('a dismissed sheet stores nothing', (tester) async {
    await open(tester, deck);
    await tester.tap(find.byTooltip('닫기'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect((await stored(tester)).icon, isNull);
  });

  testWidgets(
    'a deck with a photo shows it over the covers, none selected, and says the cover tapped takes its place, which releases the photo',
    (tester) async {
      final image = (await tester.runAsync(
        () => media.addImage(preparedImage(1)),
      ))!;
      await tester.runAsync(() => decks.setImage(deck.id, image));
      await open(tester, await stored(tester));
      expect(tester.widget<NoteCover>(find.byType(NoteCover)).photo, image);
      expect(shownText('표지를 고르면 지금 사진은 지워져요'), findsOneWidget);
      expect(
        tester.getSemantics(find.bySemanticsLabel('낱말카드')),
        isSemantics(isButton: true, hasSelectedState: true, isSelected: false),
      );

      await tapAndFinish(tester, find.bySemanticsLabel('등대'));
      final after = await stored(tester);
      expect(after.image, isNull);
      expect(after.icon, chosenCoverKey(Cover.lighthouse));
      final released = (await tester.runAsync(
        () => db.select(db.mediaDeletions).get(),
      ))!;
      expect(released.map((row) => row.id), [image.value]);
    },
  );
}
