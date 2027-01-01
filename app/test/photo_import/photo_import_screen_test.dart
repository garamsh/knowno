import 'dart:async';
import 'dart:convert';
import 'dart:ui' show CheckedState, SemanticsAction;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart' hide Card;
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthClientOptions, SupabaseClient;
import 'package:knowno/database/database.dart';
import 'package:knowno/deck/deck.dart';
import 'package:knowno/design/app_button.dart';
import 'package:knowno/design/app_icon.dart';
import 'package:knowno/design/app_list_row.dart';
import 'package:knowno/design/app_sheet.dart';
import 'package:knowno/design/mascot.dart';
import 'package:knowno/design/raised_icon_button.dart';
import 'package:knowno/design/round_check.dart';
import 'package:knowno/design/theme.dart';
import 'package:knowno/l10n/app_localizations.dart';
import 'package:knowno/photo_import/photo_import.dart';
import 'package:knowno/photo_import/src/card_tile.dart' show CardTile;
import 'package:knowno/photo_import/src/extraction_client.dart'
    show parseExtraction;
import 'package:knowno/photo_import/src/gather_view.dart' show GatherView;
import 'package:knowno/photo_import/src/import_job.dart' show PhotoRead;
import 'package:knowno/photo_import/src/import_list_view.dart' show CardEditing;
import 'package:knowno/photo_import/src/photo_viewer.dart' show PhotoViewer;
import 'package:knowno/photo_import/src/reread_footer.dart' show RereadFooter;
import 'package:knowno/photo_import/src/source_photos_link.dart'
    show SourcePhotosLink;
import 'package:knowno/refinement/refinement.dart';
import 'package:knowno/sharing/sharing.dart';

import '../find_glyph.dart';
import '../app_fonts.dart';
import '../contrast.dart';
import '../home/home_data.dart';

import '../deck/whole_cards.dart';
import '../sharing/fakes.dart' show FakeReachability;
import 'fakes.dart';
import '../word_breaks.dart';

/// Photo import over decks "French" (holding [french]) and "Spanish", with a
/// substitute camera, library and extraction client, started from a button
/// as the home and deck screens start it.
class _Import {
  _Import._(
    this.tester,
    this.repository,
    this.french,
    this.spanish,
    this.preferences,
    this.store,
  );

  final WidgetTester tester;
  final _CountingDecks repository;
  final Deck french;
  final Deck spanish;
  final SharedPreferencesWithCache preferences;
  final photos = FakePhotoSource();
  final pdfs = FakePdfSource();
  final client = FakeExtractionClient();

  /// Refining, closed to the user until a test opens it.
  final refiner = FakeRefineClient()..standing = null;

  /// Where the job is kept, which a later [open] given it restores from, as
  /// the app's next open does.
  final MemoryImportJobStore store;

  /// The app's photo import jobs, as the composition site makes them.
  late final imports = PhotoImports(
    pdfs: pdfs,
    client: client,
    photos: photos,
    preferences: preferences,
    store: store,
    decks: repository,
    refiner: refiner,
    clock: () => DateTime.utc(2026, 12, 27),
    // Only a refined or edited card's 칸 take ids before they are saved.
    newId: () => refiner.calls.isEmpty && !_edits
        ? throw UnimplementedError('not called')
        : 'cell${_ids++}',
  );

  var _ids = 0;
  var _edits = false;

  /// Whether a plan higher than the user's is left to offer.
  final _higherPlan = ValueNotifier(true);

  /// Makes the user's plan the highest, which lets through [allowance].
  void buy(ExtractionAllowance allowance) {
    client.todayAllowance = allowance;
    _higherPlan.value = false;
  }

  /// Semantics, on for the import's life, so rows are found by what a
  /// screen reader hears.
  late final SemanticsHandle _semantics = tester.ensureSemantics();

  /// Where the last photos were taken from, which a retake takes them from too.
  PhotoOrigin origin = PhotoOrigin.camera;

  /// What photo import resolved to, once it has.
  Object? popped = _notPopped;
  static const _notPopped = Object();

