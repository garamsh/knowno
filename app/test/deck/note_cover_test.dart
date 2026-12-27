import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/database/database.dart';
import 'package:knowno/deck/deck.dart';
import 'package:knowno/design/theme.dart';
import 'package:knowno/media/media.dart';
import 'package:uuid/uuid.dart';

import '../media/fakes.dart';

const _id = DeckId('00000000-0000-4000-8000-000000000001');

Deck _deck({String? icon, MediaId? image}) => Deck(
  id: _id,
  name: 'French',
  createdAt: DateTime.utc(2026, 10, 26),
  updatedAt: DateTime.utc(2026, 10, 26),
  icon: icon,
  image: image,
);

Future<void> _pump(WidgetTester tester, Widget tile) => tester.pumpWidget(
  MaterialApp(
    theme: lightTheme,
    home: Scaffold(body: Center(child: tile)),
  ),
);

Cover _cover(WidgetTester tester) =>
    tester.widget<CoverTile>(find.byType(CoverTile)).cover;

void main() {
  testWidgets("a deck's cover is its stored one, or else its name's", (
    tester,
  ) async {
    await _pump(tester, NoteCover.of(_deck(), painted: 0.5));
    expect(_cover(tester), Cover.wordCards);

    await _pump(
      tester,
      NoteCover.of(_deck(icon: chosenCoverKey(Cover.snail)), painted: 0.5),
    );
    expect(_cover(tester), Cover.snail);
  });

  group('with an image', () {
    late AppDatabase db;
    late FakeMediaServer server;
    late MediaStore store;
    late Directory directory;

    setUp(() {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      db = AppDatabase(NativeDatabase.memory());
      server = FakeMediaServer();
      directory = newMediaDirectory();
      store = MediaStore(
        db,
        server,
        directory: directory,
        clock: () => DateTime.utc(2026, 10, 26),
        newId: const Uuid().v4,
      );
    });

    tearDown(() async {
      await db.close();
      await deleteMediaDirectory(directory);
    });

    /// Pumps [tile] reading through [store], and lets the store's file read
    /// finish, which needs real time: until [shown] is found, if given.
    Future<void> pumpWithStore(
      WidgetTester tester,
      Widget tile, {
      Finder? shown,
    }) async {
      await tester.runAsync(
        () => tester.pumpWidget(
          ProviderScope(
            overrides: [mediaStoreProvider.overrideWithValue(store)],
            child: MaterialApp(
              theme: lightTheme,
              home: Scaffold(body: Center(child: tile)),
            ),
          ),
        ),
      );
      for (var step = 0; step < (shown == null ? 10 : 200); step++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
        if (shown != null && shown.evaluate().isNotEmpty) return;
      }
    }

    testWidgets(
      'a deck whose image the device holds shows it in place of its cover',
      (tester) async {
        final id = (await tester.runAsync(
          () => store.addImage(preparedImage(1)),
        ))!;

        await pumpWithStore(
          tester,
          NoteCover.of(_deck(image: id), painted: 0.5),
          shown: find.byType(Image),
        );

        final image = tester.widget<Image>(find.byType(Image));
        expect((image.image as MemoryImage).bytes, preparedImage(1).bytes);
        expect(find.byType(CoverTile), findsNothing);
      },
    );

    testWidgets(
      'a deck whose image neither the device nor the server holds shows its cover',
      (tester) async {
        server.offline = true;
        const id = MediaId('00000000-0000-4000-8000-0000000000aa');

        await pumpWithStore(
          tester,
          NoteCover.of(_deck(image: id), painted: 0.5),
        );

        expect(find.byType(Image), findsNothing);
        expect(find.byType(CoverTile), findsOneWidget);
      },
    );
  });
}
