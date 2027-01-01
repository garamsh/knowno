import 'dart:async';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart' hide Card;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/database/database.dart';
import 'package:knowno/deck/deck.dart';
import 'package:knowno/design/theme.dart';
import 'package:knowno/home/home.dart';
import 'package:knowno/l10n/app_localizations.dart';
import 'package:knowno/sharing/sharing.dart';
import 'package:knowno/study/study.dart';

import '../home/home_data.dart';
import 'fakes.dart';
import '../settle_until.dart';
import '../study/study_storage.dart';
import '../word_breaks.dart';

/// The home screen over an in-memory database, with sharing through a
/// substituted server and network state, and study over the same database.
class SharingApp {
  SharingApp._(this.tester, this.db, this.decks, this.server, this.network)
    : _semantics = tester.ensureSemantics();

  final WidgetTester tester;
  final AppDatabase db;
  final DeckRepository decks;
  final FakeSharingServer server;
  final FakeReachability network;
  final SemanticsHandle _semantics;
  var _closed = false;

  /// Opens 홈 holding a deck for each of [myDecks], each with a card for
  /// each of its entries, front to back, showing the 노트 tab once there is
  /// one.
  static Future<SharingApp> open(
    WidgetTester tester, {
    FakeSharingServer? server,
    bool online = true,
    Map<String, Map<String, String>> myDecks = const {},
    ThemeMode themeMode = ThemeMode.light,
  }) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    var ids = 0;
    var tick = 0;
    final decks = DeckRepository(
      db,
      clock: () => DateTime.utc(2026, 10, 15).add(Duration(seconds: tick++)),
      newId: () => 'id${ids++}',
    );
    await tester.runAsync(() async {
      for (final MapEntry(key: name, value: cards) in myDecks.entries) {
        final deck = await decks.createDeck(name);
        for (final MapEntry(key: front, value: back) in cards.entries) {
          await decks.addCard(
            deck.id,
            front: [TextContent(front)],
            back: [TextContent(back)],
          );
        }
      }
    });
    final app = SharingApp._(
      tester,
      db,
      decks,
      server ?? FakeSharingServer(),
      FakeReachability(online),
    );
    // A test that fails before closing still unmounts.
    addTearDown(app.close);
    final sharing = SharingService(
      server: app.server,
      decks: decks,
      reachability: app.network,
      clock: () => DateTime.utc(2026, 10, 15, 12),
    );
    final storage = await openStudyStorage(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          deckRepositoryProvider.overrideWithValue(decks),
          sharingServiceProvider.overrideWithValue(sharing),
          ...homeOverrides(db, storage: storage),
        ],
        child: MaterialApp(
          theme: lightTheme,
          darkTheme: darkTheme,
          themeMode: themeMode,
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const HomeScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // 홈 reads the day with engine calls that take real time and frames; a
    // test writing before they end would wait on the read for good.
    if (myDecks.values.any((cards) => cards.isNotEmpty)) {
      await settleUntil(
        tester,
        'the day on 홈',
        () => find.byType(StreakDays).evaluate().isNotEmpty,
      );
    } else if (myDecks.isNotEmpty) {
      // With no card 홈 shows nothing of the read: a read behind it ends
      // once it has.
      await app._dayRead();
    }
    // The 노트 tab, where the user's decks are listed, once there is one.
    if (myDecks.isNotEmpty) {
      await app.tap(
        find.descendant(
          of: find.bySemanticsLabel('Tabs'),
          matching: find.text('Notes'),
        ),
      );
    }
    return app;
  }

  /// Waits for a read of the day still under way, which ends only as frames
  /// are pumped: a read of the study store queued behind it.
  Future<void> _dayRead() async {
    var read = false;
    unawaited(
      StudyRepository(
        db,
        newId: () => 'read',
      ).allStates().then((_) => read = true),
    );
    await settleUntil(tester, 'the day read', () => read);
  }

  Future<void> tap(Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> tapText(String text) => tap(shownText(text));

  /// Opens the browse screen from the 노트 tab's ⋯, or from the first-run
  /// home before the first deck.
  Future<void> browse() async {
    final menu = find.byTooltip('Notes menu');
    if (menu.evaluate().isNotEmpty) await tap(menu);
    await tester.ensureVisible(shownText('Browse public notes'));
    await tester.pumpAndSettle();
    await tapText('Browse public notes');
  }

  /// Opens the deck menu of the open screen, then the item [item].
  Future<void> deckMenu(String item) async {
    await tap(find.byTooltip('Note settings'));
    await tapText(item);
  }

  /// The cards of the user's deck named [name], as front, back and source.
  Future<List<(String, String, CardSource)>> cardsOf(String name) async =>
      (await tester.runAsync(() async {
        final deck = (await decks.watchDecks().first).singleWhere(
          (deck) => deck.name == name,
        );
        return [
          for (final card in await decks.listCards(deck.id))
            (plainText(card.front), plainText(card.back), card.source),
        ];
      }))!;

  /// Checks the tap target and contrast guidelines on what is shown.
  Future<void> meetsGuidelines() async {
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
  }

  /// Unmounts the app. Unmounting cancels drift's stream queries, whose
  /// cleanup timer must fire before the test body ends.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _dayRead();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    _semantics.dispose();
  }
}