  static Future<_Import> open(
    WidgetTester tester, {
    DeckId? Function(_Import import)? deck,
    Map<String, String> french = const {},
    ThemeMode themeMode = ThemeMode.light,
    Locale locale = const Locale('en'),
    bool disableAnimations = false,
    bool refuseWrites = false,
    MemoryImportJobStore? restoring,
    void Function(_Import import)? before,
    Future<void> Function(BuildContext context)? limitOffer,
    Future<int?> Function()? offeredPdf,
    ReportMadeCards? report,
    CardEditing? editing,
    RefineAllowance? standing,
  }) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    var ids = 0;
    var tick = 0;
    final repository = _CountingDecks(
      db,
      clock: () => DateTime.utc(2026, 10, 15).add(Duration(seconds: tick++)),
      newId: () => 'id${ids++}',
    );
    final (frenchDeck, spanishDeck) = (await tester.runAsync(() async {
      final frenchDeck = await repository.createDeck('French');
      final spanishDeck = await repository.createDeck('Spanish');
      for (final MapEntry(key: front, value: back) in french.entries) {
        await repository.addCard(
          frenchDeck.id,
          front: [TextContent(front)],
          back: [TextContent(back)],
        );
      }
      return (frenchDeck, spanishDeck);
    }))!;
    // As wide as a phone, and tall enough to draw a short list whole.
    tester.view
      ..physicalSize = const Size(420, 1400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final preferences = await openPreferences(tester, const {}, refuseWrites);
    final import = _Import._(
      tester,
      repository,
      frenchDeck,
      spanishDeck,
      preferences,
      restoring ?? MemoryImportJobStore(),
    );
    import._edits = editing != null;
    import._semantics;
    if (standing != null) import.refiner.standing = standing;
    await import.imports.openFor(testUser);
    before?.call(import);
    // As the note's page reads it before the add sheet opens.
    await import.imports.readAllowance();
    final target = deck == null ? frenchDeck.id : deck(import);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          deckRepositoryProvider.overrideWithValue(repository),
          photoLimitOfferProvider.overrideWith((ref) {
            import._higherPlan.addListener(ref.invalidateSelf);
            ref.onDispose(
              () => import._higherPlan.removeListener(ref.invalidateSelf),
            );
            return import._higherPlan.value ? limitOffer : null;
          }),
          offeredPdfProvider.overrideWithValue(offeredPdf ?? () async => 20),
          cardReportProvider.overrideWithValue(report),
          cardEditingProvider.overrideWithValue(editing),
        ],
        child: MaterialApp(
          theme: lightTheme,
          darkTheme: darkTheme,
          themeMode: themeMode,
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(disableAnimations: disableAnimations),
            child: child!,
          ),
          home: Builder(
            builder: (context) => Scaffold(
              body: Column(
                children: [
                  for (final (label, start) in [
                    ('open', importFromPhoto),
                    ('open a PDF', importFromPdf),
                  ])
                    TextButton(
                      onPressed: () async {
                        import.popped = await start(
                          context,
                          imports: import.imports,
                          deck: target,
                        );
                      },
                      child: Text(label),
                    ),
                ],
              ),
              bottomNavigationBar: PhotoImportBar(
                imports: import.imports,
                onOpen: () async {
                  import.popped = await openPhotoImport(
                    context,
                    import.imports,
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
    return import;
  }

  bool get hasPopped => !identical(popped, _notPopped);

  /// Starts the import with [count] photos picked from the album, each read
  /// in its turn, and pumps frames, as [shoot] does.
  Future<void> pickSeveral(int count) async {
    photos.libraryPhotos = [
      for (var i = 0; i < count; i++) Future.value(testPhoto),
    ];
    await _from(PhotoOrigin.album);
  }

  /// Pumps a few frames, for what the reads change.
  Future<void> frames() async {
    for (var frame = 0; frame < 5; frame++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  /// Answers the open call reading the photo numbered [index] from 0 in the
  /// order the calls started, with one word, and a [cursor] to read on from
  /// when given, and pumps.
  Future<void> answerCall(
    int index,
    Map<String, String> cards, {
    String? cursor,
  }) async {
    calls(index).nextCursor = cursor;
    calls(index).answer.complete([
      for (final MapEntry(key: front, value: meaning) in cards.entries)
        word(front: front, meaning: meaning),
    ]);
    await frames();
  }

  PendingExtraction calls(int index) => client.calls[index];

  Future<void> tap(Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  /// Starts the import with a photo taken by the camera; the extraction then
  /// waits for [client]'s answer, so this pumps frames rather than settling
  /// the progress bar.
  Future<void> shoot() => _from(PhotoOrigin.camera);

  /// Starts the import with a photo picked from the album, as [shoot] does.
  Future<void> pick() => _from(PhotoOrigin.album);

  /// Starts the import with a photo by [origin] whose taking fails or is
  /// cancelled, and settles.
  Future<void> start(PhotoOrigin origin) async {
    this.origin = origin;
    await tap(_shown('open'));
    await tap(_shown(_sourceLabel));
  }

  /// What the sheet of sources calls [origin].
  String get _sourceLabel {
    final l10n = AppLocalizations.of(
      tester.element(find.byType(Scaffold).last),
    );
    return switch (origin) {
      PhotoOrigin.camera => l10n.photoCamera,
      PhotoOrigin.album => l10n.photoAlbum,
    };
  }

  /// Gathers [count] photos picked from the album, and makes no cards yet.
  Future<void> gather(int count) async {
    photos.libraryPhotos = [
      for (var i = 0; i < count; i++) Future.value(photoOfWidth(8 + i)),
    ];
    await start(PhotoOrigin.album);
  }

  /// Picks [files], one after another as the user is asked for another, and
  /// opens the first that can be on its pages.
  Future<void> openPdf(List<FakePdf> files) async {
    pdfs.picks.addAll(files);
    await tap(_shown('open a PDF'));
  }

  /// Chooses the page numbered [page], or no longer.
  Future<void> page(int page) => tap(find.bySemanticsLabel('Page $page'));

  /// Asks for the cards of the photos gathered, and pumps frames, as [shoot]
  /// does.
  Future<void> make() => _pumpPast(
    find.descendant(
      of: find.byType(GatherView),
      matching: find.byWidgetPredicate(
        (widget) => widget is AppButton && widget.size == AppButtonSize.cta,
      ),
    ),
  );

  Future<void> _from(PhotoOrigin origin) async {
    await start(origin);
    await make();
  }

  /// Taps the retake, named [label], from the list's ⋯ where it waits there,
  /// confirms discarding the list's cards where it asks, takes the next photo
  /// from [origin] and asks for its cards, as [shoot] does.
  Future<void> retake([String label = 'Choose another photo']) async {
    if (find.byTooltip('Photo actions').evaluate().isNotEmpty) {
      await openActions();
    }
    await _pumpPast(_shown(label));
    if (_shown('Discard').evaluate().isNotEmpty) {
      await _pumpPast(_shown('Discard'));
    }
    if (label != _sourceLabel) await _pumpPast(_shown(_sourceLabel));
    if (find.byType(GatherView).evaluate().isNotEmpty) await make();
  }

  /// Opens the ⋯ menu in the list's top bar, which holds the retake.
  Future<void> openActions() => tap(find.byTooltip('Photo actions'));

  /// Lets every write [store] holds land, the newest first each time, so
  /// writes under way at once would land oldest last.
  Future<void> releaseWritesNewestFirst() async {
    while (store.heldWrites.isNotEmpty) {
      store.heldWrites.removeLast().release.complete();
      await tester.pump();
    }
  }

  /// Opens the job again by the bar over the tab bar.
  Future<void> reopen() async {
    popped = _notPopped;
    await tester.tap(find.byType(PhotoImportBar));
    await frames();
  }

  /// What the bar over the tab bar reads; null while it draws nothing.
  String? get bar => switch ([
    for (final text in tester.widgetList<Text>(
      find.descendant(
        of: find.byType(PhotoImportBar),
        matching: find.byType(Text),
      ),
    ))
      text.data,
  ]) {
    [] => null,
    [final label] => label,
    final labels => throw StateError('The bar reads $labels.'),
  };

  /// Presses the system back, as Android's back button does.
  Future<void> back() async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  /// Edits the front of the row reading [front] to [to] in its edit sheet.
  Future<void> editFront(String front, String to) async {
    await tap(_shown(front));
    await tester.enterText(find.byType(TextField).first, to);
    await tap(_shown('Done'));
  }

  Future<void> _pumpPast(Finder finder) async {
    await tester.tap(finder);
    for (var frame = 0; frame < 5; frame++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  /// Takes a photo and answers its extraction with vocabulary cards of one
  /// sense, front → meaning.
  Future<void> extract(Map<String, String> cards) async {
    await shoot();
    client.answer(cards);
    await tester.pumpAndSettle();
  }

  /// Takes a photo and answers its extraction with [cards].
  Future<void> extractCards(List<CandidateCard> cards) async {
    await shoot();
    client.answerCards(cards);
    await tester.pumpAndSettle();
  }

  /// Takes a photo that gives [cards], which refining is open for.
  Future<void> refinable(Map<String, String> cards) async {
    refiner.standing = (open: true, notes: false, setLimit: 10, used: 0);
    await shoot();
    client.calls.single.setId = 'set';
    client.answer(cards);
    await tester.pumpAndSettle();
  }

  /// The list row showing [text], which a drag moves.
  Finder row(String text) =>
      find.ancestor(of: _shown(text), matching: find.byType(Dismissible)).first;

  /// Drags the row showing [text] by [dx], left when negative.
  Future<void> swipe(String text, double dx) async {
    await tester.drag(row(text), Offset(dx, 0));
    await tester.pumpAndSettle();
  }

  /// The button of the row whose front reads [front] that puts it back, there
  /// while the row is left out.
  Finder _putBack(String front) => find.bySemanticsLabel('Include $front');

  Future<void> leaveOut(String front) => swipe(front, -600);

  Future<void> putBack(String front) => tap(_putBack(front));

  /// Whether the row whose front reads [front] is included.
  bool included(String front) {
    expect(_shown(front), findsOneWidget);
    return _putBack(front).evaluate().isEmpty;
  }

  /// Opens the ⋯ menu on the form of the section named [title] there.
  Future<void> menu(String title) async {
    await openActions();
    await pickItem(title);
  }

  /// Whether the form of the section named [title] has [choice] checked.
  Future<bool> formHas(String title, String choice) async {
    await menu(title);
    final checked = tester
        .getSemantics(widgetWithShownText(MenuItemButton, choice))
        .flagsCollection
        .isChecked;
    await tester.tapAt(Offset.zero);
    await tester.pumpAndSettle();
    return checked == CheckedState.isTrue;
  }

  /// Picks the menu item reading [label].
  Future<void> pickItem(String label) =>
      tap(widgetWithShownText(MenuItemButton, label));

  /// Each card of [deck], as front → back with back lines joined by " / ".
  Future<List<(String, String, CardSource)>> cards(Deck deck) async => [
    for (final card in (await tester.runAsync(
      () => repository.listCards(deck.id),
    ))!)
      (
        plainText(card.front),
        plainText(card.back).replaceAll('\n', ' / '),
        card.source,
      ),
  ];

  Future<List<String>> deckNames() async => [
    for (final deck in (await tester.runAsync(
      () => repository.watchDecks().first,
    ))!)
      deck.name,
  ];

  /// The stored deck named [name].
  Future<Deck> deck(String name) async =>
      (await tester.runAsync(() => repository.watchDecks().first))!
          .singleWhere((deck) => deck.name == name);

  Future<void> close() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    _semantics.dispose();
  }
}

/// The decks, counting each [addCards], so a test sees one write per save.
class _CountingDecks extends UnreadableDecks {
  _CountingDecks(super.db, {required super.clock, required super.newId});

  int addCalls = 0;

  /// Holds each [addCards] until the test completes it; null holds none.
  Completer<void>? hold;

  /// Thrown by [addCards] in place of saving, when set.
  Error? unforeseen;

  @override
  Future<CardsAdded> addCards(
    AddTarget target,
    List<IncomingCard> cards, {
    AddSource source = const FromPhoto(),
  }) async {
    addCalls++;
    await hold?.future;
    if (unforeseen case final unforeseen?) throw unforeseen;
    return super.addCards(target, cards, source: source);
  }
}

/// What is said of a photo the device could not keep.
const _notKept =
    "Couldn't keep this photo on the device. Check the free space and choose it again.";

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('the job', () {
    testWidgets(
      'the bar reads the photos read of all while they are read, then the cards to review, opens the list, and goes once the job is discarded',
      (tester) async {
        final import = await _Import.open(tester);
        expect(import.bar, isNull, reason: 'no job, no bar');
        await import.pickSeveral(3);
        await import.back();

        expect(import.bar, 'Reading photos 0/3');
        // Its words lead, and its one icon is the chevron at its end.
        final icons = find.descendant(
          of: find.byType(PhotoImportBar),
          matching: find.byType(AppIcon),
        );
        expect(icons, findsOneWidget);
        expect(tester.widget<AppIcon>(icons).glyph, AppGlyph.chevronRight);
        await import.answerCall(0, {'chat': 'cat'});
        expect(import.bar, 'Reading photos 1/3');
        await import.answerCall(1, {'chien': 'dog'});
        await import.answerCall(2, {'oiseau': 'bird', 'cheval': 'horse'});
        expect(import.bar, 'Review 4 cards');

        await import.reopen();
        expect(_made, findsOneWidget);
        await import.tap(find.byTooltip('Close'));
        await import.tap(_shown('Discard'));
        expect(import.bar, isNull);
        await import.close();
      },
    );

    testWidgets(
      'once every photo failed, the bar says how many did, against one still reading',
      (tester) async {
        final import = await _Import.open(tester);
        await import.pickSeveral(2);
        await import.back();
        import.calls(0).answer.completeError(const ModelFailed());
        await import.frames();
        // Control: a photo still reading keeps the count.
        expect(import.bar, 'Reading photos 0/2');
        import.calls(1).answer.completeError(const ModelFailed());
        await import.frames();
        expect(import.bar, "Couldn't read 2 photos");
        await import.close();
      },
    );

    testWidgets(
      'starting an import while one reads opens the one reading and takes no photo',
      (tester) async {
        final import = await _Import.open(tester);
        await import.pickSeveral(2);
        await import.back();
        expect(import.photos.libraryCalls, 1);

        await import.tester.tap(_shown('open'));
        await import.frames();
        expect(_shown('Choose from album'), findsNothing);
        expect(find.bySemanticsLabel('Read 0 of 2 photos'), findsOneWidget);
        expect(import.photos.libraryCalls, 1);
        expect(import.client.calls, hasLength(2));
        await import.close();
      },
    );

    testWidgets(
      'a job a closed app left keeps its read cards, offers to resume its unread photos, and sends none read before again',
      (tester) async {
        final first = await _Import.open(tester);
        await first.pickSeveral(3);
        await first.answerCall(0, {'chat': 'cat'});
        expect(first.client.calls, hasLength(3));
        await first.close();

        final next = await _Import.open(tester, restoring: first.store);
        expect(next.imports.job?.photos, hasLength(3), reason: 'restored');
        expect(next.bar, 'Resume reading 2 photos');
        expect(next.client.calls, isEmpty, reason: 'nothing read until asked');

        await next.reopen();
        expect(_shown('Resume reading 2 photos?'), findsOneWidget);
        await next.tap(_shown('Resume'));
        expect(next.client.calls, hasLength(2), reason: 'the unread alone');
        expect(find.bySemanticsLabel('Read 0 of 2 photos'), findsOneWidget);
        await next.answerCall(0, {'chien': 'dog'});
        await next.answerCall(1, {'oiseau': 'bird'});
        await tester.pumpAndSettle();
        expect(_made, findsOneWidget);
        expect(_shown('chat'), findsOneWidget, reason: 'read before the close');
        expect(next.client.calls, hasLength(2), reason: 'nothing resent');
        await next.close();
      },
    );

    testWidgets(
      'a page left unread goes on through two cursors with the same photo, reading all the while, its cards appended without repeats and the photo counted once',
      (tester) async {
        final import = await _Import.open(tester);
        import.photos.libraryPhotos = [
          for (final width in [10, 20]) Future.value(photoOfWidth(width)),
        ];
        await import.pick();
        await import.answerCall(1, {'oiseau': 'bird'});

        await import.answerCall(0, {'chat': 'cat'}, cursor: 'first');
        expect(import.client.calls, hasLength(3), reason: 'no user action');
        expect(import.calls(2).cursor, 'first');
        expect(import.calls(2).photo.bytes, import.calls(0).photo.bytes);
        expect(find.bySemanticsLabel('Photo 1, Reading'), findsOne);

        await import.answerCall(2, {
          'Chat ': 'cat again',
          'chien': 'dog',
        }, cursor: 'second');
        expect(import.calls(3).cursor, 'second');
        expect(find.bySemanticsLabel('Photo 1, Reading'), findsOne);
        expect(find.bySemanticsLabel('Read 1 of 2 photos'), findsOneWidget);

        await import.answerCall(3, {});
        await tester.pumpAndSettle();
        expect(_made, findsOneWidget);
        expect(import.client.calls, hasLength(4), reason: 'none after the end');
        expect(
          switch (import.imports.job?.photos.first.state) {
            PhotoRead(:final cards) => [for (final card in cards) card.answer],
            final state => state,
          },
          ['cat', 'dog'],
          reason: 'the repeated front left out',
        );
        expect(
          [
            for (final call in import.client.calls)
              if (call.photo.width == 10 && call.cursor == null) call,
          ],
          hasLength(1),
          reason: 'the first photo counted once',
        );
        expect(import.client.usages, 2, reason: 'one usage a photo');
        await import.close();
      },
    );

    testWidgets(
      'a page whose reading on fails ends with the cards read, which says it was cut, and is not counted again',
      (tester) async {
        final import = await _Import.open(tester);
        await import.shoot();
        await import.answerCall(0, {
          'chat': 'cat',
          'chien': 'dog',
        }, cursor: 'stale');
        import
            .calls(1)
            .answer
            .completeError(const ServiceFailed('HTTP 410 cursor_expired'));
        await tester.pumpAndSettle();
        expect(_shown('chat'), findsOneWidget);
        expect(_shown('chien'), findsOneWidget);
        expect(
          _shown('There was a lot here, so only some cards were made'),
          findsOneWidget,
        );
        expect(_shown("Couldn't read this photo"), findsNothing);
        expect(import.imports.job!.failures, isEmpty);
        expect(import.client.calls, hasLength(2));
        expect(import.client.usages, 1);

        await import.tap(find.byTooltip('Close'));
        expect(_shown('Discard the cards found?'), findsOneWidget);
        await import.close();
      },
    );

    testWidgets(
      'a closed app resumes a page left unread from its cursor, keeping the cards read so far and counting the photo no more',
      (tester) async {
        final first = await _Import.open(tester);
        await first.pickSeveral(2);
        await first.answerCall(1, {'oiseau': 'bird'});
        await first.answerCall(0, {'chat': 'cat'}, cursor: 'kept');
        expect(first.client.calls, hasLength(3), reason: 'reading on');
        await first.close();

        final next = await _Import.open(tester, restoring: first.store);
        await next.reopen();
        await next.tap(_shown('Resume'));
        expect(next.client.calls, hasLength(1));
        expect(next.calls(0).cursor, 'kept');
        await next.answerCall(0, {'chien': 'dog'});
        await tester.pumpAndSettle();
        expect(_made, findsOneWidget);
        expect(_shown('chat'), findsOneWidget, reason: 'read before the close');
        expect(next.imports.job?.list?.cardCount, 3);
        expect(next.client.usages, 0, reason: 'not counted again');
        await next.close();
      },
    );

    testWidgets(
      'discarding a job a closed app left forgets it and its photos and reads nothing',
      (tester) async {
        final first = await _Import.open(tester);
        await first.pickSeveral(2);
        await first.close();
        expect(first.store.photos, hasLength(2), reason: 'kept on the device');

        final next = await _Import.open(tester, restoring: first.store);
        await next.reopen();
        await next.tap(_shown('Discard'));
        expect(next.imports.job, isNull);
        expect(next.store.state, isNull);
        expect(next.store.photos, isEmpty);
        expect(next.bar, isNull);
        expect(next.client.calls, isEmpty);
        await next.close();
      },
    );

    testWidgets(
      'a list a closed app left waits in the bar, and opening it reads nothing',
      (tester) async {
        final first = await _Import.open(tester);
        await first.pickSeveral(2);
        await first.answerCall(0, {'chat': 'cat'});
        await first.answerCall(1, {'chien': 'dog'});
        await first.close();

        final next = await _Import.open(tester, restoring: first.store);
        expect(next.bar, 'Review 2 cards');
        await next.reopen();
        expect(_shown('Resume'), findsNothing, reason: 'nothing to resume');
        expect(_made, findsOneWidget);
        expect(next.client.calls, isEmpty);
        await next.close();
      },
    );

    testWidgets(
      'a list left in a closed app keeps its edits and checks, and discarding the photos still to read keeps the list and reads none',
      (tester) async {
        final first = await _Import.open(tester);
        await first.extract({'chat': 'cat', 'chien': 'dog'});
        await first.editFront('chat', 'le chat');
        await first.leaveOut('chien');
        await first.imports.job!.add([() async => testPhoto]);
        await first.frames();
        await first.close();

        final next = await _Import.open(tester, restoring: first.store);
        await next.reopen();
        expect(_shown('Resume'), findsOneWidget, reason: 'one is unread');
        await next.tap(_shown('Discard'));
        expect(_shown('le chat'), findsOneWidget);
        expect(next.included('le chat'), isTrue);
        expect(next.included('chien'), isFalse);
        expect(next.client.calls, isEmpty);
        await next.close();
      },
    );

    testWidgets(
      'the state kept is the latest whatever order the writes finish in, so a resume sends no photo read before',
      (tester) async {
        final first = await _Import.open(
          tester,
          before: (import) => import.store.holdWrites = true,
        );
        await first.pickSeveral(3);
        await first.answerCall(0, {'chat': 'cat'});
        await first.answerCall(1, {'chien': 'dog'});
        await first.answerCall(2, {'oiseau': 'bird'});
        expect(first.store.heldWrites, isNotEmpty, reason: 'writes held');
        await first.releaseWritesNewestFirst();
        expect(first.store.heldWrites, isEmpty);
        await first.close();

        first.store.holdWrites = false;
        final next = await _Import.open(tester, restoring: first.store);
        expect(next.bar, 'Review 3 cards');
        await next.reopen();
        expect(_made, findsOneWidget);
        expect(next.client.calls, isEmpty, reason: 'nothing resent');
        await next.close();
      },
    );

    testWidgets(
      'a job discarded while its state is being written leaves nothing kept',
      (tester) async {
        final import = await _Import.open(
          tester,
          before: (import) => import.store.holdWrites = true,
        );
        await import.pickSeveral(2);
        await import.answerCall(0, {'chat': 'cat'});
        await import.answerCall(1, {'chien': 'dog'});
        await tester.pumpAndSettle();
        expect(import.store.heldWrites, isNotEmpty, reason: 'a write held');

        await import.tap(find.byTooltip('Close'));
        await import.tap(_shown('Discard'));
        await import.releaseWritesNewestFirst();
        await tester.pumpAndSettle();
        expect(import.hasPopped, isTrue);
        expect(import.imports.job, isNull);
        expect(import.store.state, isNull);
        await import.close();
      },
    );

    testWidgets(
      'a photo the device cannot keep fails alone, offering only to remove it once the others are read, and the others go on',
      (tester) async {
        final import = await _Import.open(
          tester,
          before: (import) => import.store.refusePutsFrom = 1,
        );
        await import.pickSeveral(2);

        expect(import.client.calls, hasLength(1), reason: 'the first kept');
        expect(find.bySemanticsLabel('Photo 2, Not read'), findsOneWidget);
        await import.answerCall(0, {'chat': 'cat'});
        await tester.pumpAndSettle();
        expect(_shown(_notKept), findsOneWidget);
        expect(_shown('Try again'), findsNothing);
        await import.tap(_shown('Remove'));
        expect(_shown(_notKept), findsNothing);
        expect(_made, findsOneWidget);
        await import.close();
      },
    );

    testWidgets(
      'a photo whose kept file is gone fails alone, offering only to remove it once the others are read',
      (tester) async {
        final import = await _Import.open(
          tester,
          before: (import) => import.store.goneFrom = 1,
        );
        await import.pickSeveral(2);

        expect(import.client.calls, hasLength(1), reason: 'the first read');
        expect(find.bySemanticsLabel('Photo 2, Not read'), findsOneWidget);
        await import.answerCall(0, {'chat': 'cat'});
        await tester.pumpAndSettle();
        expect(_shown(_notKept), findsOneWidget);
        expect(_shown('Try again'), findsNothing);
        await import.tap(_shown('Remove'));
        expect(_shown(_notKept), findsNothing);
        expect(_made, findsOneWidget);
        await import.close();
      },
    );

    testWidgets(
      'more photos are added to a list until it holds 50, and then none',
      (tester) async {
        final import = await _Import.open(
          tester,
          before: (import) =>
              import.client.todayAllowance = const ExtractionAllowance(
                limit: null,
                period: LimitPeriod.day,
                used: 0,
                photosAtOnce: 50,
              ),
        );

        /// Scrolls the list to its end, where "Add more photos" is drawn
        /// when it is offered.
        Future<void> toEnd() async {
          final list = tester.state<ScrollableState>(
            find
                .descendant(
                  of: find.byType(ListView),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          while (list.position.pixels < list.position.maxScrollExtent) {
            list.position.jumpTo(list.position.maxScrollExtent);
            await tester.pump();
          }
        }

        await import.pickSeveral(49);
        for (var i = 0; i < 49; i++) {
          await import.answerCall(i, {'w$i': 'm$i'});
        }
        await tester.pumpAndSettle();
        expect(_made, findsOneWidget);
        await toEnd();
        expect(_shown('Add more photos'), findsOneWidget, reason: 'under 50');

        import.photos.libraryPhotos = [Future.value(testPhoto)];
        await import.tap(_shown('Add more photos'));
        expect(find.byType(AppListRow), findsNWidgets(2));
        await tester.tap(_shown('Choose from album'));
        await import.frames();
        expect(import.photos.libraryLimits, [50, 1]);
        await import.answerCall(49, {'w49': 'm49'});
        await tester.pumpAndSettle();
        expect(import.imports.job?.photos, hasLength(50));
        expect(import.imports.job?.list?.cardCount, 50);
        await toEnd();
        expect(_shown('w49'), findsOneWidget, reason: 'at the end');
        expect(_shown('Add more photos'), findsNothing);
        await import.close();
      },
    );
  });

  group('several photos', () {
    testWidgets(
      'up to 10 photos are picked from the album and read at most 3 at a time, in the order picked',
      (tester) async {
        final import = await _Import.open(tester);
        await import.pickSeveral(4);

        expect(import.photos.libraryLimits, [10]);
        expect(import.client.calls, hasLength(3), reason: 'three read at once');
        await import.answerCall(0, {'chat': 'cat'});
        expect(import.client.calls, hasLength(4), reason: 'the fourth starts');
        await import.answerCall(1, {'chien': 'dog'});
        await import.answerCall(2, {'oiseau': 'bird'});
        await import.answerCall(3, {'cheval': 'horse'});
        await tester.pumpAndSettle();
        expect(_made, findsOneWidget);
        await import.close();
      },
    );

    testWidgets(
      'each photo shows its state, and the heading is read as the photo being read of all',
      (tester) async {
        final import = await _Import.open(tester);
        await import.pickSeveral(4);

        expect(find.bySemanticsLabel('Read 0 of 4 photos'), findsOneWidget);
        expect(find.bySemanticsLabel('Photo 1, Reading'), findsOne);
        expect(find.bySemanticsLabel('Photo 4, Waiting'), findsOne);
        await import.answerCall(0, {'chat': 'cat'});
        expect(find.bySemanticsLabel('Photo 1, 1 card'), findsOne);
        expect(find.bySemanticsLabel('Photo 4, Reading'), findsOne);
        expect(find.bySemanticsLabel('Read 1 of 4 photos'), findsOneWidget);
        // A photo read is not the green that means 안다 alone (#454).
        final read = tester.widget<AppIcon>(findGlyph(AppGlyph.check));
        expect(read.color, isNot(AppColors.light.know));
        await import.close();
      },
    );

    testWidgets(
      'with a failure among photos still reading, the heading and the bar count the same photos read',
      (tester) async {
        final import = await _Import.open(tester);
        await import.pickSeveral(3);
        double? bar() => tester
            .widget<LinearProgressIndicator>(
              find.byType(LinearProgressIndicator),
            )
            .value;

        // The thinking mascot reads along.
        expect(
          tester.widget<Mascot>(find.byType(Mascot)).expression,
          MascotExpression.thinking,
        );

        import.calls(0).answer.completeError(const ModelFailed());
        await import.frames();
        expect(find.bySemanticsLabel('Read 0 of 3 photos'), findsOneWidget);
        expect(bar(), 0);
        expect(find.bySemanticsLabel('Photo 1, Not read'), findsOneWidget);

        await import.answerCall(1, {'chien': 'dog'});
        expect(find.bySemanticsLabel('Read 1 of 3 photos'), findsOneWidget);
        expect(bar(), closeTo(1 / 3, 1e-9));

        await import.answerCall(2, {'oiseau': 'bird'});
        expect(_shown('No cards from photos: 1'), findsOneWidget);
        expect(find.byType(LinearProgressIndicator), findsNothing);
        await import.close();
      },
    );

    testWidgets(
      'photos not answered in time do not say that they cost nothing',
      (tester) async {
        final import = await _Import.open(tester);
        await import.pickSeveral(3);
        import.calls(0).answer.completeError(const NoAnswerInTime());
        await import.frames();
        import.calls(1).answer.completeError(const ModelFailed());
        await import.answerCall(2, {'oiseau': 'bird'});
        expect(_shown('No cards from photos: 1, 2'), findsOneWidget);
        expect(_shown('Try again'), findsOneWidget);
        expect(_shownContaining("It didn't use up a photo"), findsNothing);
        await import.close();
      },
    );

    testWidgets(
      'one photo that fails waits for a retry while the others go on, and a retry reads it again',
      (tester) async {
        final import = await _Import.open(tester);
        await import.pickSeveral(3);
        import.calls(0).answer.completeError(const ModelFailed());
        await import.frames();
        expect(import.client.calls, hasLength(3), reason: 'the rest go on');
        await import.answerCall(1, {'chien': 'dog'});
        await import.answerCall(2, {'oiseau': 'bird'});
        expect(_shown('No cards from photos: 1'), findsOneWidget);
        expect(_shown("It didn't use up a photo"), findsOneWidget);

        await tester.tap(_shown('Try again'));
        await import.frames();
        expect(import.client.calls, hasLength(4));
        await import.answerCall(3, {'chat': 'cat'});
        await tester.pumpAndSettle();
        expect(_made, findsOneWidget);
        expect(find.bySemanticsLabel(RegExp('^Photo 1, ')), findsOne);
        await import.close();
      },
    );

    testWidgets(
      '"Try again" sends again the two photos that failed, in order, and not the one read',
      (tester) async {
        final import = await _Import.open(tester);
        import.photos.libraryPhotos = [
          for (final width in [10, 20, 30]) Future.value(photoOfWidth(width)),
        ];
        await import.pick();
        expect(
          [for (final call in import.client.calls) call.photo.width],
          [10, 20, 30],
          reason: 'each photo told apart by its width',
        );
        expect(_shown('Try again'), findsNothing, reason: 'none failed');

        import.calls(0).answer.completeError(const ModelFailed());
        await import.answerCall(1, {'chien': 'dog'});
        import
            .calls(2)
            .answer
            .completeError(ExtractionOffline(Exception('down')));
        await import.frames();
        expect(_shown('No cards from photos: 1, 3'), findsOneWidget);

        await import.tap(_shown('Try again'));
        expect(
          [for (final call in import.client.calls.skip(3)) call.photo.width],
          [10, 30],
        );
        expect(_shown('Try again'), findsNothing);
        await import.answerCall(3, {'chat': 'cat'});
        await import.answerCall(4, {'oiseau': 'bird'});
        await tester.pumpAndSettle();
        expect(_made, findsOneWidget);
        expect(import.client.calls, hasLength(5), reason: 'none sent again');
        expect(import.imports.job?.list?.cardCount, 3);
        await import.close();
      },
    );

    testWidgets(
      '"Try again" leaves a failure no retry can help, and is not offered for it alone',
      (tester) async {
        final import = await _Import.open(tester);
        import.photos.libraryPhotos = [
          for (final width in [10, 20, 30]) Future.value(photoOfWidth(width)),
        ];
        await import.pick();
        import.calls(0).answer.completeError(const NoCardsFound());
        import.calls(1).answer.completeError(const ModelFailed());
        await import.answerCall(2, {'oiseau': 'bird'});
        expect(_shown('No cards from photos: 1, 2'), findsOneWidget);

        await import.tap(_shown('Try again'));
        expect(
          [for (final call in import.client.calls.skip(3)) call.photo.width],
          [20],
          reason: 'the 502 alone',
        );
        import.calls(3).answer.completeError(const ModelFailed());
        await import.frames();
        expect(_shown('Try again'), findsOneWidget);

        await import.tap(_shown('Try again'));
        await import.answerCall(4, {'chien': 'dog'});
        await tester.pumpAndSettle();
        // By its place among those picked, and so are the groups of the rest.
        expect(_shown('No cards from photos: 1'), findsOneWidget);
        expect(_shown('Photo 2'), findsOneWidget);
        expect(_shown('Photo 3'), findsOneWidget);
        expect(_shownContaining('No cards found'), findsOneWidget);
        expect(_shown('Try again'), findsNothing);
        expect(_shown('Remove'), findsOneWidget);
        await import.close();
      },
    );

    testWidgets(
      'a photo that fails can be left out, and the others make the list',
      (tester) async {
        final import = await _Import.open(tester);
        await import.pickSeveral(2);
        import.calls(0).answer.completeError(const ModelFailed());
        await import.frames();
        await import.answerCall(1, {'chien': 'dog'});

        await tester.tap(_shown('Remove'));
        await tester.pumpAndSettle();
        expect(_made, findsOneWidget);
        expect(_shown('chien'), findsOneWidget);
        await import.close();
      },
    );

    testWidgets(
      'the cards read show while others are read, and "Stop" sends no more but takes the cards of those sent',
      (tester) async {
        final import = await _Import.open(tester);
        await import.pickSeveral(5);
        await import.answerCall(0, {'chien': 'dog'});
        await import._pumpPast(_shown('See 1 card now'));
        expect(_shown('1 card so far'), findsOneWidget);
        expect(_shown('chien'), findsOneWidget);
        expect(_shown('Read 1 of 5 photos'), findsOneWidget);
        expect(_made, findsNothing);

        await import._pumpPast(_shown('Stop'));
        expect(_shown('Read 1 of 4 photos'), findsOneWidget);
        expect(_shown('Stop'), findsNothing, reason: 'nothing left to stop');
        await import.answerCall(1, {'chat': 'cat'});
        await import.answerCall(2, {'oiseau': 'bird'});
        await import.answerCall(3, {'lion': 'lion'});
        await tester.pumpAndSettle();

        expect(_shown('Made 4 cards'), findsOneWidget);
        expect(_shown('lion').first, findsOneWidget);
        expect(import.client.calls, hasLength(4), reason: 'the fifth not sent');
        expect(import.client.calls.any((call) => call.cancelled), isFalse);
        await import.close();
      },
    );

    for (final (scale, beside) in [
      (1.0, true),
      (1.5, true),
      (2.0, false),
      (3.12, false),
    ]) {
      testWidgets(
        'at text scale $scale every card stands ${beside ? 'beside one line at one place' : 'stacked, with no line'}, and no text is cut',
        (tester) async {
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          final import = await _Import.open(tester);
          tester.view.physicalSize = const Size(390, 6000);
          await import.extractCards(const [
            CandidateCard(front: 'vague', answer: '모호한', topic: 'Page'),
            CandidateCard(
              front: '명반응과 캘빈 회로는 각각 엽록체의 어느 부분에서 일어나나요?',
              answer: '스트로마',
              topic: 'Page',
            ),
            CandidateCard(
              front: 'cell',
              answer: '1. 해당 과정\n2. TCA 회로\n3. 산화적 인산화와 전자 전달계를 지나는 과정',
              topic: 'Page',
            ),
            CandidateCard(
              front: 'https://example.com/a/very/long/address/without/a/space',
              answer: 'CH3CH2CH2CH2CH2CH2CH2CH2CH2CH2CH2CH2CH2CH2CH2CH2CH2COOH',
              topic: 'Page',
            ),
          ]);

          final tiles = find.byType(CardTile);
          expect(tiles, findsNWidgets(4));
          final places = <double>{};
          for (final tile in tiles.evaluate()) {
            final card = tester.getRect(find.byWidget(tile.widget));
            final inTile = find.descendant(
              of: find.byWidget(tile.widget),
              matching: find.byType(ColoredBox),
            );
            for (final line in inTile.evaluate()) {
              final rect = tester.getRect(find.byWidget(line.widget));
              if (rect.width != 1) continue;
              places.add(rect.left);
              expect(card.bottom - rect.bottom, closeTo(16, 1));
              expect(rect.top - card.top, closeTo(8, 1));
            }
            final texts = [
              for (final element
                  in find
                      .descendant(
                        of: find.byWidget(tile.widget),
                        matching: find.byType(RichText),
                      )
                      .evaluate())
                element.renderObject! as RenderParagraph,
            ];
            expect(texts, hasLength(2));
            for (final text in texts) {
              expect(text.didExceedMaxLines, isFalse);
              expect(text.overflow, isNot(TextOverflow.ellipsis));
              final rect = text.localToGlobal(Offset.zero) & text.size;
              expect(card.contains(rect.topLeft), isTrue);
              expect(card.contains(rect.bottomRight), isTrue);
              // A space at a line's end may hang past it, a letter may not.
              for (final letter in RegExp(
                r'[^\s\u2060]',
              ).allMatches(text.text.toPlainText())) {
                for (final box in text.getBoxesForSelection(
                  TextSelection(
                    baseOffset: letter.start,
                    extentOffset: letter.end,
                  ),
                )) {
                  expect(box.right, lessThanOrEqualTo(text.size.width + 0.5));
                }
              }
            }
            final [front, back] = [
              for (final text in texts) text.localToGlobal(Offset.zero),
            ];
            if (beside) {
              final [middle, other] = [
                for (final text in texts)
                  text.localToGlobal(text.size.center(Offset.zero)).dy,
              ];
              expect(middle, moreOrLessEquals(other, epsilon: 1));
              expect(front.dx, lessThan(places.single));
              expect(back.dx, greaterThan(places.single));
            } else {
              expect(front.dx, back.dx);
              expect(front.dy, lessThan(back.dy));
            }
          }
          expect(places, hasLength(beside ? 1 : 0));
          await import.close();
        },
      );
    }

    testWidgets(
      'a refinement says in the title what it does and did, holds the cards while it runs, and is taken back beside the note',
      (tester) async {
        final import = await _Import.open(tester);
        await import.refinable({'chien': 'dog', 'chat': 'cat'});
        expect(_shown('Made 2 cards'), findsOneWidget);
        expect(_shown('Undo'), findsNothing);

        await import._pumpPast(_shown('Shorter'));
        expect(_shown('Making cards shorter'), findsOneWidget);
        expect(_shown('Made 2 cards'), findsNothing);
        expect(
          tester.getSemantics(_shown('Making cards shorter')),
          isSemantics(isHeader: true, isLiveRegion: true),
        );
        // Nothing of the list answers, nor another action.
        await tester.tap(_shown('chien'), warnIfMissed: false);
        await tester.drag(
          import.row('chat'),
          const Offset(-600, 0),
          warnIfMissed: false,
        );
        await tester.tap(_shown('Split'), warnIfMissed: false);
        await tester.tap(_shown('Add 2 cards'), warnIfMissed: false);
        await import.frames();
        expect(find.byType(AppSheet), findsNothing);
        expect(import.included('chat'), isTrue);
        expect(import.refiner.calls, hasLength(1));
        expect(import.repository.addCalls, 0);

        import.refiner.calls.single.answer.complete(
          Refinement(
            changed: {
              0: [TextCell.literal(front: 'chien', back: 'a dog')],
            },
          ),
        );
        await tester.pumpAndSettle();
        expect(_shown('Made 1 card shorter'), findsOneWidget);
        expect(_shown('a dog'), findsOneWidget);
        expect(find.byType(SnackBar), findsNothing);
        expect(
          tester.getCenter(_shown('Undo')).dy,
          moreOrLessEquals(
            tester.getCenter(_shown('Adds to the note French')).dy,
            epsilon: 1,
          ),
        );

        await import.tap(_shown('Undo'));
        expect(_shown('Made 2 cards'), findsOneWidget);
        expect(_shown('Undo'), findsNothing);
        expect(_shown('dog'), findsOneWidget);
        await import.close();
      },
    );

    testWidgets(
      'a refinement refused while an earlier one goes on says when to try again under the title, for a change and for more, where another failure has the title alone',
      (tester) async {
        const line =
            "The last request hasn't finished yet. Try again in a minute or two";
        final import = await _Import.open(tester);
        await import.refinable({'chien': 'dog'});
        for (final (ask, title) in [
          ('Shorter', "Couldn't change them just now"),
          ('More', "Couldn't make more just now"),
        ]) {
          for (final (failure, busy) in const [
            (RefineBusy(), true),
            (RefineModelFailed(), false),
          ]) {
            await import._pumpPast(_shown(ask));
            import.refiner.calls.last.answer.completeError(failure);
            await tester.pumpAndSettle();
            expect(
              find.bySemanticsLabel(busy ? '$title. $line' : title),
              findsOneWidget,
              reason: '$ask, $failure',
            );
            expect(_shown(line), busy ? findsOneWidget : findsNothing);
            expect(_shown('Try again'), findsOneWidget);
          }
        }
        await import.close();
      },
    );

    testWidgets(
      'a refinement that ends short says why in the title, over the cards as they were, and one that can succeed is tried again',
      (tester) async {
        final import = await _Import.open(tester);
        await import.refinable({'chien': 'dog'});
        await import._pumpPast(_shown('Split'));
        expect(_shown('Splitting cards'), findsOneWidget);
        await import._pumpPast(_shown('Stop'));
        expect(_shown('Made 1 card'), findsOneWidget);

        await import._pumpPast(_shown('Shorter'));
        import.refiner.calls.last.answer.completeError(
          const RefineModelFailed(),
        );
        await tester.pumpAndSettle();
        expect(_shown("Couldn't change them just now"), findsOneWidget);
        expect(_shown('dog'), findsOneWidget);

        await import._pumpPast(_shown('Try again'));
        expect(import.refiner.calls.last.ask, isA<MakeShorter>());
        import.refiner.calls.last.answer.completeError(const NothingToRefine());
        await tester.pumpAndSettle();
        expect(_shown('Nothing to change'), findsOneWidget);
        expect(_shown('Try again'), findsNothing);
        await import.close();
      },
    );

    testWidgets('of 3,000 cards only those in sight are laid out', (
      tester,
    ) async {
      final import = await _Import.open(tester);
      await import.extract({for (var i = 0; i < 3000; i++) 'word $i': '뜻 $i'});
      expect(_shown('Made 3000 cards'), findsOneWidget);
      expect(find.byType(CardTile).evaluate().length, inInclusiveRange(5, 60));
      await import.close();
    });

    testWidgets(
      'several photos have no form in their headings: ⋯ asks whose cards, and turns those alone',
      (tester) async {
        final import = await _Import.open(tester);
        await import.pickSeveral(2);
        await import.answerCall(0, {'chien': 'dog'});
        await import.answerCall(1, {'chat': 'cat'});
        await tester.pumpAndSettle();
        expect(find.bySemanticsLabel('Photo 1, 1 card'), findsOne);

        await import.menu('Photo 2');
        await import.pickItem('Meaning on the front');
        await import.tap(_shown('Add 2 cards'));
        expect(await import.cards(import.french), [
          ('chien', 'dog', CardSource.import),
          ('cat', 'chat', CardSource.import),
        ]);
        await import.close();
      },
    );

    testWidgets(
      'cancel stops every read in progress, starts no other and closes the screen',
      (tester) async {
        final import = await _Import.open(tester);
        await import.pickSeveral(4);

        await tester.tap(_shown('Cancel'));
        await tester.pumpAndSettle();
        expect(import.hasPopped, isTrue);
        expect(
          [for (final call in import.client.calls) call.cancelled],
          [true, true, true],
        );
        expect(import.client.calls, hasLength(3), reason: 'no fourth read');
        expect(import.imports.job, isNull, reason: 'the job ended');
        expect(import.store.state, isNull, reason: 'and nothing is kept');
        await import.close();
      },
    );

    testWidgets(
      'where less is left by the time cards are made, only the photos it leaves are read, as a note says first, and with none left the limit shows',
      (tester) async {
        for (final (allowance, note) in [
          (
            const ExtractionAllowance(
              limit: 30,
              period: LimitPeriod.day,
              used: 28,
            ),
            'You can read 2 more today, so only the first 2 will be read.',
          ),
          (
            const ExtractionAllowance(
              limit: 10,
              period: LimitPeriod.month,
              used: 8,
            ),
            'You can read 2 more this month, so only the first 2 will be read.',
          ),
        ]) {
          final import = await _Import.open(tester);
          await import.gather(3);
          import.client.todayAllowance = allowance;
          await import.make();
          expect(_shown(note), findsOneWidget);
          expect(find.bySemanticsLabel('Read 0 of 2 photos'), findsOneWidget);
          await import.answerCall(0, {'chat': 'cat'});
          await import.answerCall(1, {'chien': 'dog'});
          expect(import.client.calls, hasLength(2));
          await import.close();
        }

        final full = await _Import.open(tester);
        await full.gather(3);
        full.client.todayAllowance = const ExtractionAllowance(
          limit: 30,
          period: LimitPeriod.day,
          used: 30,
        );
        await full.make();
        await tester.pumpAndSettle();
        expect(full.client.calls, isEmpty);
        expect(
          _shown(
            "You've used all 30 pages for today.\nYou can use more tomorrow.",
          ),
          findsOneWidget,
        );
        await full.close();
      },
    );

    testWidgets(
      "with no limit every photo is read past the plan's count, and no note shows",
      (tester) async {
        final import = await _Import.open(
          tester,
          before: (import) =>
              import.client.todayAllowance = const ExtractionAllowance(
                limit: null,
                period: LimitPeriod.month,
                used: 40,
              ),
        );
        await import.pickSeveral(3);
        expect(find.textContaining('more this month'), findsNothing);
        expect(find.bySemanticsLabel('Read 0 of 3 photos'), findsOneWidget);
        await import.answerCall(0, {'chat': 'cat'});
        await import.answerCall(1, {'chien': 'dog'});
        await import.answerCall(2, {'gato': 'cat'});
        expect(import.client.calls, hasLength(3));
        await import.close();

        final control = await _Import.open(tester);
        await control.gather(3);
        control.client.todayAllowance = const ExtractionAllowance(
          limit: 40,
          period: LimitPeriod.month,
          used: 40,
        );
        await control.make();
        await tester.pumpAndSettle();
        expect(
          control.client.calls,
          isEmpty,
          reason: 'control: the same count against a limit reads none',
        );
        await control.close();
      },
    );

    testWidgets(
      "with today's allowance unknown, every photo is read and each refusal shows on its photo",
      (tester) async {
        final import = await _Import.open(tester);
        await import.pickSeveral(2);
        expect(find.textContaining('more today'), findsNothing);
        import
            .calls(0)
            .answer
            .completeError(
              const PhotoLimitReached(limit: 30, period: LimitPeriod.day),
            );
        await import.answerCall(1, {'chien': 'dog'});
        await tester.pumpAndSettle();
        expect(
          _shownContaining("You've used all 30 pages for today."),
          findsOneWidget,
        );
        expect(_shown('Try again'), findsNothing, reason: 'no retry past it');
        expect(_shown('Remove'), findsOneWidget);
        await import.close();
      },
    );

    testWidgets(
      'the list groups the cards by photo, each group a heading that collapses and expands, and one save writes every card',
      (tester) async {
        final import = await _Import.open(tester);
        await import.pickSeveral(2);
        await import.answerCall(0, {'chat': 'cat'});
        await import.answerCall(1, {'chien': 'dog', 'oiseau': 'bird'});
        await tester.pumpAndSettle();

        final first = find.bySemanticsLabel('Photo 1, 1 card');
        expect(
          tester.getSemantics(first),
          isSemantics(isHeader: true, isButton: true, isExpanded: true),
        );
        expect(_shown('Photo 2'), findsOneWidget);
        expect(_shown('chat'), findsOneWidget);
        await import.tap(first);
        expect(_shown('chat'), findsNothing, reason: 'its rows are hidden');
        expect(
          tester.getSemantics(find.bySemanticsLabel('Photo 1, 1 card')),
          isSemantics(isExpanded: false),
        );
        expect(_shown('chien'), findsOneWidget, reason: 'the other stays');
        await import.tap(find.bySemanticsLabel('Photo 1, 1 card'));

        await import.tap(_shown('Add 3 cards'));
        expect(import.repository.addCalls, 1);
        expect([
          for (final (front, _, _) in await import.cards(import.french)) front,
        ], unorderedEquals(['chat', 'chien', 'oiseau']));
        await import.close();
      },
    );

    testWidgets("the list's title is drawn as a pushed screen's title", (
      tester,
    ) async {
      final import = await _Import.open(tester);
      await import.extract({'chat': 'cat'});
      final title = tester.widget<Text>(_made);
      expect(title.style?.fontSize, AppType.title.fontSize);
      expect(title.style?.height, AppType.title.height);
      await import.close();
    });

    testWidgets(
      'one photo keeps its list as before: no photo groups, and the retake in place of adding photos only',
      (tester) async {
        final import = await _Import.open(tester);
        await import.extract({'chat': 'cat'});
        expect(_shown('Photo 1'), findsNothing);
        // The top bar holds × and ⋯, no words; the retake is in ⋯.
        expect(_shown('Cancel'), findsNothing);
        expect(_shown('Choose another photo'), findsNothing);
        expect(find.byTooltip('Close'), findsOneWidget);
        await import.openActions();
        expect(_shown('Choose another photo'), findsOneWidget);
        await tester.tapAt(Offset.zero);
        await tester.pumpAndSettle();
        expect(_shown('Add more photos'), findsOneWidget);
        await import.close();
      },
    );

    testWidgets(
      'the ⋯ of a list reports one of its cards, handing over every row, a row left out too',
      (tester) async {
        final reported = <List<String>>[];
        final import = await _Import.open(
          tester,
          report: (_, cards) async => reported.add([
            for (final card in cards)
              '${plainText(sidesOf(card).front)}/'
                  '${plainText(sidesOf(card).back)}',
          ]),
        );
        await import.extract({'chat': 'cat', 'chien': 'dog'});
        await import.leaveOut('chien');

        await import.openActions();
        await import.tap(_shown('Report a card'));

        expect(reported, [
          ['chat/cat', 'chien/dog'],
        ]);
        await import.close();
      },
    );

    group('a report from the list reaches the server', () {
      /// The made card [fields], read as the extraction reads a reply.
      CandidateCard made(Map<String, Object?> fields) => parseExtraction(
        200,
        jsonEncode({
          'cards': [
            {'topic': 'Unit 1', 'kind': 'note', 'answer': 'a | b', ...fields},
          ],
        }),
      ).cards.single;

      const word = <String, Object?>{
        'kind': 'vocabulary',
        'type': 'concept',
        'front': 'face',
        'answer': 'surface',
        'pronunciation': 'feis',
        'extras': [
          {'label': 'syn.', 'text': 'visage'},
        ],
        'senses': [
          {
            'labels': <Object?>[],
            'meaning': 'surface',
            'examples': <Object?>[],
          },
        ],
      };
      const concept = <String, Object?>{
        'type': 'concept',
        'front': '**Osmosis**',
        'answer': 'water moves\nthrough a membrane',
      };
      const table = <String, Object?>{
        'type': 'table',
        'front': 'Cells',
        'table': {
          'columns': ['part', 'role'],
          'rows': [
            ['nucleus', 'control'],
          ],
          'blanks': [
            {'row': 0, 'column': 1},
          ],
        },
      };
      const filled = 'part | role\nnucleus | control';

      for (final (name, card, picks, front, back) in [
        (
          'a note of marks and two lines',
          concept,
          <String>[],
          'Osmosis',
          'water moves\nthrough a membrane',
        ),
        (
          'a swapped note',
          concept,
          ['Swap front and back'],
          'water moves\nthrough a membrane',
          'Osmosis',
        ),
        (
          'an identify card',
          {...concept, 'type': 'identify'},
          <String>[],
          'Osmosis',
          'water moves\nthrough a membrane',
        ),
        (
          'a cloze card',
          {
            'type': 'cloze',
            'front': 'The capital is {{c1::Seoul}}.',
            'cloze': {
              'answers': ['Seoul'],
            },
          },
          <String>[],
          'The capital is Seoul.',
          '',
        ),
        ('a named table', table, <String>[], 'Cells\n$filled', ''),
        (
          'a word, its meaning added',
          word,
          ['Show pronunciation', 'Show synonyms and more'],
          'face',
          'surface\nfeis\nsyn. visage',
        ),
        (
          'a word, its meaning first',
          word,
          ['Meaning on the front'],
          'surface',
          'face',
        ),
        // The editor, which takes the name away.
        ('a table without a name', table, <String>[], filled, ''),
      ]) {
        testWidgets(name, (tester) async {
          final sent = <http.Request>[];
          final client = SupabaseClient(
            'https://example.test',
            'anon-key',
            authOptions: const AuthClientOptions(autoRefreshToken: false),
            httpClient: MockClient((request) async {
              sent.add(request);
              return http.Response('', 201, request: request);
            }),
          );
          final db = AppDatabase(NativeDatabase.memory());
          addTearDown(db.close);
          final sharing = SharingService(
            server: SupabaseSharingServer(client),
            decks: DeckRepository(db, clock: DateTime.now, newId: () => 'id'),
            reachability: FakeReachability(true),
            clock: DateTime.now,
          );
          final unnamed = name == 'a table without a name';
          final import = await _Import.open(
            tester,
            report: sharing.reportMadeCard,
            editing: (context, cells) async => [
              ...cells.whereType<BlankCell>(),
            ],
          );
          await import.extractCards([made(card)]);
          for (final pick in picks) {
            await import.openActions();
            await import.pickItem(pick);
          }
          if (unnamed) await import.tap(_shown('Cells'));

          await import.openActions();
          await import.tap(_shown('Report a card'));
          await import.tap(_shown('Wrong content'));
          await import.tap(_shown('Report'));

          expect(sent, hasLength(1), reason: 'the report was sent');
          final body = jsonDecode(sent.single.body) as Map<String, Object?>;
          expect(body['reason'], 'wrong');
          // The 칸 list with no back beside it, as the web sends a report.
          expect(body['back'], isEmpty);
          final sides = sidesOf(decodeCells(jsonEncode(body['front'])));
          expect(plainText(sides.front), front);
          expect(plainText(sides.back), back);
          expect(_shown("Reported. We'll review it."), findsOneWidget);
          await import.close();
        });
      }
    });

    testWidgets('a notice over the list of cards leaves the add button clear', (
      tester,
    ) async {
      final import = await _Import.open(
        tester,
        report: (context, _) async =>
            ScaffoldMessenger.of(context)
                .showSnackBar(const SnackBar(content: Text('Reported'))),
      );
      await import.extract({'chat': 'cat'});

      await import.openActions();
      await import.tap(_shown('Report a card'));

      final notice = find.ancestor(
        of: _shown('Reported'),
        matching: find.byType(Material),
      );
      final add = widgetWithShownText(AppButton, 'Add 1 card');
      expect(
        tester.getRect(notice.first).bottom,
        lessThanOrEqualTo(tester.getRect(add).top),
      );
      await import.close();
    });

    testWidgets(
      'adding photos reads them into the same list, keeping what was set on the earlier rows',
      (tester) async {
        final import = await _Import.open(tester);
        await import.extract({'chat': 'cat', 'chien': 'dog'});
        await import.leaveOut('chien');
        expect(import.included('chien'), isFalse);

        import.photos.libraryPhotos = [Future.value(testPhoto)];
        await import.tap(_shown('Add more photos'));
        await tester.tap(_shown('Choose from album'));
        await import.frames();
        expect(import.photos.libraryLimits, [10]);
        await import.answerCall(1, {'oiseau': 'bird'});
        await tester.pumpAndSettle();

        expect(_shown('Photo 2'), findsOneWidget);
        expect(_shown('oiseau'), findsOneWidget);
        expect(import.included('chien'), isFalse);
        await import.openActions();
        expect(_shown('Choose another photo'), findsNothing);
        // Control: the menu is open, with the photos' forms.
        expect(widgetWithShownText(MenuItemButton, 'Photo 2'), findsOneWidget);
        await import.close();
      },
    );
  });

  group('the pages of a PDF', () {
    const plus = ExtractionAllowance(
      limit: 100,
      period: LimitPeriod.month,
      used: 4,
      pdf: (pagesAtOnce: 20, megabytes: 20),
    );
    const free = ExtractionAllowance(
      limit: 1,
      period: LimitPeriod.month,
      used: 0,
      photosAtOnce: 1,
      pdf: (pagesAtOnce: 1, megabytes: 10),
    );

    Future<_Import> open(
      WidgetTester tester,
      ExtractionAllowance allowance, {
      Future<void> Function(BuildContext context)? limitOffer,
      Future<int?> Function()? offeredPdf,
    }) => _Import.open(
      tester,
      before: (import) => import.client.todayAllowance = allowance,
      limitOffer: limitOffer,
      offeredPdf: offeredPdf,
    );

    /// Whether each page of [pages] can be chosen or left.
    Map<int, bool> pressable(WidgetTester tester, List<int> pages) => {
      for (final page in pages)
        page: tester
            .getSemantics(find.bySemanticsLabel('Page $page'))
            .getSemanticsData()
            .hasAction(SemanticsAction.tap),
    };

    testWidgets(
      'the pages chosen alone are drawn whole and read, in the file\'s order, each called by its own number',
      (tester) async {
        final import = await open(tester, plus);
        final pdf = FakePdf(name: 'cells.pdf');
        await import.openPdf([pdf]);
        expect(_shown('Choose pages'), findsOneWidget);
        expect(_shown('cells.pdf, 6 pages'), findsOneWidget);
        expect(
          _shown('Up to 20 pages at a time, 96 pages left this month'),
          findsOneWidget,
        );
        expect(
          tester.widget<AppButton>(_button('Make cards')).onPressed,
          isNull,
          reason: 'none is chosen',
        );
        await import.page(5);
        await import.page(3);
        await import.page(2);
        await import.page(3);
        pdf.drawn.clear();
        await tester.tap(_shown('Make cards from 2 pages'));
        await import.frames();

        expect(pdf.drawn, [(2, 2048), (5, 2048)]);
        expect(
          [for (final call in import.client.calls) call.photo.width],
          [102, 105],
        );
        expect(_shown('0 of 2 pages read'), findsOneWidget);
        expect(
          _shown(
            "Your file is only used to make cards and isn't kept on the server",
          ),
          findsOneWidget,
        );
        expect(find.bySemanticsLabel('Page 5, Reading'), findsOneWidget);

        await import.answerCall(0, {'chat': 'cat'});
        await import.answerCall(1, {'chien': 'dog'});
        await tester.pumpAndSettle();
        expect(_shown('Page 2'), findsOneWidget);
        expect(_shown('Page 5'), findsOneWidget);
        expect(_shown('Original PDF'), findsOneWidget);
        expect(_shown('Add more photos'), findsNothing);
        await import.close();
      },
    );

    testWidgets(
      'a page scrolled away before its turn is not drawn, and one scrolled to is',
      (tester) async {
        final import = await open(tester, plus);
        final hold = Completer<void>();
        final pdf = FakePdf(count: 300)..hold = hold;
        await import.openPdf([pdf]);
        expect(find.bySemanticsLabel('Page 2'), findsOneWidget);
        expect(pdf.drawn, [(1, 480)], reason: 'the others wait for it');

        final pages = tester.state<ScrollableState>(
          find
              .ancestor(
                of: find.bySemanticsLabel('Page 2'),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        pages.position.jumpTo(pages.position.maxScrollExtent);
        await import.frames();
        expect(find.bySemanticsLabel('Page 300'), findsOneWidget);
        hold.complete();
        await tester.pumpAndSettle();

        final drawn = [for (final (page, _) in pdf.drawn) page];
        expect(drawn, contains(300));
        expect(drawn.where((page) => page < 200), [1]);
        await import.close();
      },
    );

    testWidgets(
      'once as many are chosen as are left, no other can be, until one is left out',
      (tester) async {
        final import = await open(
          tester,
          const ExtractionAllowance(
            limit: 100,
            period: LimitPeriod.month,
            used: 98,
            pdf: (pagesAtOnce: 20, megabytes: 20),
          ),
        );
        await import.openPdf([FakePdf()]);
        await import.page(1);
        expect(pressable(tester, [1, 2, 3]), {1: true, 2: true, 3: true});
        await import.page(2);
        expect(pressable(tester, [1, 2, 3]), {1: true, 2: true, 3: false});
        await import.page(1);
        expect(pressable(tester, [1, 2, 3]), {1: true, 2: true, 3: true});
        await import.close();
      },
    );

    testWidgets(
      'a start left while what the period leaves is asked makes nothing, and leaves the import begun since as it is',
      (tester) async {
        final import = await open(tester, plus);
        await import.openPdf([FakePdf()]);
        await import.page(1);
        await import.page(2);
        final hold = import.client.holdAllowance = Completer();
        await tester.tap(_shown('Make cards from 2 pages'));
        await import.frames();
        await import.back();
        expect(import.hasPopped, isTrue);

        await import.shoot();
        final (job, state) = (import.imports.job, import.store.state);
        expect(state, isNotNull);
        hold.complete();
        await import.frames();
        expect(import.imports.job, job);
        expect(import.store.state, state);
        expect(import.store.photos, hasLength(1));
        expect(import.client.calls, hasLength(1));
        await import.close();
      },
    );

    testWidgets(
      'on a plan of one page a second is not chosen and that is said; the one chosen left, another can be',
      (tester) async {
        for (final sold in [true, false]) {
          var offers = 0;
          final import = await open(
            tester,
            free,
            limitOffer: sold ? (_) async => offers++ : null,
          );
          final says = sold
              ? 'The free plan takes one PDF page'
              : 'You can choose one PDF page';
          await import.openPdf([FakePdf()]);
          expect(
            _shown('You can choose 1 page, 1 left this month'),
            findsOneWidget,
          );
          expect(_shown('Learn about Plus'), findsNothing);
          await import.page(2);
          expect(pressable(tester, [1, 5]), {1: true, 5: true});
          await import.page(5);
          expect(_shown(says), findsOneWidget);
          if (sold) {
            await import.tap(_shown('Learn about Plus'));
            expect(offers, 1);
            await import.page(5);
          } else {
            expect(_shown('Learn about Plus'), findsNothing);
          }
          await import.tap(_shown('Close'));
          expect(_shown(says), findsNothing);
          await import.page(2);
          await import.page(5);
          expect(_shown(says), findsNothing);
          await tester.tap(_shown('Make cards'));
          await import.frames();
          expect(import.client.calls.single.photo.width, 105);
          await import.close();
        }
      },
    );

    testWidgets(
      'only the pages in sight are drawn, and those scrolled to after them',
      (tester) async {
        final import = await open(tester, plus);
        final pdf = FakePdf(count: 300);
        await import.openPdf([pdf]);
        expect(pdf.drawn, isNotEmpty);
        expect(pdf.drawn.length, lessThan(60));
        expect(pdf.drawn.map((drawn) => drawn.$2).toSet(), {480});
        expect(pdf.drawn.map((drawn) => drawn.$1), isNot(contains(300)));
        await tester.drag(
          find.byType(CustomScrollView),
          const Offset(0, -100000),
        );
        await tester.pumpAndSettle();
        expect(pdf.drawn.map((drawn) => drawn.$1), contains(300));
        expect(pdf.drawn.length, lessThan(120));
        await import.close();
      },
    );

    testWidgets(
      'while the pages are drawn it says how many are, and one that cannot be is said and nothing is sent',
      (tester) async {
        final import = await open(tester, plus);
        final pdf = FakePdf()..broken.add(3);
        await import.openPdf([pdf]);
        await import.page(3);
        await import.page(4);
        pdf.hold = Completer();
        await tester.tap(_shown('Make cards from 2 pages'));
        await tester.pump();
        expect(_shown('Preparing 0/2'), findsOneWidget);
        pdf.hold!.complete();
        await tester.pumpAndSettle();
        expect(
          _shown("Couldn't open page 3. Choose another page."),
          findsOneWidget,
        );
        expect(import.client.calls, isEmpty);
        expect(_shown('Make cards'), findsOneWidget);
        await import.close();
      },
    );

    testWidgets(
      'a file over the plan\'s size is not opened, one with a password and a broken one are told apart, and another can be picked after each',
      (tester) async {
        final import = await open(tester, plus);
        const megabyte = 1024 * 1024;
        final large = FakePdf(bytes: 20 * megabyte + 1);
        await import.openPdf([
          large,
          FakePdf(refused: PdfRefusal.password),
          FakePdf(refused: PdfRefusal.unreadable),
          FakePdf(name: 'whole.pdf', bytes: 20 * megabyte),
        ]);
        expect(_shown('This file is too large'), findsOneWidget);
        expect(_shown("It's 21 MB.\nYou can open up to 20 MB"), findsOneWidget);
        await import.tap(_shown('Close'));
        expect((large.opened, large.forgotten), (0, 1));
        await import.tap(_shown('open a PDF'));
        expect(_shown('This PDF has a password'), findsOneWidget);
        await import.tap(_shown('Choose another file'));
        expect(_shown("Couldn't open the file"), findsOneWidget);
        await import.tap(_shown('Choose another file'));
        expect(_shown('whole.pdf, 6 pages'), findsOneWidget);
        await import.close();
      },
    );

    testWidgets(
      'the plan that opens larger files is offered on the free one, for its size alone',
      (tester) async {
        var offers = 0;
        final import = await open(
          tester,
          free,
          limitOffer: (_) async => offers++,
        );
        final large = FakePdf(bytes: 18 * 1024 * 1024);
        await import.openPdf([FakePdf(refused: PdfRefusal.password), large]);
        expect(_shown('Learn about Plus'), findsNothing);
        await import.tap(_shown('Choose another file'));
        expect(
          _shown("It's 18 MB.\nThe free plan opens up to 10 MB"),
          findsOneWidget,
        );
        await import.tap(_shown('Learn about Plus'));
        expect(offers, 1);
        expect(import.popped, isNull);
        expect((large.opened, large.forgotten), (0, 1));
        await import.close();
      },
    );

    testWidgets(
      'a file too large for the free plan opens once the plan that takes it is bought, and one too large for that too, or of a size not known, is offered none',
      (tester) async {
        late _Import import;
        Future<void> buys(BuildContext _) async => import.buy(plus);
        import = await open(tester, free, limitOffer: buys);
        final file = FakePdf(name: 'large.pdf', bytes: 18 * 1024 * 1024);
        await import.openPdf([file]);
        await import.tap(_shown('Learn about Plus'));
        expect(_shown('large.pdf, 6 pages'), findsOneWidget);
        expect((file.opened, file.forgotten), (1, 0));
        await import.close();

        import = await open(tester, free, limitOffer: buys);
        var larger = FakePdf(bytes: 21 * 1024 * 1024);
        await import.openPdf([larger]);
        expect(_shown("It's 21 MB.\nYou can open up to 20 MB"), findsOneWidget);
        expect(_shown('Learn about Plus'), findsNothing);
        await import.tap(_shown('Close'));
        expect((larger.opened, larger.forgotten), (0, 1));
        expect(import.popped, isNull);
        await import.close();

        for (final notKnown in <Future<int?> Function()>[
          () async => null,
          () => Completer<int?>().future,
        ]) {
          import = await open(
            tester,
            free,
            limitOffer: buys,
            offeredPdf: notKnown,
          );
          larger = FakePdf(bytes: 18 * 1024 * 1024);
          await import.openPdf([larger]);
          await tester.pump(const Duration(seconds: 5));
          await tester.pumpAndSettle();
          expect(
            _shown("It's 18 MB.\nYou can open up to 10 MB"),
            findsOneWidget,
          );
          expect(_shown('Learn about Plus'), findsNothing);
          await import.tap(_shown('Close'));
          expect((larger.opened, larger.forgotten), (0, 1));
          await import.close();
        }
      },
    );

    testWidgets(
      'once the plan with more is bought, the page chosen stays and the one pressed is chosen too',
      (tester) async {
        late _Import import;
        import = await open(
          tester,
          free,
          limitOffer: (_) async => import.buy(plus),
        );
        await import.openPdf([FakePdf()]);
        await import.page(5);
        await import.page(2);
        await import.tap(_shown('Learn about Plus'));
        await tester.tap(_shown('Make cards from 2 pages'));
        await import.frames();
        expect(import.client.calls.map((call) => call.photo.width), [102, 105]);
        await import.close();
      },
    );

    testWidgets('a page that was not read is said of as a page', (
      tester,
    ) async {
      final import = await open(tester, plus);
      await import.openPdf([FakePdf()]);
      await import.page(2);
      await tester.tap(_shown('Make cards'));
      await import.frames();
      import.client.fail(
        const NoCardsFound(
          unread: [UnreadPlace(line: 'a note', kind: 'note')],
        ),
      );
      await tester.pumpAndSettle();

      expect(_shown("Couldn't read page 2"), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          'Choose a page with clearer writing, or write the cards yourself\n'
          "It didn't use up a photo",
        ),
        findsOneWidget,
      );
      await import.close();
    });

    testWidgets(
      'where a page holds nothing to learn, another is chosen of the same file, which is closed with the screen',
      (tester) async {
        final import = await open(tester, plus);
        final pdf = FakePdf();
        await import.openPdf([pdf]);
        await import.page(2);
        await tester.tap(_shown('Make cards'));
        await import.frames();
        import.client.fail(const NoCardsFound());
        await tester.pumpAndSettle();
        expect(
          _shown("Choose a page with clear text\nIt didn't use up a photo"),
          findsOneWidget,
        );
        await import.tap(_shown('Choose another page'));
        expect(_shown('cells.pdf, 6 pages'), findsOneWidget);
        expect(import.imports.job, isNull);
        expect((pdf.opened, pdf.closed), (1, 0));
        await import.tap(find.byTooltip('Close'));
        expect(pdf.closed, 1);
        await import.close();
      },
    );

    testWidgets(
      'a job opened again after the file is closed picks a file in its place',
      (tester) async {
        final import = await open(tester, plus);
        final pdf = FakePdf();
        await import.openPdf([pdf]);
        await import.page(2);
        await tester.tap(_shown('Make cards'));
        await import.frames();
        await import.back();
        expect(pdf.closed, 1);
        expect(import.bar, 'Reading PDF 0/1');
        import.client.answer({'chat': 'cat'});
        await tester.pumpAndSettle();
        await import.reopen();
        await tester.pumpAndSettle();
        import.pdfs.picks.add(FakePdf(name: 'second.pdf'));
        await import.tap(find.byTooltip('PDF actions'));
        await import.tap(_shown('Choose another file'));
        await import.tap(_shown('Discard'));
        expect(_shown('second.pdf, 6 pages'), findsOneWidget);
        await import.close();
      },
    );
  });

  group('photos gathered', () {
    /// The width of each photo read or being read, in the order asked.
    List<int> sent(_Import import) => [
      for (final call in import.client.calls) call.photo.width,
    ];

    testWidgets(
      'nothing is read until the cards are asked for, and then the photos in the order they stand',
      (tester) async {
        final import = await _Import.open(
          tester,
          before: (import) =>
              import.client.todayAllowance = const ExtractionAllowance(
                limit: 100,
                period: LimitPeriod.month,
                used: 4,
              ),
        );
        await import.gather(3);
        expect(_shown('3 photos'), findsOneWidget);
        expect(
          _shown('Up to 10 at a time, 96 left this month'),
          findsOneWidget,
        );
        expect(import.client.calls, isEmpty);

        // The first is shown, which cannot go before itself.
        IconButton arrow(String label) => tester.widget(
          find.ancestor(
            of: find.byTooltip(label),
            matching: find.byType(IconButton),
          ),
        );
        expect(arrow('Move photo 1 earlier').onPressed, isNull);
        await import.tap(find.byTooltip('Move photo 1 later'));
        await import.tap(find.byTooltip('Move photo 2 later'));
        expect(arrow('Move photo 3 later').onPressed, isNull);

        await import.make();
        expect(sent(import), [9, 10, 8]);
        await import.close();
      },
    );

    testWidgets('holding a photo and dragging it past the next moves it', (
      tester,
    ) async {
      final import = await _Import.open(tester);
      await import.gather(3);
      final drag = await tester.startGesture(
        tester.getCenter(find.bySemanticsLabel('Photo 1')),
      );
      await tester.pump(kLongPressTimeout + kPressTimeout);
      for (var step = 0; step < 10; step++) {
        await drag.moveBy(const Offset(9, 0));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await drag.up();
      await tester.pumpAndSettle();
      await import.make();
      expect(sent(import), [9, 8, 10]);
      await import.close();
    });

    testWidgets(
      'the photo shown is turned as it is sent, and one left out is not sent',
      (tester) async {
        final import = await _Import.open(tester);
        await import.gather(3);
        await import.tap(find.bySemanticsLabel('Photo 2'));
        await import.tap(_shown('Remove'));
        expect(_shown('2 photos'), findsOneWidget);
        // The one after it is shown in its place.
        await import.tap(_shown('Rotate'));
        await tester.tap(_shown('Make cards from 2 photos'));
        // The turn is made on another isolate, outside the test's clock.
        for (var i = 0; i < 100 && import.client.calls.length < 2; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
        }
        expect(
          [
            for (final call in import.client.calls)
              (call.photo.width, call.photo.height),
          ],
          [(8, 6), (6, 10)],
        );
        await import.frames();
        await import.close();
      },
    );

    testWidgets(
      'photos from the camera and the album are added after the others, up to what may be picked, and then no more',
      (tester) async {
        final import = await _Import.open(
          tester,
          before: (import) =>
              import.client.todayAllowance = const ExtractionAllowance(
                limit: 100,
                period: LimitPeriod.month,
                used: 96,
              ),
        );
        await import.gather(2);
        expect(import.photos.libraryLimits, [4]);
        import.photos.cameraPhoto = photoOfWidth(20);
        await import.tap(find.bySemanticsLabel('Add photos'));
        await import.tap(_shown('Take photo'));
        expect(_shown('3 photos'), findsOneWidget);
        await import.tap(find.bySemanticsLabel('Add photos'));
        await import.tap(_shown('Choose from album'));
        expect(import.photos.libraryLimits, [4, 1]);
        expect(_shown('4 photos'), findsOneWidget);
        expect(find.bySemanticsLabel('Add photos'), findsNothing);
        await import.make();
        expect(sent(import), [8, 9, 20]);
        await import.close();
      },
    );

    testWidgets(
      'on a plan of one photo at a time, one is picked, and + says so, with the plan with more where one is sold',
      (tester) async {
        var offers = 0;
        final import = await _Import.open(
          tester,
          before: (import) =>
              import.client.todayAllowance = const ExtractionAllowance(
                limit: 1,
                period: LimitPeriod.month,
                used: 0,
                photosAtOnce: 1,
              ),
          limitOffer: (_) async => offers++,
        );
        await import.gather(3);
        expect(import.photos.libraryLimits, [1]);
        expect(_shown('1 photo'), findsOneWidget);
        expect(_shown('1 left this month'), findsOneWidget);
        expect(_shown('Learn about Plus'), findsNothing);
        await import.tap(find.bySemanticsLabel('Add photos'));
        expect(_shown('The free plan takes one photo'), findsOneWidget);
        expect(_shown('Plus lets you choose several'), findsOneWidget);
        await import.tap(_shown('Learn about Plus'));
        expect(offers, 1);
        expect(import.photos.libraryLimits, [1]);
        expect(_shown('Make cards'), findsOneWidget);
        await import.close();

        final unsold = await _Import.open(
          tester,
          before: (import) =>
              import.client.todayAllowance = const ExtractionAllowance(
                limit: 1,
                period: LimitPeriod.month,
                used: 0,
              ),
        );
        await unsold.gather(1);
        await unsold.tap(find.bySemanticsLabel('Add photos'));
        expect(_shown('You can choose one photo'), findsOneWidget);
        expect(_shown('Learn about Plus'), findsNothing);
        await unsold.tap(_shown('Close'));
        expect(_shown('Make cards'), findsOneWidget);
        await unsold.close();
      },
    );

    testWidgets(
      'leaving several photos asks first; one alone, or the last one removed, leaves at once',
      (tester) async {
        final import = await _Import.open(tester);
        await import.gather(2);
        await import.back();
        expect(_shown('Discard these photos?'), findsOneWidget);
        await import.tap(_shown('Cancel'));
        expect(_shown('2 photos'), findsOneWidget);
        await import.tap(_shown('Remove'));
        await import.back();
        expect(import.popped, isNull);
        expect(_shown('open'), findsOneWidget);

        await import.gather(1);
        await import.tap(_shown('Remove'));
        expect(_shown('open'), findsOneWidget);
        expect(import.client.calls, isEmpty);
        expect(import.imports.job, isNull);
        await import.close();
      },
    );

    testWidgets(
      'a photo that cannot be read is left out and said so; alone, it is the failure shown',
      (tester) async {
        final import = await _Import.open(tester);
        import.photos.libraryPhotos = [
          Future.value(testPhoto),
          Future<JpegPhoto>.error(const PhotoUnreadable('heic'))..ignore(),
        ];
        await import.start(PhotoOrigin.album);
        expect(_shown('1 photo'), findsOneWidget);
        expect(
          _shown("Couldn't read this photo. Choose another one."),
          findsOneWidget,
        );
        await import.back();
        import.photos.libraryPhotos = [
          Future<JpegPhoto>.error(const PhotoUnreadable('heic'))..ignore(),
        ];
        await import.start(PhotoOrigin.album);
        expect(find.byType(GatherView), findsNothing);
        expect(_shown('Choose another photo'), findsOneWidget);
        await import.close();
      },
    );

    for (final (scale, mode) in [
      (1.0, ThemeMode.light),
      (1.0, ThemeMode.dark),
      (3.12, ThemeMode.light),
    ]) {
      testWidgets(
        'the gathered photos meet the guidelines in ${mode.name} at $scale',
        (tester) async {
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          final import = await _Import.open(tester, themeMode: mode);
          tester.view.physicalSize = const Size(390, 844);
          await import.gather(4);
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          expectScreenTextReadable(tester);
          await import.close();
        },
      );
    }
  });

  group('photo viewer', () {
    testWidgets(
      "the photo being read opens full screen at a tap, a swipe turns to the next, and the close returns to the reading, which went on underneath",
      (tester) async {
        final import = await _Import.open(tester);
        await import.pickSeveral(3);

        await import.tap(find.bySemanticsLabel('Your photo'));
        expect(find.bySemanticsLabel('Original photo 1 of 3'), findsOneWidget);
        await import.answerCall(0, {'chat': 'cat'});
        expect(import.client.calls, hasLength(3), reason: 'reading goes on');

        await tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
        await tester.pumpAndSettle();
        expect(find.bySemanticsLabel('Original photo 2 of 3'), findsOneWidget);

        await import.tap(find.byTooltip('Close').last);
        expect(find.byType(PhotoViewer), findsNothing);
        expect(find.bySemanticsLabel('Photo 1, 1 card'), findsOne);
        await import.close();
      },
    );

    testWidgets(
      "a photo group's thumbnail opens its photo, and the system back or a swipe down closes the viewer and keeps the list",
      (tester) async {
        final import = await _Import.open(tester);
        await import.pickSeveral(2);
        await import.answerCall(0, {'chat': 'cat'});
        await import.answerCall(1, {'chien': 'dog'});
        await tester.pumpAndSettle();

        await import.tap(find.bySemanticsLabel('View photo 2'));
        expect(_shown('Original photo'), findsOneWidget);
        await import.back();
        expect(find.byType(PhotoViewer), findsNothing);
        expect(import.hasPopped, isFalse);
        expect(_shown('Photo 2'), findsOneWidget);

        await import.tap(find.bySemanticsLabel('View photo 1'));
        await tester.fling(find.byType(PageView), const Offset(0, 400), 1500);
        await tester.pumpAndSettle();
        expect(find.byType(PhotoViewer), findsNothing);
        expect(_shown('chat'), findsOneWidget);
        await import.close();
      },
    );

    testWidgets(
      'a pinch zooms the photo, and a drag then pans it rather than turning the page',
      (tester) async {
        final import = await _Import.open(tester);
        await import.pickSeveral(2);
        await import.tap(find.bySemanticsLabel('Your photo'));

        final centre = tester.getCenter(find.byType(PageView));
        final one = await tester.startGesture(centre - const Offset(20, 0));
        final two = await tester.startGesture(
          centre + const Offset(20, 0),
          pointer: 2,
        );
        for (var step = 1; step <= 10; step++) {
          await one.moveTo(centre - Offset(20.0 + step * 10, 0));
          await two.moveTo(centre + Offset(20.0 + step * 10, 0));
          await tester.pump();
        }
        await one.up();
        await two.up();
        await tester.pumpAndSettle();
        final scale = tester
            .widget<InteractiveViewer>(find.byType(InteractiveViewer).first)
            .transformationController!
            .value
            .getMaxScaleOnAxis();
        expect(scale, greaterThan(1.5));

        await tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
        await tester.pumpAndSettle();
        expect(find.bySemanticsLabel('Original photo 1 of 2'), findsOneWidget);
        await import.close();
      },
    );
  });

  group('reading a photo again', () {
    /// The button under the photo full screen.
    final underPhoto = find.descendant(
      of: find.byType(RereadFooter),
      matching: find.byType(AppButton),
    );

    /// Takes a photo that gives one card and holds a place not read, which may
    /// be read again.
    Future<_Import> open(
      WidgetTester tester, {
      bool refine = true,
      Set<String> available = const {'set'},
      int? left = 10,
    }) async {
      final import = await _Import.open(tester);
      if (refine) {
        import.refiner.standing = (
          open: true,
          notes: false,
          setLimit: 10,
          used: 0,
        );
      }
      import.client.rereads = (
        open: true,
        leftMonth: left,
        done: const <String>{},
        available: available,
      );
      await import.shoot();
      import.calls(0)
        ..setId = 'set'
        ..unread = const [UnreadPlace(line: 'a note', kind: 'note')];
      import.client.answer({'chat': 'cat'});
      await tester.pumpAndSettle();
      return import;
    }

    testWidgets(
      'from under the photo: the cards wait, the new ones come in their place, and undo brings the former back',
      (tester) async {
        final import = await open(tester);
        await import.tap(_shown('Original photo'));
        await tester.tap(underPhoto);
        await import.frames();

        expect(find.byType(PhotoViewer), findsNothing);
        expect(_shown('Reading the photo again'), findsOneWidget);
        expect(
          tester.widget<AppButton>(_button('Add 1 card')).onPressed,
          isNull,
        );
        import.client.rereads = (
          open: true,
          leftMonth: 9,
          done: const {'set'},
          available: const <String>{},
        );
        import.client.answer({'chien': 'dog', 'lapin': 'rabbit'});
        await tester.pumpAndSettle();

        expect(_shown('Made 2 cards anew'), findsOneWidget);
        expect(_shown('chat'), findsNothing);
        expect(_shown('Add 2 cards'), findsOneWidget);
        await import.tap(_shown('Original photo'));
        expect(underPhoto, findsNothing);
        await import.back();

        await import.tap(_shown('Undo'));
        expect(_shown('chat'), findsOneWidget);
        expect(_shown('Made 1 card'), findsOneWidget);
        expect(_shown('Undo'), findsNothing);
        expect(_shown('Read again'), findsNothing);
        expect(
          _shown('This photo was already read again'),
          findsOneWidget,
          reason: 'the panel says why it is gone',
        );
        await import.tap(_shown('Original photo'));
        expect(underPhoto, findsNothing);
        expect(
          find.descendant(
            of: find.byType(RereadFooter),
            matching: _shown('This photo was already read again'),
          ),
          findsOneWidget,
        );
        await import.close();
      },
    );

    testWidgets('brings the first of the new cards into sight', (tester) async {
      final import = await _Import.open(tester);
      import.client.rereads = (
        open: true,
        leftMonth: 10,
        done: const <String>{},
        available: const {'set'},
      );
      tester.view.physicalSize = const Size(400, 640);
      await import.shoot();
      import.calls(0)
        ..setId = 'set'
        ..unread = const [UnreadPlace(line: 'a note', kind: 'note')];
      import.client.answer({for (var i = 0; i < 8; i++) 'old$i': 'o'});
      await tester.pumpAndSettle();
      // The panel, which goes with the place it tells of, at the top.
      await tester.drag(find.byType(ListView), const Offset(0, -60));
      await tester.pumpAndSettle();

      await import.tap(_shown('Read again'));
      import.client.answer({for (var i = 0; i < 8; i++) 'new$i': 'n'});
      await tester.pumpAndSettle();

      expect(_shown('new0').hitTestable(), findsOneWidget);
      await import.close();
    });

    testWidgets(
      'over the cards only beside a place not read, with refining closed too, and gone once refused for good',
      (tester) async {
        final import = await open(tester, refine: false);
        expect(_shown('Type it in'), findsNothing);
        await tester.tap(_shown('Read again'));
        await import.frames();
        import.client.fail(const ModelFailed());
        await tester.pumpAndSettle();
        expect(_shown("Couldn't read it again just now"), findsOneWidget);
        expect(_shown('chat'), findsOneWidget);

        await tester.tap(_shown('Try again'));
        await import.frames();
        import.client.fail(const RereadRefused());
        await tester.pumpAndSettle();
        expect(
          _shown("This photo can't be read again anymore"),
          findsOneWidget,
        );
        expect(_shown('Read again'), findsNothing);
        expect(_shown('Try again'), findsNothing);
        await import.close();
      },
    );

    testWidgets(
      'once the month is used up the button under the photo is faint over why, and the cards have only writing',
      (tester) async {
        final import = await open(tester, available: const <String>{}, left: 0);
        expect(_shown('Read again'), findsNothing);
        expect(_shown('Type it in'), findsOneWidget);
        final why = _shown(
          "You have used up this month's rereads\nAvailable again on January 1",
        );
        expect(why, findsOneWidget, reason: 'the panel says it too');
        await import.tap(_shown('Original photo'));
        expect(tester.widget<AppButton>(underPhoto).onPressed, isNull);
        expect(
          find.descendant(of: find.byType(RereadFooter), matching: why),
          findsOneWidget,
        );
        await import.close();
      },
    );

    testWidgets('while it is closed nothing says so', (tester) async {
      final import = await _Import.open(tester);
      await import.refinable({'chat': 'cat'});
      await import.tap(_shown('Original photo'));
      expect(find.byType(PhotoViewer), findsOneWidget);
      expect(underPhoto, findsNothing);
      await import.close();
    });
  });

  group('making more of a photo not read whole', () {
    const note = UnreadPlace(line: 'a note', kind: 'note');

    /// Takes two photos, refining open for both, the second holding [unread].
    Future<_Import> open(
      WidgetTester tester, {
      List<UnreadPlace> unread = const [],
      RereadAllowance? rereads,
    }) async {
      final import = await _Import.open(tester);
      import.refiner.standing = (
        open: true,
        notes: false,
        setLimit: 10,
        used: 0,
      );
      import.client.rereads = rereads;
      await import.pickSeveral(2);
      import.calls(0).setId = 'first';
      import.calls(1)
        ..setId = 'second'
        ..unread = unread;
      await import.answerCall(0, {'chat': 'cat'});
      await import.answerCall(1, {'chien': 'dog'});
      await tester.pumpAndSettle();
      return import;
    }

    /// Closes the screen and opens it again, then does the same after the app
    /// was closed, and expects [more] each time.
    Future<void> expectKept(
      WidgetTester tester,
      _Import import,
      Matcher more,
    ) async {
      expect(_shown('Shorter'), findsOneWidget);
      expect(_shown('More'), more);
      await import.back();
      await import.reopen();
      await tester.pumpAndSettle();
      expect(_shown('More'), more, reason: 'the screen opened again');
      await import.close();

      final next = await _Import.open(
        tester,
        restoring: import.store,
        standing: import.refiner.standing,
      );
      await next.reopen();
      await tester.pumpAndSettle();
      expect(_shown('Shorter'), findsOneWidget);
      expect(_shown('More'), more, reason: 'the app opened again');
      await next.close();
    }

    testWidgets('it is offered where every photo was read whole', (
      tester,
    ) async {
      final import = await open(tester);
      await expectKept(tester, import, findsOneWidget);
    });

    testWidgets('one photo of several with a place not read takes it away', (
      tester,
    ) async {
      final import = await open(tester, unread: const [note]);
      await expectKept(tester, import, findsNothing);
    });

    testWidgets('a photo read again takes it away', (tester) async {
      final import = await open(
        tester,
        rereads: (
          open: true,
          leftMonth: 10,
          done: const <String>{},
          available: const {'first'},
        ),
      );
      expect(_shown('More'), findsOneWidget);
      await import.tap(_shown('Original photo'));
      await import.tap(_shown('Read again'));
      import.client.answer({'lapin': 'rabbit'});
      await tester.pumpAndSettle();
      expect(_shown('More'), findsNothing);
      await import.tap(_shown('Undo'));
      await expectKept(tester, import, findsNothing);
    });

    testWidgets(
      'it stays away once a place not read is gone by reading again',
      (tester) async {
        final import = await open(
          tester,
          unread: const [note],
          rereads: (
            open: true,
            leftMonth: 10,
            done: const <String>{},
            available: const {'second'},
          ),
        );
        await import.tap(_shown('Read again'));
        import.client.answer({'lapin': 'rabbit'});
        await tester.pumpAndSettle();
        expect(import.imports.job!.listed.last.unread, isEmpty);
        await expectKept(tester, import, findsNothing);
      },
    );
  });

  group('a photo with writing not read', () {
    const note = UnreadPlace(line: 'a note', kind: 'note');
    final l10n = lookupAppLocalizations(const Locale('en'));
    const nothing =
        'Retake it so the writing is clear, or write the cards yourself';

    /// Takes [count] photos, refining open, those at [unread] holding a place
    /// not read, each giving a card.
    Future<_Import> open(
      WidgetTester tester, {
      required int count,
      required Set<int> unread,
      RereadAllowance? rereads,
    }) async {
      final import = await _Import.open(tester);
      import.refiner.standing = (
        open: true,
        notes: false,
        setLimit: 10,
        used: 0,
      );
      import.client.rereads = rereads;
      if (count == 1) {
        await import.shoot();
      } else {
        await import.pickSeveral(count);
      }
      // Three are read at once, so each is named as it is sent.
      for (var i = 0; i < count; i++) {
        import.calls(i)
          ..setId = 'set$i'
          ..unread = unread.contains(i) ? const [note] : const [];
        await import.answerCall(i, {'w$i': 'm$i'});
      }
      await tester.pumpAndSettle();
      return import;
    }

    testWidgets('no card of one photo says it was not read, and what to do', (
      tester,
    ) async {
      final import = await _Import.open(tester);
      await import.shoot();
      import.client.fail(const NoCardsFound(unread: [note]));
      await tester.pumpAndSettle();

      expect(_shown("Couldn't read this photo"), findsOneWidget);
      expect(
        find.bySemanticsLabel("$nothing\nIt didn't use up a photo"),
        findsOneWidget,
      );
      expect(_shown(l10n.nothingToLearnTitle), findsNothing);
      await import.close();
    });

    testWidgets('a new note with photos not to be read names no other way '
        'to add cards', (tester) async {
      final import = await _Import.open(tester, deck: (_) => null);
      await import.shoot();
      import.client.fail(const ExtractionUnavailable());
      await tester.pumpAndSettle();

      expect(_shown("Can't make cards from photos right now."), findsOneWidget);
      await import.close();
    });

    testWidgets('no card of a photo for a new note asks for none to be '
        'typed, having no way to', (tester) async {
      final import = await _Import.open(tester, deck: (_) => null);
      await import.shoot();
      import.client.fail(const NoCardsFound(unread: [note]));
      await tester.pumpAndSettle();

      expect(
        find.bySemanticsLabel(
          "Retake it so the writing is clear\nIt didn't use up a photo",
        ),
        findsOneWidget,
      );
      expect(_shown('Enter by hand'), findsNothing);
      await import.close();
    });

    testWidgets('one of several that gave no card says so in its notice', (
      tester,
    ) async {
      final import = await _Import.open(tester);
      await import.pickSeveral(2);
      await import.answerCall(0, {'chat': 'cat'});
      import.calls(1).answer.completeError(const NoCardsFound(unread: [note]));
      await tester.pumpAndSettle();

      // Nothing on the notice writes a card, so it asks for none.
      expect(_shown('Retake it so the writing is clear'), findsOneWidget);
      expect(_shownContaining('write the cards'), findsNothing);
      expect(_shownContaining('Unread writing in'), findsNothing);
      await import.close();
    });

    testWidgets('a single photo has its panel and no line over it', (
      tester,
    ) async {
      final import = await open(tester, count: 1, unread: const {0});

      expect(_shown(l10n.unreadPlaces(1)), findsOneWidget);
      expect(_shownContaining('Unread writing in'), findsNothing);
      await import.close();
    });

    testWidgets(
      'one line over several photos names them and goes to the first panel',
      (tester) async {
        final import = await open(tester, count: 6, unread: const {4, 5});
        // Wide enough to name both in the tests' font, and short enough that
        // the panel starts out of sight.
        tester.view.physicalSize = const Size(800, 640);
        await tester.pumpAndSettle();
        expect(_shown('Unread writing in photos: 5, 6'), findsOneWidget);
        expect(_shown(l10n.unreadPlaces(1)), findsNothing);

        await import.tap(_shown('Unread writing in photos: 5, 6'));

        expect(_shown(l10n.unreadPlaces(1)).hitTestable(), findsWidgets);
        expect(
          _shown('Photo 5').hitTestable(),
          findsOneWidget,
          reason: 'its heading says which photo this is',
        );
        await import.close();
      },
    );

    testWidgets('the line opens a collapsed group, and goes once all are '
        'written', (tester) async {
      final import = await open(tester, count: 2, unread: const {1});
      tester.view.physicalSize = const Size(800, 1400);
      await tester.pumpAndSettle();
      await import.tap(find.bySemanticsLabel('Photo 2, 1 card'));
      expect(_shown('w1'), findsNothing);

      await import.tap(_shown('Unread writing in photos: 2'));
      expect(_shown('w1'), findsOneWidget);

      await import.tap(_shown('Type it in'));
      await tester.enterText(find.byType(TextField), 'a word');
      await tester.pump();
      await import.tap(_shown('Make cards'));
      import.refiner.calls.single.answer.complete(
        Refinement(
          added: [
            (from: null, cells: [TextCell.literal(front: 'a', back: 'b')]),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(import.imports.job!.listed.last.unread, isEmpty);
      expect(_shownContaining('Unread writing in'), findsNothing);
      await import.close();
    });

    testWidgets('where the numbers have no room the rest are counted', (
      tester,
    ) async {
      final import = await open(
        tester,
        count: 6,
        unread: const {0, 1, 2, 3, 4, 5},
      );
      tester.view.physicalSize = const Size(360, 1400);
      await tester.pumpAndSettle();

      final line = _shownContaining('Unread writing in photos: 1');
      expect(line, findsOneWidget);
      expect(_shownContaining('more'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Unread writing in photos: 1, 2, 3, 4, 5, 6'),
        findsOneWidget,
        reason: 'a screen reader hears them all',
      );
      await import.close();
    });

    for (final (name, done, says) in [
      ('used up, its panel says when there are more', <String>{}, true),
      ('read again already, its panel says nothing of it', {'set0'}, false),
    ]) {
      testWidgets('with the rereads $name', (tester) async {
        final import = await open(
          tester,
          count: 1,
          unread: const {0},
          rereads: (open: true, leftMonth: 0, done: done, available: const {}),
        );
        final usedUp =
            "${l10n.rereadUsedUpMonth}\n${l10n.photosBackOn(DateTime(2027))}";

        expect(_shown(usedUp), says ? findsOneWidget : findsNothing);
        expect(_shown('Read again'), findsNothing);
        expect(_shown('Type it in'), findsOneWidget);
        await import.close();
      });
    }
  });

  group('photo source', () {
    testWidgets(
      'nothing is taken before the import starts, and its retake asks again where the photo comes from',
      (tester) async {
        final import = await _Import.open(tester);
        expect((import.photos.cameraCalls, import.photos.libraryCalls), (0, 0));

        await import.extract({'a': '1'});
        expect(_shown('Choose another photo'), findsNothing);
        await import.retake();
        expect((import.photos.cameraCalls, import.photos.libraryCalls), (2, 0));
        await import.close();
      },
    );

    testWidgets('from the album, the retake picks from it again', (
      tester,
    ) async {
      final import = await _Import.open(tester);
      await import.pick();
      import.client.answer({'a': '1'});
      await tester.pumpAndSettle();

      expect(_shown('Choose another photo'), findsNothing);
      await import.retake();
      expect((import.photos.cameraCalls, import.photos.libraryCalls), (0, 2));
      expect(_shown('Making your cards'), findsOneWidget);
      await import.close();
    });

    testWidgets(
      'in Korean, an album photo\'s retake reads "다른 사진 고르기" on its failure and under the list\'s ⋯ (#638)',
      (tester) async {
        final ko = lookupAppLocalizations(const Locale('ko'));
        final import = await _Import.open(
          tester,
          locale: const Locale('ko'),
          before: (import) =>
              import.photos.libraryFailure = const PhotoUnreadable('heic'),
        );

        await import.start(PhotoOrigin.album);
        expect(_shown(ko.photoUnreadable), findsOneWidget);
        expect(_shown('다른 사진 고르기'), findsOneWidget);
        expect(_shown('다시 선택'), findsNothing);

        import.photos.libraryFailure = null;
        await import.retake('다른 사진 고르기');
        import.client.answer({'a': '1'});
        await tester.pumpAndSettle();
        await import.tap(find.byTooltip(ko.importActions));
        expect(_shown('다른 사진 고르기'), findsOneWidget);
        expect(_shown('다시 선택'), findsNothing);
        await import.close();
      },
    );

    for (final (source, calls) in [
      ('Take photo', (1, 0)),
      ('Choose from album', (0, 1)),
    ]) {
      testWidgets('"$source" sends its photo, then reviews the cards', (
        tester,
      ) async {
        final import = await _Import.open(tester);

        await (source == 'Take photo' ? import.shoot() : import.pick());

        expect((import.photos.cameraCalls, import.photos.libraryCalls), calls);
        expect(_shown('Making your cards'), findsOneWidget);
        expect(import.client.calls.single.photo.bytes, testPhoto.bytes);
        import.client.answer({'chien': 'dog'});
        await tester.pumpAndSettle();
        expect(_made, findsOneWidget);
        await import.close();
      });
    }

    for (final cancel in ['the camera', 'the album']) {
      testWidgets(
        'cancelling $cancel returns to where the user was, with nothing opened or sent',
        (tester) async {
          final import = await _Import.open(
            tester,
            before: (import) => import.photos
              ..cameraPhoto = null
              ..libraryPhoto = null,
          );

          switch (cancel) {
            case 'the camera':
              await import.start(PhotoOrigin.camera);
              expect(import.photos.cameraCalls, 1);
            case _:
              await import.start(PhotoOrigin.album);
              expect(import.photos.libraryCalls, 1);
          }

          expect(import.hasPopped, isTrue);
          expect(import.popped, isNull);
          expect(_shown('open'), findsOneWidget);
          expect(find.byType(FilledButton), findsNothing, reason: 'no failure');
          expect(import.client.calls, isEmpty);
          await import.close();
        },
      );
    }

    for (final (source, origin) in [
      ('the camera', PhotoOrigin.camera),
      ('the album', PhotoOrigin.album),
    ]) {
      testWidgets(
        'a refused permission behind $source says so with a way to Settings, where an unreadable photo has none',
        (tester) async {
          final import = await _Import.open(
            tester,
            before: (import) => import.photos
              ..cameraFailure = const PhotoAccessDenied('denied')
              ..libraryFailure = const PhotoAccessDenied('denied'),
          );

          await import.start(origin);

          expect(
            _shown(
              "The app isn't allowed to use the camera or your photos. Allow it in Settings.",
            ),
            findsOneWidget,
          );
          expect(_shown('Try again'), findsNothing);
          await import.tap(_shown('Open Settings'));
          expect(import.photos.settingsCalls, 1);
          expect(
            _shown("Couldn't open Settings. Allow it in the Settings app."),
            findsNothing,
          );

          // Control: a failure other than a refusal, through the same retake.
          import.photos
            ..cameraFailure = const PhotoUnreadable('heic')
            ..libraryFailure = const PhotoUnreadable('heic');
          await import.tap(_shown('Choose another photo'));
          await import.tap(_shown(import._sourceLabel));
          expect(
            _shown("Couldn't read this photo. Choose another one."),
            findsOneWidget,
          );
          expect(_shown('Open Settings'), findsNothing);
          expect(_shown('Choose another photo'), findsOneWidget);
          expect(import.client.calls, isEmpty);
          await import.close();
        },
      );
    }

    testWidgets('Settings that do not open say so in a snack bar', (
      tester,
    ) async {
      final import = await _Import.open(
        tester,
        before: (import) => import.photos
          ..cameraFailure = const PhotoAccessDenied('denied')
          ..settingsOpen = false,
      );
      await import.start(PhotoOrigin.camera);

      await import.tap(_shown('Open Settings'));

      expect(
        _shown("Couldn't open Settings. Allow it in the Settings app."),
        findsOneWidget,
      );
      await import.close();
    });

    testWidgets(
      'a device without a camera says so, and its retake picks from the album, as later retakes do',
      (tester) async {
        final import = await _Import.open(
          tester,
          before: (import) =>
              import.photos.cameraFailure = const CameraUnavailable('none'),
        );

        await import.start(PhotoOrigin.camera);
        expect(
          _shown("Couldn't open the camera. Choose a photo from your album."),
          findsOneWidget,
        );
        expect(_shown('Open Settings'), findsNothing);
        expect(_shown('Choose another photo'), findsNothing);
        import.origin = PhotoOrigin.album;
        await import.retake('Choose from album');

        expect(import.photos.libraryCalls, 1);
        expect(import.client.calls.single.photo.bytes, testPhoto.bytes);
        import.client.answer({'a': '1'});
        await tester.pumpAndSettle();
        await import.openActions();
        expect(_shown('Choose another photo'), findsOneWidget);
        await import.close();
      },
    );
  });

  group('extracting', () {
    testWidgets('shows the photo, the progress and the privacy note', (
      tester,
    ) async {
      final import = await _Import.open(tester);

      await import.shoot();

      expect(_shown('Making your cards'), findsOneWidget);
      expect(
        tester.widget<Mascot>(find.byType(Mascot)).expression,
        MascotExpression.thinking,
      );
      expect(find.bySemanticsLabel('Your photo'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(
        _shown(
          "Your photo is used only to make cards and isn't kept on the server",
        ),
        findsOneWidget,
      );
      await import.close();
    });

    testWidgets('cancel aborts the request and returns to where the user was', (
      tester,
    ) async {
      final import = await _Import.open(tester);
      await import.shoot();
      final call = import.client.calls.single;

      await import.tap(_shown('Cancel'));

      expect(call.cancelled, isTrue);
      expect(import.hasPopped, isTrue);
      expect(import.popped, isNull);
      expect(_shown('open'), findsOneWidget);
      // A late answer to the cancelled request is ignored.
      call.answer.complete([
        const CandidateCard(front: 'a', answer: 'b', topic: 'Page'),
      ]);
      await tester.pumpAndSettle();
      expect(_shown('Made 1 card'), findsNothing);
      expect(_shown('open'), findsOneWidget);
      await import.close();
    });

    testWidgets(
      'leaving the screen while extracting keeps reading, and its cards wait in the job',
      (tester) async {
        final import = await _Import.open(tester);
        await import.shoot();
        final call = import.client.calls.single;

        await import.back();
        expect(import.hasPopped, isTrue);
        expect(call.cancelled, isFalse);
        import.client.answer({'chat': 'cat'});
        await tester.pumpAndSettle();
        expect(import.imports.job?.list?.cardCount, 1);
        await import.close();
      },
    );
  });

  group('list', () {
    /// A word-book page of two topics: a word of two senses with its
    /// pronunciation and a synonym, a word of one, and a phrase with no part
    /// of speech.
    final words = [
      const CandidateCard(
        front: 'face',
        answer: '[동] 직면하다, 마주하다\n[명] 표면, 겉면',
        kind: CardKind.vocabulary,
        senses: [
          CardSense(
            labels: [PartOfSpeechLabel(PartOfSpeech.verb, '동')],
            meaning: '직면하다, 마주하다',
          ),
          CardSense(
            labels: [PartOfSpeechLabel(PartOfSpeech.noun, '명')],
            meaning: '표면, 겉면',
          ),
        ],
        pronunciation: "['feis]",
        extras: [Extra(label: '유의어', text: 'confront')],
        topic: '최빈출 단어',
      ),
      word(
        front: 'include',
        meaning: '포함하다',
        partOfSpeech: '[동]',
        topic: '최빈출 단어',
      ),
      word(front: 'in addition', meaning: '~뿐만 아니라', topic: '빈출 숙어'),
    ];

    /// A notes page: two rules and an identify card of their topic.
    const notes = [
      CandidateCard(front: '양성모음', answer: 'ㅏ ㅗ ㅑ ㅛ', topic: '모음조화'),
      CandidateCard(front: '음성모음', answer: 'ㅓ ㅜ ㅡ', topic: '모음조화'),
      CandidateCard(
        front: "'아름다운 꽃'의 '아'",
        answer: '양성모음 — ㅏ',
        type: CardType.identify,
        topic: '모음조화',
      ),
    ];

    testWidgets(
      'a word page counts the cards made and shows the deck, each topic with its count, and each row included with its senses one per line',
      (tester) async {
        final import = await _Import.open(tester);
        await import.extractCards(words);

        expect(_shown('Made 3 cards'), findsOneWidget);
        expect(_shown('Adds to the note French'), findsOneWidget);
        expect(_shown('최빈출 단어 2'), findsOneWidget);
        expect(_shown('빈출 숙어 1'), findsOneWidget);
        expect(_shown('face'), findsOneWidget);
        expect(_shown('[동]직면하다, 마주하다\n[명]표면, 겉면'), findsOneWidget);
        expect(_shown('~뿐만 아니라'), findsOneWidget, reason: 'no label');
        for (final front in ['face', 'include', 'in addition']) {
          expect(import.included(front), isTrue, reason: front);
        }
        expect(_shown('Add 3 cards'), findsOneWidget);
        expect(find.byType(Switch), findsNothing);
        expect(_shown('Next'), findsNothing, reason: 'no choice screen');
        await import.close();
      },
    );

    testWidgets(
      'a notes page counts the cards made, its rules front to back and its identify cards in their own section, left out',
      (tester) async {
        final import = await _Import.open(tester);
        await import.extractCards(notes);

        expect(_shown('Made 3 cards'), findsOneWidget);
        expect(_shown('모음조화 2'), findsOneWidget);
        expect(_shown('Identify · 모음조화 1'), findsOneWidget);
        expect(import.included('양성모음'), isTrue);
        expect(import.included("'아름다운 꽃'의 '아'"), isFalse);
        expect(_shown('Add 2 cards'), findsOneWidget);

        await import.putBack("'아름다운 꽃'의 '아'");
        await import.tap(_shown('Add 3 cards'));
        expect(await import.cards(import.french), [
          ('양성모음', 'ㅏ ㅗ ㅑ ㅛ', CardSource.import),
          ('음성모음', 'ㅓ ㅜ ㅡ', CardSource.import),
          ("'아름다운 꽃'의 '아'", '양성모음 — ㅏ', CardSource.import),
        ]);
        await import.close();
      },
    );

    testWidgets(
      'a row left out is put back by its button, and only the rows included are added',
      (tester) async {
        final import = await _Import.open(tester);
        await import.extractCards(words);

        await import.leaveOut('include');
        expect(import.included('include'), isFalse);
        expect(_shown('Add 2 cards'), findsOneWidget);
        await import.leaveOut('in addition');
        await import.putBack('in addition');
        expect(import.included('in addition'), isTrue, reason: 'put back');

        await import.tap(_shown('Add 2 cards'));
        expect(await import.cards(import.french), [
          ('face', '[동] 직면하다, 마주하다 / [명] 표면, 겉면', CardSource.import),
          ('in addition', '~뿐만 아니라', CardSource.import),
        ]);
        await import.close();
      },
    );

    testWidgets('a swipe left leaves a row out, and a short drag does not', (
      tester,
    ) async {
      final import = await _Import.open(tester);
      await import.extract({'chien': 'dog', 'chat': 'cat'});

      await import.swipe('chien', -30);
      expect(import.included('chien'), isTrue, reason: 'control: short');
      await import.swipe('chien', -600);
      expect(import.included('chien'), isFalse);
      expect(_shown('chien'), findsOneWidget, reason: 'still listed');
      expect(_shown('Add 1 card'), findsOneWidget);
      // A swipe does not put it back; its button does.
      await import.swipe('chien', -600);
      expect(import.included('chien'), isFalse);
      await import.putBack('chien');
      expect(import.included('chien'), isTrue);
      await import.close();
    });

    testWidgets(
      "the menu's direction turns a section's cards to meaning → word, or makes both, counting each card",
      (tester) async {
        final import = await _Import.open(tester);
        await import.extractCards(words);

        await import.menu('빈출 숙어');
        expect(find.byType(MenuItemButton), findsNWidgets(6));
        await import.pickItem('Meaning on the front');
        expect(await import.formHas('빈출 숙어', 'Meaning on the front'), isTrue);
        expect(_shown('Add 3 cards'), findsOneWidget);

        await import.menu('최빈출 단어');
        await import.pickItem('Both ways');
        expect(await import.formHas('최빈출 단어', 'Both ways'), isTrue);
        expect(_shown('Add 5 cards'), findsOneWidget);

        await import.tap(_shown('Add 5 cards'));
        expect(await import.cards(import.french), [
          ('face', '[동] 직면하다, 마주하다 / [명] 표면, 겉면', CardSource.import),
          ('[동] 직면하다, 마주하다\n[명] 표면, 겉면', 'face', CardSource.import),
          ('include', '[동] 포함하다', CardSource.import),
          ('[동] 포함하다', 'include', CardSource.import),
          ('~뿐만 아니라', 'in addition', CardSource.import),
        ]);
        await import.close();
      },
    );

    testWidgets(
      'first meaning only and the part of speech change what a section shows and saves',
      (tester) async {
        final import = await _Import.open(tester);
        await import.extractCards(words);

        await import.menu('최빈출 단어');
        await import.pickItem('First meaning only');
        expect(_shown('[동]직면하다, 마주하다'), findsOneWidget);
        await import.menu('최빈출 단어');
        await import.pickItem('Show labels');
        expect(_shown('직면하다, 마주하다'), findsOneWidget);
        expect(_shown('[동]직면하다, 마주하다'), findsNothing);

        await import.tap(_shown('Add 3 cards'));
        expect((await import.cards(import.french)).take(2).toList(), [
          ('face', '직면하다, 마주하다', CardSource.import),
          ('include', '포함하다', CardSource.import),
        ]);
        await import.close();
      },
    );

    testWidgets(
      'pronunciation and extras are offered only where the page prints them, and off until chosen',
      (tester) async {
        final import = await _Import.open(tester);
        await import.extractCards(words);
        const pronunciation = "[동]직면하다, 마주하다\n[명]표면, 겉면\n['feis]";
        expect(_shown(pronunciation), findsNothing);

        await import.menu('빈출 숙어');
        expect(
          widgetWithShownText(MenuItemButton, 'Show pronunciation'),
          findsNothing,
        );
        expect(
          widgetWithShownText(MenuItemButton, 'Show synonyms and more'),
          findsNothing,
        );
        await tester.tapAt(Offset.zero);
        await tester.pumpAndSettle();

        await import.menu('최빈출 단어');
        await import.pickItem('Show pronunciation');
        expect(_shown(pronunciation), findsOneWidget);
        await import.menu('최빈출 단어');
        await import.pickItem('Show synonyms and more');
        expect(_shown('$pronunciation\n유의어 confront'), findsOneWidget);
        await import.close();
      },
    );

    testWidgets("a note section's menu swaps front and back", (tester) async {
      final import = await _Import.open(tester);
      await import.extractCards(notes);

      await import.menu('모음조화');
      expect(
        widgetWithShownText(MenuItemButton, 'Meaning on the front'),
        findsNothing,
      );
      await import.pickItem('Swap front and back');

      await import.tap(_shown('Add 2 cards'));
      expect(await import.cards(import.french), [
        ('ㅏ ㅗ ㅑ ㅛ', '양성모음', CardSource.import),
        ('ㅓ ㅜ ㅡ', '음성모음', CardSource.import),
      ]);
      await import.close();
    });

    testWidgets(
      'a table row shows it whole and filled, opens no edit sheet, saves a 글 of its name and its 표 with no filled-text back, and its section offers no swap',
      (tester) async {
        const table = TableContent(
          columns: ['구분', '높임', '낮춤'],
          rows: [
            ['2인칭', '당신', '너'],
          ],
          blanks: [(row: 0, column: 1), (row: 0, column: 2)],
        );
        final import = await _Import.open(tester);
        await import.extractCards(const [
          CandidateCard(
            front: '인칭 대명사',
            answer: '구분 | 높임 | 낮춤\n2인칭 | 당신 | 너',
            type: CardType.table,
            topic: '대명사',
            wholeFront: [TextContent('인칭 대명사'), table],
          ),
          CandidateCard(front: '양성모음', answer: 'ㅏ ㅗ', topic: '모음조화'),
        ]);

        final whole = import.row('인칭 대명사');
        expect(blanksUnder(whole), {'당신': true, '너': true});
        expect(
          find.bySemanticsLabel(RegExp('^인칭 대명사. 구분, 높임, 낮춤. 2인칭, ')),
          findsOneWidget,
        );
        await import.tap(_shown('인칭 대명사'));
        expect(_shown('Edit card'), findsNothing);
        // Control: the plain note's row opens the sheet.
        await import.tap(_shown('양성모음'));
        expect(_shown('Edit card'), findsOneWidget);
        await tester.tapAt(Offset.zero);
        await tester.pumpAndSettle();

        await import.menu('대명사');
        expect(
          widgetWithShownText(MenuItemButton, 'Swap front and back'),
          findsNothing,
        );
        // Control: the menu is open, with its other item.
        expect(
          widgetWithShownText(MenuItemButton, 'Leave out this group'),
          findsOneWidget,
        );
        await tester.tapAt(Offset.zero);
        await tester.pumpAndSettle();

        await import.tap(_shown('Add 2 cards'));
        final saved = (await tester.runAsync(
          () => import.repository.listCards(import.french.id),
        ))!;
        final card = saved.firstWhere(
          (card) => card.front.any((block) => block is TableContent),
        );
        expect(card.front, [const TextContent('인칭 대명사', markup: true), table]);
        expect(card.back, isEmpty);
        expect(card.cells, const [TextCell(front: '인칭 대명사'), BlankCell(table)]);
        await import.close();
      },
    );

    testWidgets(
      "the menu's last item leaves out every row of a section, then includes them",
      (tester) async {
        final import = await _Import.open(tester);
        await import.extractCards(words);

        await import.menu('최빈출 단어');
        await import.pickItem('Leave out this group');
        expect(import.included('face'), isFalse);
        expect(import.included('include'), isFalse);
        expect(import.included('in addition'), isTrue, reason: 'control');
        expect(_shown('Add 1 card'), findsOneWidget);

        await import.menu('최빈출 단어');
        await import.pickItem('Include this group');
        expect(import.included('face'), isTrue);
        expect(_shown('Add 3 cards'), findsOneWidget);
        await import.close();
      },
    );

    testWidgets(
      'a row the deck holds starts left out, marked, and merges into its card when put back',
      (tester) async {
        final import = await _Import.open(tester, french: {'chat': 'cat'});
        await import.extract({'chat': 'talk', 'chien': 'dog'});

        expect(import.included('chat'), isFalse);
        expect(_shown('Already in the note'), findsOneWidget);
        expect(import.included('chien'), isTrue, reason: 'control');

        await import.putBack('chat');
        await import.tap(_shown('Add 2 cards'));
        expect(await import.cards(import.french), [
          ('chat', 'cat / talk', CardSource.manual),
          ('chien', 'dog', CardSource.import),
        ]);
        await import.close();
      },
    );

    testWidgets(
      'the deck name opens the deck chooser, and another deck decides again which rows it holds',
      (tester) async {
        final import = await _Import.open(tester, french: {'chat': 'cat'});
        await import.extract({'chat': 'talk', 'chien': 'dog'});
        expect(import.included('chat'), isFalse);

        await import.tap(_shown('Adds to the note French'));
        expect(_shown('Add to'), findsOneWidget);
        // Each row is a name alone; the one icon is the chosen deck's check.
        expect(
          find.descendant(
            of: find.byType(AppListRow),
            matching: find.byType(AppIcon),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: widgetWithShownText(AppListRow, 'French'),
            matching: find.byType(AppIcon),
          ),
          findsOneWidget,
        );
        expect(widgetWithShownText(AppListRow, 'New note'), findsOneWidget);
        await import.tap(_shown('Spanish'));
        expect(import.included('chat'), isTrue);
        expect(_shown('Already in the note'), findsNothing);
        await import.tap(_shown('Add 2 cards'));

        expect(await import.cards(import.spanish), [
          ('chat', 'talk', CardSource.import),
          ('chien', 'dog', CardSource.import),
        ]);
        expect((import.popped! as PhotoImportSaved).deck.id, import.spanish.id);
        // An existing deck keeps its look: no 노트 꾸미기 on the way.
        expect(_shown('Customize note'), findsNothing);
        await import.close();
      },
    );

    testWidgets(
      'the line names what was last chosen, a new note too, also once the screen is left and opened again',
      (tester) async {
        final import = await _Import.open(tester);
        await import.extract({'chien': 'dog'});

        for (final (from, to, line) in [
          ('Adds to the note French', 'Spanish', 'Adds to the note Spanish'),
          ('Adds to the note Spanish', 'New note', 'Adds to New note'),
          ('Adds to New note', 'French', 'Adds to the note French'),
          ('Adds to the note French', 'New note', 'Adds to New note'),
        ]) {
          await import.tap(_shown(from));
          await import.tap(_shown(to));
          expect(_shown(line), findsOneWidget, reason: 'chose $to');
        }

        await import.back();
        await import.reopen();
        expect(_shown('Adds to New note'), findsOneWidget);
        await import.close();
      },
    );

    testWidgets('a new deck is named when saving, and created only then', (
      tester,
    ) async {
      final import = await _Import.open(tester, deck: (_) => null);
      await import.extract({'chien': 'dog', 'chat': 'cat'});
      expect(_shown('Adds to New note'), findsOneWidget);
      expect(await import.deckNames(), ['French', 'Spanish']);

      await import.tap(_shown('Add 2 cards'));
      await tester.enterText(find.byType(TextField), 'Page 12');
      await import.tap(_shown('Create'));

      // 노트 꾸미기 follows the naming, as for a deck made by hand, and the
      // cover tapped is stored on the new deck.
      expect(_shown('Customize note'), findsOneWidget);
      expect(import.hasPopped, isFalse);
      final snail = find.bySemanticsLabel('Snail');
      await tester.ensureVisible(snail);
      await import.tap(snail);

      expect(await import.deckNames(), ['French', 'Page 12', 'Spanish']);
      expect((await import.deck('Page 12')).icon, chosenCoverKey(Cover.snail));
      expect(await import.cards((import.popped! as PhotoImportSaved).deck), [
        ('chien', 'dog', CardSource.import),
        ('chat', 'cat', CardSource.import),
      ]);
      await import.close();
    });

    testWidgets(
      'while the cards are saved nothing leaves the screen, which closes alone once they are',
      (tester) async {
        final import = await _Import.open(tester);
        await import.extract({'chat': 'cat', 'chien': 'dog'});
        final hold = import.repository.hold = Completer();
        await tester.tap(_shown('Add 2 cards'));
        await import.frames();
        await tester.binding.handlePopRoute();
        await import.frames();
        await tester.tap(find.byTooltip('Close'), warnIfMissed: false);
        await import.frames();
        expect(import.hasPopped, isFalse);
        expect(_shown('chat'), findsOneWidget);
        expect(_shown('Discard the cards found?'), findsNothing);

        hold.complete();
        await tester.pumpAndSettle();
        expect(import.popped, isA<PhotoImportSaved>());
        expect(_shown('open'), findsOneWidget, reason: 'the screen below');
        expect(import.repository.addCalls, 1);
        expect(await import.cards(import.french), hasLength(2));
        await import.close();
      },
    );

    testWidgets("the actions' raised button ends on the screen's gutter", (
      tester,
    ) async {
      final import = await _Import.open(tester);
      await import.refinable({'chat': 'cat'});
      final button = tester.getRect(find.byType(RaisedIconButton));
      final screen = tester.getRect(find.byType(Scaffold).last);
      expect(screen.right - button.right, AppSpace.gutter);
      expect(
        button.left,
        greaterThan(tester.getRect(find.byType(SourcePhotosLink)).right),
      );
      await import.close();
    });

    testWidgets(
      'while the cards are saved nothing on their screen opens, changes them or refines them',
      (tester) async {
        final import = await _Import.open(tester);
        await import.refinable({'chat': 'cat', 'chien': 'dog'});
        await tester.tap(_shown('Shorter'));
        await import.frames();
        import.refiner.calls.last.answer.complete(
          Refinement(
            changed: {
              0: [TextCell.literal(front: 'chat', back: 'a cat')],
            },
          ),
        );
        await tester.pumpAndSettle();
        final asked = import.refiner.calls.length;
        final hold = import.repository.hold = Completer();
        await tester.tap(_shown('Add 2 cards'));
        await import.frames();
        for (final control in [
          _shown('Original photo'),
          find.byTooltip('Photo actions'),
          _shown('Adds to the note French'),
          _shown('Shorter'),
          _shown('More'),
          _shown('Ask'),
          _shown('Undo'),
          _shown('chat'),
        ]) {
          expect(control, findsOneWidget);
          await tester.tap(control, warnIfMissed: false);
          await import.frames();
          expect(
            ModalRoute.of(tester.element(_shown('chat')))!.isCurrent,
            isTrue,
            reason: '$control',
          );
          expect(find.byType(MenuItemButton), findsNothing);
        }
        expect(import.refiner.calls, hasLength(asked));
        expect(_shown('a cat'), findsOneWidget, reason: 'not undone');

        hold.complete();
        await tester.pumpAndSettle();
        expect(import.popped, isA<PhotoImportSaved>());
        expect(_shown('open'), findsOneWidget, reason: 'the screen below');
        await import.close();
      },
    );

    testWidgets(
      'what stands over the screen once the cards are saved closes with it',
      (tester) async {
        final import = await _Import.open(tester);
        await import.extract({'chat': 'cat'});
        final hold = import.repository.hold = Completer();
        await tester.tap(_shown('Add 1 card'));
        await import.frames();
        final navigator = Navigator.of(tester.element(_shown('chat')));
        unawaited(
          navigator.push(
            MaterialPageRoute<void>(builder: (_) => const Text('over')),
          ),
        );
        await import.frames();
        expect(find.text('over'), findsOneWidget);

        hold.complete();
        await tester.pumpAndSettle();
        expect(import.popped, isA<PhotoImportSaved>());
        expect(find.text('over'), findsNothing);
        expect(_shown('open'), findsOneWidget, reason: 'the screen below');
        await import.close();
      },
    );

    testWidgets(
      'a save that fails in a way not foreseen can be left or tried again',
      (tester) async {
        final import = await _Import.open(tester);
        await import.extract({'chat': 'cat'});
        import.repository.unforeseen = StateError('unforeseen');
        final thrown = <Object>[];
        runZonedGuarded(
          tester.widget<AppButton>(_button('Add 1 card')).onPressed!,
          (error, _) => thrown.add(error),
        );
        await tester.pumpAndSettle();
        expect(thrown, [isA<StateError>()]);
        expect(import.hasPopped, isFalse);

        import.repository.unforeseen = null;
        await import.tap(_shown('Original photo'));
        expect(find.byType(PhotoViewer), findsOneWidget);
        await import.back();
        await import.tap(_shown('Add 1 card'));
        expect(import.popped, isA<PhotoImportSaved>());
        await import.close();
      },
    );

    testWidgets(
      'cards saved into a new deck whose import cannot be deleted close the screen, and an app closed then offers them into that deck, as there already',
      (tester) async {
        final import = await _Import.open(tester, deck: (_) => null);
        await import.extract({'chat': 'cat'});
        import.store.refuseClear = true;
        await import.tap(_shown('Add 1 card'));
        await tester.enterText(find.byType(TextField), 'Italian');
        await import.tap(_shown('Create'));
        await import.back();
        final saved = import.popped;
        expect(saved, isA<PhotoImportSaved>());
        final deck = (saved! as PhotoImportSaved).deck;
        expect(import.imports.job, isNull);

        await import.imports.openFor(null);
        await import.imports.openFor(testUser);
        final again = import.imports.job!;
        expect(again.target, deck.id);
        expect(again.list!.cardCount, 0, reason: 'the deck holds it');
        await import.close();
      },
    );

    testWidgets(
      'dismissing 노트 꾸미기 after a new deck is named stores no cover, and the cards are saved',
      (tester) async {
        final import = await _Import.open(tester, deck: (_) => null);
        await import.extract({'chien': 'dog'});
        await import.tap(_shown('Add 1 card'));
        await tester.enterText(find.byType(TextField), 'Page 13');
        await import.tap(_shown('Create'));
        expect(_shown('Customize note'), findsOneWidget);

        await tester.tapAt(const Offset(20, 20));
        await tester.pumpAndSettle();

        expect(_shown('Customize note'), findsNothing);
        final deck = await import.deck('Page 13');
        expect(deck.icon, isNull);
        expect((import.popped! as PhotoImportSaved).deck.id, deck.id);
        expect(await import.cards(deck), [('chien', 'dog', CardSource.import)]);
        await import.close();
      },
    );

    testWidgets(
      "a section's form is remembered for its deck and topic, and not for another deck or topic",
      (tester) async {
        final import = await _Import.open(tester);
        await import.extractCards(words);
        await import.menu('빈출 숙어');
        await import.pickItem('Meaning on the front');
        await import.tap(_shown('Add 3 cards'));

        await import.extractCards(words);
        expect(await import.formHas('빈출 숙어', 'Meaning on the front'), isTrue);
        expect(await import.formHas('최빈출 단어', 'Word on the front'), isTrue);

        // Saved into Spanish, a form is Spanish's alone.
        await import.menu('최빈출 단어');
        await import.pickItem('Both ways');
        await import.tap(_shown('Adds to the note French'));
        await import.tap(_shown('Spanish'));
        await import.tap(_shown('Add 5 cards'));

        await import.extractCards(words);
        expect(
          await import.formHas('최빈출 단어', 'Both ways'),
          isFalse,
          reason: "French's forms",
        );
        expect(await import.formHas('빈출 숙어', 'Meaning on the front'), isTrue);
        await import.tap(_shown('Adds to the note French'));
        await import.tap(_shown('Spanish'));
        expect(
          await import.formHas('최빈출 단어', 'Both ways'),
          isTrue,
          reason: "Spanish's forms",
        );
        await import.close();
      },
    );

    testWidgets(
      'candidates of one card key on the photo are one row with their senses, and one topic has no heading',
      (tester) async {
        final import = await _Import.open(tester);
        await import.extractCards([
          word(front: 'run', meaning: '달리다', partOfSpeech: '[동]'),
          word(front: 'Run', meaning: '경영하다', partOfSpeech: '[동]'),
        ]);

        expect(_made, findsOneWidget);
        expect(_shown('Page 1'), findsNothing);
        expect(_shown('[동]달리다\n[동]경영하다'), findsOneWidget);
        await import.close();
      },
    );

    testWidgets('with nothing to add, the add button is disabled', (
      tester,
    ) async {
      final import = await _Import.open(tester);
      await import.extract({'a': '1'});

      await import.leaveOut('a');

      final button = tester.widget<FilledButton>(
        widgetWithShownText(FilledButton, 'Add 0 cards'),
      );
      expect(button.onPressed, isNull);
      await import.close();
    });

    testWidgets(
      'retake takes another photo; a cancel keeps the list, a photo replaces it',
      (tester) async {
        final import = await _Import.open(tester);
        await import.extract({'a': '1'});
        await import.leaveOut('a');

        import.photos.cameraPhoto = null;
        await import.openActions();
        await import.tap(_shown('Choose another photo'));
        await import.tap(_shown('Take photo'));
        expect(_made, findsOneWidget);
        expect(import.included('a'), isFalse, reason: 'kept as it was');
        expect(import.client.calls, hasLength(1));

        import.photos.cameraPhoto = testPhoto;
        await import.retake();
        import.client.answer({'b': '2', 'c': '3'});
        await tester.pumpAndSettle();
        expect(_made, findsOneWidget);
        expect(_shown('a'), findsNothing);
        expect(await import.cards(import.french), isEmpty);
        await import.close();
      },
    );

    group('leaving a list that holds cards', () {
      const prompt = 'Discard the cards found?';
      const consequence =
          'The 2 cards found will be lost. Reading the photos again uses '
          'your photo limit again.';

      /// A list of three words, one left out and one edited, so a kept list
      /// shows both.
      Future<_Import> edited(WidgetTester tester) async {
        final import = await _Import.open(tester);
        await import.extract({
          'chat': 'cat',
          'chien': 'dog',
          'cheval': 'horse',
        });
        await import.leaveOut('cheval');
        await import.editFront('chien', 'chiot');
        expect(import.included('cheval'), isFalse);
        expect(_shown('chiot'), findsOneWidget);
        return import;
      }

      Future<void> expectKept(_Import import) async {
        expect(_shown(prompt), findsNothing);
        expect(import.hasPopped, isFalse);
        expect(import.included('cheval'), isFalse, reason: 'its check kept');
        expect(_shown('chiot'), findsOneWidget, reason: 'its edit kept');
      }

      for (final (plan, allowance, words) in [
        (
          'of a day',
          const ExtractionAllowance(
            limit: 30,
            period: LimitPeriod.day,
            used: 1,
          ),
          "today's photo limit",
        ),
        (
          'of a month',
          const ExtractionAllowance(
            limit: 30,
            period: LimitPeriod.month,
            used: 1,
          ),
          "this month's photo limit",
        ),
        (
          'without a limit',
          const ExtractionAllowance(
            limit: null,
            period: LimitPeriod.month,
            used: 1,
          ),
          'your photo limit',
        ),
        ('not known', null, 'your photo limit'),
      ]) {
        testWidgets('on a plan $plan it says $words is used again', (
          tester,
        ) async {
          final import = await _Import.open(
            tester,
            before: (import) => import.client.todayAllowance = allowance,
          );
          await import.extract({'chat': 'cat'});

          await import.tap(find.byTooltip('Close'));

          expect(
            _shown(
              'The 1 card found will be lost. Reading the photos again uses '
              '$words again.',
            ),
            findsOneWidget,
          );
          await import.tap(_shown('Discard'));
          await import.close();
        });
      }

      testWidgets(
        '"Cancel" asks first, its cancel keeps every check and edit, and discarding closes the screen with nothing written',
        (tester) async {
          final import = await edited(tester);

          await import.tap(find.byTooltip('Close'));
          expect(_shown(prompt), findsOneWidget);
          expect(_shown(consequence), findsOneWidget);
          await import.tap(_shown('Cancel').last);
          await expectKept(import);
          expect(import.client.calls, hasLength(1));

          await import.tap(find.byTooltip('Close'));
          await import.tap(_shown('Discard'));
          expect(import.hasPopped, isTrue);
          expect(import.popped, isNull);
          expect(await import.cards(import.french), isEmpty);
          expect(import.imports.job, isNull);
          await import.close();
        },
      );

      testWidgets(
        'the system back leaves without asking, and reopening shows the list with every check and edit',
        (tester) async {
          final import = await edited(tester);

          await import.back();
          expect(_shown(prompt), findsNothing);
          expect(import.hasPopped, isTrue);
          expect(import.imports.job?.list, isNotNull, reason: 'the job stays');

          await import.reopen();
          await expectKept(import);
          expect(import.client.calls, hasLength(1), reason: 'nothing resent');
          await import.close();
        },
      );

      testWidgets(
        'the retake asks first, and its cancel keeps the list and takes no photo',
        (tester) async {
          final import = await edited(tester);

          await import.openActions();
          await import.tap(_shown('Choose another photo'));
          expect(_shown(prompt), findsOneWidget);
          await import.tap(_shown('Cancel').last);
          await expectKept(import);
          expect(import.photos.cameraCalls, 1);

          await import.retake();
          expect(import.photos.cameraCalls, 2);
          expect(import.client.calls, hasLength(2));
          await import.close();
        },
      );

      testWidgets(
        'with every row left out, "Cancel" and the system back close at once',
        (tester) async {
          final import = await _Import.open(tester);
          await import.extract({'chat': 'cat'});
          await import.leaveOut('chat');
          await import.tap(find.byTooltip('Close'));
          expect(_shown(prompt), findsNothing);
          expect(import.hasPopped, isTrue);
          await import.close();

          final other = await _Import.open(tester);
          await other.extract({'chat': 'cat'});
          await other.leaveOut('chat');
          await other.back();
          expect(other.hasPopped, isTrue);
          await other.close();
        },
      );

      testWidgets(
        'a back while photos are added, while the first are read or while one is extracted leaves the screen and the photos go on being read',
        (tester) async {
          final import = await edited(tester);
          import.photos.libraryPhotos = [Future.value(testPhoto)];
          await import.tap(_shown('Add more photos'));
          await tester.tap(_shown('Choose from album'));
          await import.frames();
          expect(find.bySemanticsLabel('Read 0 of 1 photo'), findsOneWidget);

          await tester.binding.handlePopRoute();
          await import.frames();
          expect(import.hasPopped, isTrue);
          expect(import.calls(1).cancelled, isFalse);
          await import.answerCall(1, {'oiseau': 'bird'});
          await import.reopen();
          expect(_shown('oiseau'), findsOneWidget);
          await expectKept(import);
          await import.close();

          final first = await _Import.open(tester);
          await first.pickSeveral(2);
          await tester.tap(find.byTooltip('Close'));
          await first.frames();
          expect(first.hasPopped, isTrue);
          expect(first.client.calls.map((call) => call.cancelled), [
            false,
            false,
          ]);
          await first.close();

          final one = await _Import.open(tester);
          await one.shoot();
          expect(_shown('Making your cards'), findsOneWidget);
          await tester.binding.handlePopRoute();
          await one.frames();
          expect(one.hasPopped, isTrue);
          expect(one.client.calls.single.cancelled, isFalse);
          await one.close();
        },
      );
    });

    testWidgets(
      'cancel closes the list, writes nothing and pops with nothing',
      (tester) async {
        final import = await _Import.open(tester, deck: (_) => null);
        await import.extract({'a': '1'});

        await import.tap(find.byTooltip('Close'));
        await import.tap(_shown('Discard'));

        expect(import.hasPopped, isTrue);
        expect(import.popped, isNull);
        expect(await import.deckNames(), ['French', 'Spanish']);
        await import.close();
      },
    );

    testWidgets(
      'a deck that cannot be read says so in a snack bar, and the list opens with no row marked as held',
      (tester) async {
        final import = await _Import.open(
          tester,
          french: {'chat': 'cat'},
          before: (import) =>
              import.repository.unreadable.add(import.french.id),
        );
        await import.extract({'chat': 'talk'});

        expect(
          _shown(
            "Couldn't read or write the device's storage. Please try again.",
          ),
          findsOneWidget,
        );
        expect(_made, findsOneWidget);
        expect(import.included('chat'), isTrue);
        await import.close();
      },
    );

    testWidgets(
      "the menu's last item is read as an action, not as an option left unchecked, and a choice with its state",
      (tester) async {
        final import = await _Import.open(tester);
        await import.extractCards(words);
        await import.menu('최빈출 단어');

        expect(
          tester.getSemantics(_shown('Leave out this group')),
          isSemantics(
            label: 'Leave out this group',
            hasTapAction: true,
            hasCheckedState: false,
          ),
        );
        // Control: a choice is read with its state.
        expect(
          tester.getSemantics(_shown('Show labels')),
          isSemantics(
            label: 'Show labels',
            hasTapAction: true,
            hasCheckedState: true,
            isChecked: true,
          ),
        );
        await import.close();
      },
    );

    testWidgets(
      'forms that cannot be stored say so in a snack bar, and the cards are still added',
      (tester) async {
        final import = await _Import.open(tester, refuseWrites: true);
        await import.extract({'chien': 'dog'});

        await import.tap(_shown('Add 1 card'));

        expect(
          _shown(
            "Couldn't read or write the device's storage. Please try again.",
          ),
          findsOneWidget,
        );
        expect((import.popped! as PhotoImportSaved).deck.id, import.french.id);
        expect(await import.cards(import.french), [
          ('chien', 'dog', CardSource.import),
        ]);
        await import.close();
      },
    );

    testWidgets(
      "양쪽 다 over a deck that holds a word's meaning keeps the row, counts its cards by key, and merges the reversed card",
      (tester) async {
        final import = await _Import.open(tester, french: {'강': 'river'});
        await import.extractCards([
          word(front: 'stream', meaning: '강'),
          word(front: 'creek', meaning: '강'),
        ]);
        await import.openActions();
        await import.pickItem('Both ways');

        expect(import.included('stream'), isTrue);
        expect(_shown('Add 3 cards'), findsOneWidget, reason: "'강' twice");
        await import.tap(_shown('Add 3 cards'));
        expect(await import.cards(import.french), [
          ('강', 'river / stream / creek', CardSource.manual),
          ('stream', '강', CardSource.import),
          ('creek', '강', CardSource.import),
        ]);
        await import.close();
      },
    );
  });

  group('edit sheet', () {
    final face = [
      const CandidateCard(
        front: 'face',
        answer: '[동] 직면하다\n[명] 표면\n[명] 얼굴',
        topic: 'Page',
        kind: CardKind.vocabulary,
        senses: [
          CardSense(
            labels: [PartOfSpeechLabel(PartOfSpeech.verb, '동')],
            meaning: '직면하다',
          ),
          CardSense(
            labels: [PartOfSpeechLabel(PartOfSpeech.noun, '명')],
            meaning: '표면',
          ),
          CardSense(
            labels: [PartOfSpeechLabel(PartOfSpeech.noun, '명')],
            meaning: '얼굴',
          ),
        ],
      ),
    ];

    testWidgets(
      "a tap opens the sheet with the front and each sense; Done applies the edits and a dismissal none",
      (tester) async {
        final import = await _Import.open(tester);
        await import.extractCards(face);

        await import.tap(_shown('face'));
        expect(_shown('Edit card'), findsOneWidget);
        expect(find.byType(TextField), findsNWidgets(4));
        await tester.enterText(find.byType(TextField).at(2), '겉면');
        await tester.tapAt(Offset.zero);
        await tester.pumpAndSettle();
        expect(
          _shown('[동]직면하다\n[명]표면\n[명]얼굴'),
          findsOneWidget,
          reason: 'dismissed',
        );

        await import.tap(_shown('face'));
        await tester.enterText(find.byType(TextField).first, 'faces');
        await tester.enterText(find.byType(TextField).at(2), '겉면');
        await import.tap(_shown('Done'));
        expect(_shown('faces'), findsOneWidget);
        expect(_shown('[동]직면하다\n[명]겉면\n[명]얼굴'), findsOneWidget);
        await import.close();
      },
    );

    testWidgets(
      'a sense dropped leaves the card, and with every sense dropped Done is disabled',
      (tester) async {
        final import = await _Import.open(tester);
        await import.extractCards(face);

        await import.tap(_shown('face'));
        // One selection control: the list's round check, no square box.
        expect(find.byType(Checkbox), findsNothing);
        expect(
          find.descendant(
            of: find.byType(AppSheet),
            matching: find.byType(RoundCheck),
          ),
          findsNWidgets(3),
        );
        await import.tap(find.bySemanticsLabel('Include meaning 2'));
        await import.tap(_shown('Done'));
        expect(_shown('[동]직면하다\n[명]얼굴'), findsOneWidget);

        await import.tap(_shown('face'));
        for (final i in [1, 3]) {
          await import.tap(find.bySemanticsLabel('Include meaning $i'));
        }
        final done = tester.widget<FilledButton>(
          widgetWithShownText(FilledButton, 'Done'),
        );
        expect(done.onPressed, isNull);
        // Control: one sense kept again.
        await import.tap(find.bySemanticsLabel('Include meaning 3'));
        expect(
          tester
              .widget<FilledButton>(widgetWithShownText(FilledButton, 'Done'))
              .onPressed,
          isNotNull,
        );
        await import.close();
      },
    );

    testWidgets('a sense moved up through its ⋯ menu moves, and the card '
        'follows; nothing is dragged', (tester) async {
      final import = await _Import.open(tester);
      await import.extractCards(face);

      await import.tap(_shown('face'));
      expect(find.byType(ReorderableDragStartListener), findsNothing);
      expect(findGlyph(AppGlyph.reorder), findsNothing);
      // The first meaning cannot move up; the last cannot move down.
      await import.tap(find.byTooltip('Meaning 1 menu'));
      expect(
        tester
            .widget<PopupMenuItem<int>>(
              find.widgetWithText(PopupMenuItem<int>, 'Move up'),
            )
            .enabled,
        isFalse,
      );
      await tester.tapAt(Offset.zero);
      await tester.pumpAndSettle();
      await import.tap(find.byTooltip('Meaning 3 menu'));
      expect(
        tester
            .widget<PopupMenuItem<int>>(
              find.widgetWithText(PopupMenuItem<int>, 'Move down'),
            )
            .enabled,
        isFalse,
      );
      await tester.tapAt(Offset.zero);
      await tester.pumpAndSettle();
      for (final number in [3, 2]) {
        await import.tap(find.byTooltip('Meaning $number menu'));
        await import.tap(_shown('Move up'));
      }
      await import.tap(_shown('Done'));

      expect(_shown('[명]얼굴\n[동]직면하다\n[명]표면'), findsOneWidget);
      await import.tap(_shown('Add 1 card'));
      expect(await import.cards(import.french), [
        ('face', '[명] 얼굴 / [동] 직면하다 / [명] 표면', CardSource.import),
      ]);
      await import.close();
    });

    testWidgets("a note's sheet edits its back", (tester) async {
      final import = await _Import.open(tester);
      await import.extractCards(const [
        CandidateCard(front: '양성모음', answer: 'ㅏ ㅗ', topic: '모음조화'),
      ]);

      await import.tap(_shown('양성모음'));
      expect(find.byType(Checkbox), findsNothing);
      await tester.enterText(find.byType(TextField).last, 'ㅏ ㅗ ㅑ ㅛ');
      await import.tap(_shown('Done'));

      expect(_shown('ㅏ ㅗ ㅑ ㅛ'), findsOneWidget);
      await import.close();
    });

    testWidgets(
      "an edit whose front the deck holds keeps the row, marked, and merges it into the deck's card",
      (tester) async {
        final import = await _Import.open(tester, french: {'chat': 'cat'});
        await import.extract({'chien': 'dog'});

        await import.tap(_shown('chien'));
        await tester.enterText(find.byType(TextField).first, 'chat');
        await import.tap(_shown('Done'));

        expect(import.included('chat'), isTrue);
        expect(_shown('Already in the note'), findsOneWidget);
        await import.tap(_shown('Add 1 card'));
        expect(await import.cards(import.french), [
          ('chat', 'cat / dog', CardSource.manual),
        ]);
        await import.close();
      },
    );
  });

  group('failures', () {
    final cases = <(PhotoImportFailure, String, bool, bool)>[
      (
        ExtractionOffline(Exception('offline')),
        "You're offline. Check your connection and try again.",
        true,
        true,
      ),
      (
        const PhotoRefused(413),
        "This photo can't be sent. Retake it or choose another.",
        false,
        true,
      ),
      (
        const PhotoRefused(415),
        "This photo can't be sent. Retake it or choose another.",
        false,
        true,
      ),
      (
        const NoCardsFound(),
        "Choose a photo with clear writing\nIt didn't use up a photo",
        false,
        true,
      ),
      (
        const PhotoLimitReached(limit: 30, period: LimitPeriod.day),
        "You've used all 30 pages for today.\nYou can use more tomorrow.",
        false,
        false,
      ),
      (
        const ExtractionUnavailable(),
        "Can't make cards from photos right now. Add them by hand or from an Excel or CSV file.",
        false,
        false,
      ),
      (
        const AccountSuspendedFailure(),
        'This account is suspended. Write to sauce@garam.sh with any questions.',
        false,
        false,
      ),
      (
        const PhotoLimitReached(limit: 50, period: LimitPeriod.day),
        "You've used all 50 pages for today.\nYou can use more tomorrow.",
        false,
        false,
      ),
      (
        const PhotoLimitReached(limit: 10, period: LimitPeriod.month),
        "You've used all 10 pages for this month.\nYou can use more on the 1st of next month.",
        false,
        false,
      ),
      (const ModelFailed(), _tryAgainLater, true, true),
      (
        const SignInRequired(),
        'You need to sign in. Sign in again from Settings.',
        true,
        true,
      ),
      (const ServiceFailed('HTTP 503'), _tryAgainLater, true, true),
      (const NoAnswerInTime(), 'Please try again in a moment', true, true),
    ];
    for (final (failure, message, retry, retake) in cases) {
      testWidgets(
        '$failure is shown${retry ? ' with a retry' : ''}${retake ? ' with a retake' : ''}',
        (tester) async {
          final import = await _Import.open(tester);
          await import.shoot();

          import.client.fail(failure);
          await tester.pumpAndSettle();

          expect(_shown(message), findsOneWidget);
          expect(_shown('Read again'), retry ? findsOneWidget : findsNothing);
          expect(_shown('Take again'), retry ? findsOneWidget : findsNothing);
          expect(
            _shown('Choose another photo'),
            retake && !retry ? findsOneWidget : findsNothing,
          );
          if (retry) {
            expect(_shown("Couldn't read this photo"), findsOneWidget);
            await tester.tap(_shown('Read again'));
            await tester.pump();
            expect(import.client.calls, hasLength(2));
            expect(import.client.calls.last.photo.bytes, testPhoto.bytes);
            expect(_shown('Making your cards'), findsOneWidget);
          } else if (retake) {
            await import.retake();
            expect(import.photos.cameraCalls, 2);
            expect(_shown('Making your cards'), findsOneWidget);
          } else {
            // The top bar's close is the one way out.
            expect(_shown('Close'), findsNothing);
            await import.tap(find.byTooltip('Close'));
            expect(import.popped, isNull);
          }
          expect(await import.cards(import.french), isEmpty);
          await import.close();
        },
      );
    }

    // Leaving a failed import dismisses it: nothing is left to read (#690).
    for (final (failure, _, _, _) in cases) {
      for (final (way, leave) in <(String, Future<void> Function(_Import))>[
        ('the close', (import) => import.tap(find.byTooltip('Close'))),
        ('the system back', (import) => import.back()),
      ]) {
        testWidgets('after $failure, $way closes the screen and ends the job', (
          tester,
        ) async {
          final import = await _Import.open(tester);
          await import.shoot();
          import.client.fail(failure);
          await tester.pumpAndSettle();
          expect(import.imports.job, isNotNull, reason: 'the failed job');

          await leave(import);

          expect(import.hasPopped, isTrue);
          expect(import.popped, isNull);
          expect(import.imports.job, isNull);
          expect(import.bar, isNull);
          await import.shoot();
          expect(
            _shown('Making your cards'),
            findsOneWidget,
            reason: 'a new import starts',
          );
          await import.close();
        });
      }
    }

    testWidgets(
      'several photos that all failed are dismissed by the back and the system back, against a batch still reading, which goes on',
      (tester) async {
        final import = await _Import.open(tester);
        await import.pickSeveral(2);
        import.calls(0).answer.completeError(const ModelFailed());
        await import.frames();
        await tester.tap(find.byTooltip('Close'));
        await import.frames();
        expect(import.hasPopped, isTrue);
        expect(
          import.imports.job,
          isNotNull,
          reason: 'control: photo 2 is still read, so leaving keeps the job',
        );
        expect(import.calls(1).cancelled, isFalse);
        await import.close();

        for (final leave in [
          (_Import import) async {
            await tester.tap(find.byTooltip('Close'));
            await import.frames();
          },
          (_Import import) => import.back(),
        ]) {
          final failed = await _Import.open(tester);
          await failed.pickSeveral(2);
          failed.calls(0).answer.completeError(const ModelFailed());
          failed
              .calls(1)
              .answer
              .completeError(
                const PhotoLimitReached(limit: 30, period: LimitPeriod.day),
              );
          await failed.frames();
          expect(_shown("Couldn't read 2 photos"), findsOneWidget);

          await leave(failed);

          expect(failed.hasPopped, isTrue);
          expect(failed.imports.job, isNull);
          expect(failed.bar, isNull);
          await failed.close();
        }
      },
    );

    testWidgets(
      '"Cancel" while several are read ends the job, and a late reply changes nothing',
      (tester) async {
        final import = await _Import.open(tester);
        await import.pickSeveral(2);
        await import.tap(_shown('Cancel'));
        expect(import.hasPopped, isTrue);
        expect(import.imports.job, isNull);
        expect(import.client.calls.map((call) => call.cancelled), [true, true]);

        await import.answerCall(0, {'chat': 'cat'});
        await import.answerCall(1, {'chien': 'dog'});
        await tester.pumpAndSettle();
        expect(import.imports.job, isNull);
        expect(import.bar, isNull);
        expect(_made, findsNothing);
        expect(import.client.calls, hasLength(2), reason: 'none sent after');
        await import.close();
      },
    );

    testWidgets(
      'reaching the photo limit offers a higher one where the app makes an offer, and only there',
      (tester) async {
        const limit = PhotoLimitReached(limit: 30, period: LimitPeriod.day);
        final offered = <BuildContext>[];
        final import = await _Import.open(
          tester,
          limitOffer: (context) async => offered.add(context),
        );
        await import.shoot();
        import.client.fail(limit);
        await tester.pumpAndSettle();

        expect(
          _shown(
            "You've used all 30 pages for today.\nYou can use more tomorrow.",
          ),
          findsOneWidget,
        );
        await import.tap(_shown('Learn about Plus'));
        expect(offered, hasLength(1));
        await import.close();

        final none = await _Import.open(tester);
        await none.shoot();
        none.client.fail(limit);
        await tester.pumpAndSettle();
        expect(
          _shown(
            "You've used all 30 pages for today.\nYou can use more tomorrow.",
          ),
          findsOneWidget,
          reason: 'control: the limit is shown as before',
        );
        expect(_shown('Learn about Plus'), findsNothing);
        await none.close();

        final other = await _Import.open(
          tester,
          limitOffer: (context) async => offered.add(context),
        );
        await other.shoot();
        other.client.fail(const ModelFailed());
        await tester.pumpAndSettle();
        expect(
          _shown('Learn about Plus'),
          findsNothing,
          reason: 'only the limit offers a higher one',
        );
        await other.close();
      },
    );

    group('once a plan with more is bought', () {
      const limit = PhotoLimitReached(limit: 3, period: LimitPeriod.month);
      ExtractionAllowance free(int used) => ExtractionAllowance(
        limit: 3,
        period: LimitPeriod.month,
        used: used,
        photosAtOnce: 1,
      );
      ExtractionAllowance plus(int used) => ExtractionAllowance(
        limit: 100,
        period: LimitPeriod.month,
        used: used,
      );

      Future<_Import> open(
        WidgetTester tester,
        ExtractionAllowance allowance, {
        ExtractionAllowance? bought,
      }) async {
        late _Import import;
        return import = await _Import.open(
          tester,
          before: (import) => import.client.todayAllowance = allowance,
          limitOffer: (_) async {
            if (bought != null) import.buy(bought);
          },
        );
      }

      testWidgets('the photo gathered stays and others are asked for', (
        tester,
      ) async {
        final import = await open(tester, free(0), bought: plus(0));
        await import.gather(1);
        expect(import.imports.pickable, 1);
        await import.tap(find.bySemanticsLabel('Add photos'));
        await import.tap(_shown('Learn about Plus'));
        expect(_shown('Learn about Plus'), findsNothing);
        expect(import.imports.pickable, 10);
        expect(_shown('Choose from album'), findsOneWidget);
        await tester.tapAt(const Offset(20, 20));
        await tester.pumpAndSettle();
        expect(find.byType(GatherView), findsOneWidget);
        await import.make();
        expect(import.client.calls.single.photo.width, 8);
        await import.close();
      });

      testWidgets(
        'the photo the limit stopped is read at once, and is not while the plan stays',
        (tester) async {
          for (final bought in [plus(3), null]) {
            final import = await open(tester, free(2), bought: bought);
            await import.shoot();
            import.client
              ..todayAllowance = free(3)
              ..fail(limit);
            await tester.pumpAndSettle();
            await tester.tap(_shown('Learn about Plus'));
            await import.frames();
            if (bought == null) {
              expect(import.client.calls, hasLength(1));
              expect(_shown('Learn about Plus'), findsOneWidget);
            } else {
              expect(import.client.calls, hasLength(2));
              await import.answerCall(1, {'chat': 'cat'});
              await tester.pumpAndSettle();
              expect(import.imports.job!.list!.cardCount, 1);
            }
            await import.close();
          }
        },
      );

      testWidgets(
        'the photos no job was made of, as another device used up the month, are read in their order',
        (tester) async {
          final import = await open(tester, plus(90), bought: plus(0));
          await import.gather(2);
          import.client.todayAllowance = plus(100);
          await import.make();
          await tester.pumpAndSettle();
          expect(import.imports.job, isNull);
          expect(import.client.calls, isEmpty);
          await tester.tap(_shown('Learn about Plus'));
          await import.frames();
          expect(import.client.calls.map((call) => call.photo.width), [8, 9]);
          await import.close();
        },
      );

      testWidgets(
        'a purchase that ends after its offer was left goes on as well',
        (tester) async {
          final import = await open(tester, free(2));
          await import.shoot();
          import.client.fail(limit);
          await tester.pumpAndSettle();
          await import.tap(_shown('Learn about Plus'));
          expect(import.client.calls, hasLength(1));
          import.buy(plus(3));
          await import.frames();
          expect(import.client.calls, hasLength(2));
          await import.close();
        },
      );
    });

    testWidgets('an unreadable album photo is shown with a retake', (
      tester,
    ) async {
      final import = await _Import.open(tester);
      import.photos.libraryFailure = const PhotoUnreadable('heic');

      await import.start(PhotoOrigin.album);

      expect(
        _shown("Couldn't read this photo. Choose another one."),
        findsOneWidget,
      );
      expect(_shown('Try again'), findsNothing);
      await import.tap(_shown('Choose another photo'));
      await import.tap(_shown('Choose from album'));
      expect(import.photos.libraryCalls, 2);
      expect(import.client.calls, isEmpty);
      await import.close();
    });

    testWidgets(
      "unavailable offers adding the note's cards by hand or from a spreadsheet, and by hand ends the import and resolves to it, against a service failure that offers neither",
      (tester) async {
        final import = await _Import.open(tester);
        await import.shoot();
        import.client.fail(const ServiceFailed('HTTP 503'));
        await tester.pumpAndSettle();
        expect(
          _shown('Enter by hand'),
          findsNothing,
          reason: 'control: another 503 is the retryable service failure',
        );
        expect(_shown('Excel or CSV file'), findsNothing);

        await tester.tap(_shown('Read again'));
        await tester.pump();
        import.client.fail(const ExtractionUnavailable());
        await tester.pumpAndSettle();
        expect(_shown('Excel or CSV file'), findsOneWidget);
        await import.tap(_shown('Enter by hand'));

        expect(
          import.popped,
          isA<AddByHandInstead>().having(
            (outcome) => outcome.deck,
            'deck',
            import.french.id,
          ),
        );
        expect(import.imports.job, isNull);
        await import.close();
      },
    );

    testWidgets(
      'photos that fail as unavailable while the screen is left offer the spreadsheet when opened again from the bar, which resolves to it',
      (tester) async {
        final import = await _Import.open(tester);
        await import.pickSeveral(2);
        import.calls(0).answer.completeError(const ExtractionUnavailable());
        await import.frames();
        await tester.tap(find.byTooltip('Close'));
        await import.frames();
        expect(import.imports.job, isNotNull, reason: 'photo 2 still read');
        import.calls(1).answer.completeError(const ExtractionUnavailable());
        await import.frames();

        await import.reopen();
        await tester.pumpAndSettle();
        await import.tap(_shown('Excel or CSV file'));

        expect(
          import.popped,
          isA<AddFromSpreadsheetInstead>().having(
            (outcome) => outcome.deck,
            'deck',
            import.french.id,
          ),
        );
        expect(import.imports.job, isNull);
        await import.close();
      },
    );

    testWidgets(
      "several photos offer the other ways in the cancel's place once every one failed as unavailable, against one still being read",
      (tester) async {
        final import = await _Import.open(tester);
        await import.pickSeveral(2);
        import.calls(0).answer.completeError(const ExtractionUnavailable());
        await import.frames();
        expect(_shown('Cancel'), findsOneWidget);
        expect(
          _shown('Enter by hand'),
          findsNothing,
          reason: 'control: the second photo is still being read',
        );

        import.calls(1).answer.completeError(const ExtractionUnavailable());
        await import.frames();
        expect(_shown('Cancel'), findsNothing);
        expect(_shown('Excel or CSV file'), findsOneWidget);
        await import.tap(_shown('Enter by hand'));

        expect(import.popped, isA<AddByHandInstead>());
        expect(import.imports.job, isNull);
        await import.close();
      },
    );

    testWidgets(
      'photos added to a list that all fail say why over it, and leaving them out keeps its cards',
      (tester) async {
        final import = await _Import.open(tester);
        await import.extract({'chat': 'cat'});
        import.photos.libraryPhotos = [Future.value(testPhoto)];
        await import.tap(_shown('Add more photos'));
        await tester.tap(_shown('Choose from album'));
        await import.frames();
        import.calls(1).answer.completeError(const ExtractionUnavailable());
        await import.frames();

        expect(
          _shownContaining("Can't make cards from photos"),
          findsOneWidget,
        );
        expect(_shown('chat'), findsOneWidget);
        await import.tap(_shown('Remove'));
        expect(_shownContaining('No cards from photos'), findsNothing);
        expect(import.hasPopped, isFalse);
        expect(import.imports.job?.list?.cardCount, 1);
        await import.close();
      },
    );
  });

  group('accessibility', () {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets(
        'the photo viewer and the thumbnails that open it meet the guidelines in ${mode.name}',
        (tester) async {
          final import = await _Import.open(tester, themeMode: mode);
          Future<void> check() async {
            await expectLater(
              tester,
              meetsGuideline(labeledTapTargetGuideline),
            );
            await expectLater(
              tester,
              meetsGuideline(androidTapTargetGuideline),
            );
            await expectLater(tester, meetsGuideline(textContrastGuideline));
            expectScreenTextReadable(tester);
          }

          await import.pickSeveral(2);
          await check();
          await import.tap(find.bySemanticsLabel('Your photo'));
          expect(
            find.bySemanticsLabel('Original photo 1 of 2'),
            findsOneWidget,
          );
          await check();
          await import.close();
        },
      );

      testWidgets(
        'several photos being read, one failed, and their grouped list meet the guidelines in ${mode.name}',
        (tester) async {
          final import = await _Import.open(
            tester,
            themeMode: mode,
            before: (import) =>
                import.client.todayAllowance = const ExtractionAllowance(
                  limit: 30,
                  period: LimitPeriod.day,
                  used: 28,
                ),
          );
          Future<void> check() async {
            await expectLater(
              tester,
              meetsGuideline(labeledTapTargetGuideline),
            );
            await expectLater(
              tester,
              meetsGuideline(androidTapTargetGuideline),
            );
            await expectLater(tester, meetsGuideline(textContrastGuideline));
            expectScreenTextReadable(tester);
          }

          await import.pickSeveral(3);
          import.calls(0).answer.completeError(const ModelFailed());
          await import.frames();
          await check();
          import.photos.libraryPhotos = [Future.value(testPhoto)];
          await import.answerCall(1, {'chien': 'dog'});
          await tester.pumpAndSettle();
          await check();
          await import.tap(_shown('Remove'));
          await import.tap(_shown('Add more photos'));
          await check();
          await tester.tap(_shown('Choose from album'));
          await import.frames();
          await import.answerCall(2, {'chat': 'cat'});
          await tester.pumpAndSettle();
          expect(_shown('Photo 2'), findsOneWidget);
          await check();
          await import.close();
        },
      );

      testWidgets(
        'extracting, the list with a row left out and a row held, its form menu, the edit sheet, the deck sheet, a failure and a refusal meet the guidelines in ${mode.name}',
        (tester) async {
          final import = await _Import.open(
            tester,
            themeMode: mode,
            french: {'chat': 'cat'},
          );
          Future<void> check() async {
            await expectLater(
              tester,
              meetsGuideline(labeledTapTargetGuideline),
            );
            await expectLater(
              tester,
              meetsGuideline(androidTapTargetGuideline),
            );
            await expectLater(tester, meetsGuideline(textContrastGuideline));
            expectScreenTextReadable(tester);
          }

          await import.shoot();
          await check();
          import.client.answer({
            'chat': 'talk',
            'chien': 'dog',
            'cheval': 'horse',
          });
          await tester.pumpAndSettle();
          await import.leaveOut('cheval');
          expect(_shown('Already in the note'), findsOneWidget);
          expect(_shown('Add 1 card'), findsOneWidget);
          await check();
          await import.openActions();
          expect(find.byType(MenuItemButton), findsWidgets);
          await check();
          await tester.tapAt(Offset.zero);
          await tester.pumpAndSettle();
          await import.tap(_shown('dog'));
          expect(_shown('Edit card'), findsOneWidget);
          await check();
          await import.tap(_shown('Done'));
          await import.tap(_shown('Adds to the note French'));
          expect(_shown('Add to'), findsOneWidget);
          await check();
          await import.tap(_shown('Spanish'));
          await import.retake();
          import.client.fail(const ModelFailed());
          await tester.pumpAndSettle();
          expect(_shown('Read again'), findsOneWidget);
          await check();
          import.photos.cameraFailure = const PhotoAccessDenied('denied');
          await import.tap(_shown('Take again'));
          await import.tap(_shown('Take photo'));
          expect(_shown('Open Settings'), findsOneWidget);
          await check();
          await import.close();
        },
      );
    }

    testWidgets(
      "a screen reader hears each row's sides, opens it, and leaves it out or puts it back by an action",
      (tester) async {
        final import = await _Import.open(tester);
        await import.extract({'chien': 'dog'});

        expect(
          tester.getSemantics(find.bySemanticsLabel('chien, dog. Tap to edit')),
          isSemantics(isButton: true, hasTapAction: true),
        );
        tester.semantics.customAction(
          find.semantics.byLabel('chien, dog. Tap to edit'),
          const CustomSemanticsAction(label: 'Remove'),
        );
        await tester.pumpAndSettle();
        expect(import.included('chien'), isFalse);
        tester.semantics.customAction(
          find.semantics.byLabel('chien, dog. Not added. Tap to edit'),
          const CustomSemanticsAction(label: 'Include chien'),
        );
        await tester.pumpAndSettle();
        expect(import.included('chien'), isTrue);
        tester.semantics.tap(find.semantics.byLabel('chien, dog. Tap to edit'));
        await tester.pumpAndSettle();
        expect(_shown('Edit card'), findsOneWidget);
        await import.close();
      },
    );
  });

  // Last, since the fonts loaded stay for the tests after.
  group('over the cards, in the app\'s fonts,', () {
    setUpAll(loadAppFonts);

    testWidgets("the way back's arrow and words stand on the note's line", (
      tester,
    ) async {
      final import = await _Import.open(tester, locale: const Locale('ko'));
      await import.refinable({'chien': 'dog'});
      await import._pumpPast(_shown('짧게'));

      /// The middle of the letters [text] draws.
      double middle(String text) {
        final paragraph = tester.renderObject<RenderParagraph>(
          find.descendant(of: _shown(text), matching: find.byType(RichText)),
        );
        final box = paragraph
            .getBoxesForSelection(
              const TextSelection(baseOffset: 0, extentOffset: 1),
            )
            .single
            .toRect();
        return paragraph.localToGlobal(box.center).dy;
      }

      final note = middle('French 노트에 추가돼요');
      expect(middle('그만하기'), moreOrLessEquals(note, epsilon: 0.5));
      import.refiner.calls.single.answer.complete(
        Refinement(
          changed: {
            0: [TextCell.literal(front: 'chien', back: 'a dog')],
          },
        ),
      );
      await tester.pumpAndSettle();
      expect(middle('되돌리기'), moreOrLessEquals(note, epsilon: 0.5));
      expect(
        tester.getCenter(findGlyph(AppGlyph.undo)).dy,
        moreOrLessEquals(note, epsilon: 1),
      );
      await import.close();
    });

    testWidgets('a short last word goes to the next line with the one before', (
      tester,
    ) async {
      final import = await _Import.open(tester);
      tester.view.physicalSize = const Size(390, 844);
      await import.extract({'광합성이 일어나는 곳': '엽록체'});
      final (ends, plain) = lineEnds(tester, '광합성이 일어나는 곳');
      expect(ends, hasLength(2));
      expect(
        plain.substring(ends.first).replaceAll('\u2060', '').trim(),
        '일어나는\u00a0곳',
      );
      await import.close();
    });

    for (final (width, scale, unread, columns) in [
      (390.0, 1.0, false, 4),
      (390.0, 1.0, true, 3),
      (360.0, 1.0, true, 3),
      (390.0, 2.0, false, 2),
      (390.0, 2.0, true, 2),
      (320.0, 3.12, false, 1),
    ]) {
      final actions = ['짧게', '나누기', if (!unread) '더 만들기', '직접 요청'];
      testWidgets(
        'at $width wide and text scale $scale the ${actions.length} actions stand $columns to a line, each as wide as the others',
        (tester) async {
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          final import = await _Import.open(tester, locale: const Locale('ko'));
          tester.view.physicalSize = Size(width, 844);
          import.refiner.standing = (
            open: true,
            notes: false,
            setLimit: 10,
            used: 0,
          );
          await import.shoot();
          import.calls(0)
            ..setId = 'set'
            ..unread = [
              if (unread) const UnreadPlace(line: 'a note', kind: 'note'),
            ];
          import.client.answer({
            for (var i = 0; i < 40; i++) 'word $i': '뜻 $i',
          });
          await tester.pumpAndSettle();
          Rect button(String action) => tester.getRect(
            find.ancestor(
              of: find.bySemanticsLabel(action),
              matching: find.byType(AppButton),
            ),
          );
          final rects = [for (final action in actions) button(action)];
          final each =
              (width - 2 * AppSpace.gutter - (columns - 1) * AppSpace.s8) /
              columns;
          for (final (at, rect) in rects.indexed) {
            expect(rect.width, moreOrLessEquals(each, epsilon: 0.5));
            expect(
              rect.left,
              moreOrLessEquals(
                AppSpace.gutter + (at % columns) * (each + AppSpace.s8),
                epsilon: 0.5,
              ),
            );
            expect(rect.top, rects[at - at % columns].top);
            expect(rect.height, rects[at - at % columns].height);
          }
          expect(
            rects.map((rect) => rect.top).toSet(),
            hasLength((actions.length / columns).ceil()),
          );

          // Nothing moves while one of them is under way.
          if (scale == 1.0) {
            await import._pumpPast(_shown('짧게'));
            expect(_shown('짧게 바꾸는 중이에요'), findsOneWidget);
            expect([for (final action in actions) button(action)], rects);
            await import._pumpPast(_shown('그만하기'));
          }
          await import.close();
        },
      );
    }
  });
}

/// What a failure that trying again may get past says.
const _tryAgainLater = "Please try again in a moment\nIt didn't use up a photo";

/// The list's title, which counts the cards made.
final _made = find.byWidgetPredicate(
  (widget) =>
      widget is Text &&
      RegExp(r'^Made \d+ cards?$')
          .hasMatch(widget.data?.replaceAll('\u2060', '') ?? ''),
);

Finder _shown(String text) => shownText(text);

Finder _button(String label) =>
    find.ancestor(of: _shown(label), matching: find.byType(AppButton));

Finder _shownContaining(String part) => shownTextContaining(part);
