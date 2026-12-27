import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart' hide Card;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/database/database.dart' hide DeckRow;
import 'package:knowno/deck/deck.dart';
import 'package:knowno/design/theme.dart';
import 'package:knowno/home/src/deck_screen.dart';
import 'package:knowno/home/src/home_screen.dart';
import 'package:knowno/l10n/app_localizations.dart';

import '../study/study_storage.dart';
import '../word_breaks.dart';
import 'home_data.dart';

/// Counts the rows the database hands the app, and keeps the reads that did.
class _RowCount extends QueryInterceptor {
  var rows = 0;

  /// Each read's rows and its statement.
  final reads = <String>[];

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    final read = await super.runSelect(executor, statement, args);
    rows += read.length;
    reads.add('${read.length} $statement');
    return read;
  }

  /// Runs [act] and expects it to read at least a row for each of [cards]
  /// cards, so a count that sees no read fails too, and at most [rows] for each,
  /// beside a few that do not grow with the cards.
  Future<void> expectPerCard(
    String what,
    int cards,
    int rows,
    Future<void> Function() act,
  ) async {
    this.rows = 0;
    reads.clear();
    await act();
    expect(
      this.rows,
      inInclusiveRange(cards, cards * rows + 20),
      reason: '$what read, in rows and statements:\n${reads.join('\n')}',
    );
  }
}

/// Each note's cards, every other one studied.
const _notes = {'Small': 30, 'Large': 300, 'Other': 100, 'More': 100};

final int _all = _notes.values.reduce((a, b) => a + b);

/// Stores [_notes] and hands back the count of the reads and what opens the app
/// over them.
Future<(_RowCount, Future<void> Function())> _store(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final count = _RowCount();
  final db = AppDatabase(NativeDatabase.memory().interceptWith(count));
  addTearDown(db.close);
  // Runs before the database closes, even when the test fails before its own.
  addTearDown(() => _close(tester));
  var ids = 0;
  final repository = DeckRepository(
    db,
    clock: () => DateTime.utc(2026, 10, 15),
    newId: () => 'id${ids++}',
  );
  await tester.runAsync(() async {
    for (final MapEntry(key: name, value: cards) in _notes.entries) {
      final deck = await repository.createDeck(name);
      await db.batch((batch) {
        for (var i = 0; i < cards; i++) {
          final id = '$name$i';
          batch.insert(
            db.cards,
            CardsCompanion.insert(
              id: id,
              deckId: deck.id.value,
              front: encodeContent([TextContent(id)]),
              back: encodeContent([TextContent(id)]),
              cardKey: id,
              source: 'manual',
              createdAt: homeNow,
              updatedAt: homeNow,
            ),
          );
          if (i.isOdd) continue;
          batch.insert(
            db.cardMemories,
            CardMemoriesCompanion.insert(
              cardId: id,
              model: 6,
              reviewCount: 1,
              stability: 3,
              difficulty: 5,
              lastReview: homeNow.subtract(const Duration(days: 3)),
              due: homeNow,
              updatedAt: homeNow,
            ),
          );
          batch.insert(
            db.reviews,
            ReviewsCompanion.insert(
              id: 'answer$id',
              cardId: id,
              rating: 'good',
              reviewedAt: homeNow.subtract(const Duration(days: 3)),
              durationMs: 3000,
              fuzzFactor: const Value(0),
              updatedAt: homeNow,
            ),
          );
        }
      });
    }
  });
  final storage = await openStudyStorage(tester);
  return (
    count,
    () async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            deckRepositoryProvider.overrideWithValue(repository),
            ...homeOverrides(db, storage: storage),
          ],
          child: MaterialApp(
            theme: lightTheme,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const HomeScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
    },
  );
}

/// Counted in rows and not in time, so the result is the same on every machine.
/// A read added on purpose raises its limit here.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets('starting the app reads at most 6 rows a card', (tester) async {
    final (count, start) = await _store(tester);
    await count.expectPerCard('starting', _all, 6, start);
    await _close(tester);
  });

  testWidgets('opening a note reads at most 4 rows for each of its own cards', (
    tester,
  ) async {
    final (count, start) = await _store(tester);
    await start();
    await _tap(tester, 'Notes');
    for (final MapEntry(key: name, value: cards) in _notes.entries) {
      await count.expectPerCard(
        'opening $name',
        cards,
        4,
        () => _tap(tester, name),
      );
      expect(find.byType(CardBackRow), findsWidgets);
      await _back(tester);
    }
    await _close(tester);
  });

  testWidgets('going back from a note reads at most 3 rows a card', (
    tester,
  ) async {
    final (count, start) = await _store(tester);
    await start();
    await _tap(tester, 'Notes');
    for (final name in _notes.keys) {
      await _tap(tester, name);
      await count.expectPerCard(
        'going back from $name',
        _all,
        3,
        () => _back(tester),
      );
      expect(find.byType(DeckScreen), findsNothing);
    }
    await _close(tester);
  });
}

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.tap(shownText(text).last);
  await tester.pumpAndSettle();
}

Future<void> _back(WidgetTester tester) async {
  Navigator.of(tester.element(find.byType(DeckScreen))).pop();
  await tester.pumpAndSettle();
}

/// Unmounts the app, so none of its reads or timers outlives the test.
Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}
