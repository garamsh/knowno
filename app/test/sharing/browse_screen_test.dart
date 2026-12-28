import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/deck/deck.dart';
import 'package:knowno/design/app_button.dart';
import 'package:knowno/design/app_text_field.dart';
import 'package:knowno/design/mascot.dart';
import 'package:knowno/sharing/sharing.dart';
import 'package:knowno/sharing/src/public_deck_row.dart';

import '../word_breaks.dart';
import 'fakes.dart';
import 'sharing_app.dart';
import 'sharing_service_test.dart' show publicDeck;

/// Three public decks: French (newest), German (12 people use it) and Spanish
/// (oldest), each by another owner and of another subject, and [more] older
/// ones, "Extra 1" on, the newest first.
FakeSharingServer _server({int more = 0}) => FakeSharingServer(
  decks: [
    publicDeck(
      'french',
      name: 'French',
      ownerName: 'Bea',
      owner: '00000000-0000-4000-8000-00000000000b',
      description: 'Everyday verbs',
      cards: 1,
      subject: DeckSubject.otherLanguage,
      publishedAt: DateTime.utc(2026, 10, 15, 11),
    ),
    publicDeck(
      'german',
      name: 'German',
      ownerName: 'Cal',
      owner: '00000000-0000-4000-8000-00000000000c',
      cards: 12,
      users: 1204,
      publishedAt: DateTime.utc(2026, 10, 15, 10),
    ),
    publicDeck(
      'spanish',
      name: 'Spanish',
      ownerName: 'Dee',
      owner: '00000000-0000-4000-8000-00000000000d',
      cards: 3,
      subject: DeckSubject.other,
      publishedAt: DateTime.utc(2026, 10, 15, 9),
    ),
    for (var at = 1; at <= more; at++)
      publicDeck(
        'extra$at',
        name: 'Extra $at',
        publishedAt: DateTime.utc(2026, 10, 14).subtract(Duration(hours: at)),
      ),
  ],
);

/// The fewest decks beside [_server]'s three that make the list searchable.
const _enough = 18;

/// The deck names the browse screen lists, top to bottom.
List<String> _listed(WidgetTester tester) =>
    [
      for (final name in ['French', 'German', 'Spanish'])
        if (shownText(name).evaluate().isNotEmpty) name,
    ]..sort(
      (a, b) => tester
          .getTopLeft(shownText(a))
          .dy
          .compareTo(tester.getTopLeft(shownText(b)).dy),
    );

void main() {
  testWidgets(
    "the 노트 tab's header holds New note, which opens 새 노트, and a ⋯ whose one item is Browse public notes, with nothing under the rows",
    (tester) async {
      final app = await SharingApp.open(
        tester,
        server: _server(),
        myDecks: {'Mine': {}},
      );
      final mine = tester.getRect(shownText('Mine'));
      final create = tester.getRect(find.byTooltip('New note'));
      final menu = tester.getRect(find.byTooltip('Notes menu'));
      expect(create.bottom, lessThan(mine.top));
      expect(menu.bottom, lessThan(mine.top));
      expect(shownText('Browse public notes'), findsNothing);

      await app.tap(find.byTooltip('Notes menu'));
      expect(find.byType(MenuItemButton), findsOneWidget);
      await app.tapText('Browse public notes');
      expect(find.text('Public notes'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      await app.tap(find.byTooltip('New note'));
      expect(widgetWithShownText(AppTextField, 'Note name'), findsOneWidget);
      await app.close();
    },
  );

  testWidgets(
    'the first-run home opens browse, titled Public notes, which lists public decks newest first with owner, cards and, where the server tells it, users',
    (tester) async {
      final app = await SharingApp.open(tester, server: _server());
      await app.browse();

      // The screen is named for what the entry that opened it names.
      expect(find.text('Public notes'), findsOneWidget);
      expect(find.text('Browse'), findsNothing);
      expect(_listed(tester), ['French', 'German', 'Spanish']);
      SemanticsNode row(String name) =>
          tester.getSemantics(widgetWithShownText(PublicDeckRow, name));
      expect(row('French').label, 'French\nBea\n1 card');
      expect(row('German').label, 'German\nCal\n12 cards\n1,204 using it');
      expect(row('Spanish').label, 'Spanish\nDee\n3 cards');
      final covers = tester.widgetList<NoteCover>(find.byType(NoteCover));
      expect(covers.map((cover) => cover.painted), everyElement(1));
      await app.close();
    },
  );

  testWidgets(
    'up to 20 notes have subjects alone, and the 21st brings the search and the sort',
    (tester) async {
      final app = await SharingApp.open(
        tester,
        server: _server(more: _enough - 1),
      );
      await app.browse();
      expect(find.byType(TextField), findsNothing);
      expect(shownText('Newest'), findsNothing);
      expect(shownText('All subjects'), findsOneWidget);

      app.server.decks = _server(more: _enough).decks;
      app.network.online = false;
      await tester.pumpAndSettle();
      app.network.online = true;
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsOneWidget);
      expect(shownText('Newest'), findsOneWidget);
      expect(shownText('All subjects'), findsOneWidget);
      await app.close();
    },
  );

  testWidgets('the sort switches to most used first', (tester) async {
    final app = await SharingApp.open(tester, server: _server(more: _enough));
    await app.browse();

    await app.tapText('Newest');
    await app.tapText('Most used');

    expect(_listed(tester), ['German', 'French', 'Spanish']);
    expect(app.server.listings.last.sort, BrowseSort.mostUsed);
    await app.tapText('Most used');
    await app.tapText('Newest');
    expect(_listed(tester), ['French', 'German', 'Spanish']);
    await app.close();
  });

  testWidgets(
    'a subject keeps to its notes, and one with none leads back to all',
    (tester) async {
      final app = await SharingApp.open(tester, server: _server());
      await app.browse();

      await app.tapText('All subjects');
      await app.tapText('Other languages');
      expect(_listed(tester), ['French']);

      await app.tapText('Other languages');
      await app.tapText('Science');
      expect(_listed(tester), isEmpty);
      expect(shownText('No notes on this subject yet'), findsOneWidget);
      await app.tapText('Show all subjects');
      expect(_listed(tester), ['French', 'German', 'Spanish']);
      expect(shownText('All subjects'), findsOneWidget);
      await app.close();
    },
  );

  testWidgets(
    'the notes the service made carry its mark, and while it made every one the list says so once instead',
    (tester) async {
      PublicDeckSummary ours(String id, String name) => publicDeck(
        id,
        name: name,
        ownerName: 'Stored name',
        cards: 60,
        official: true,
      );
      final server = FakeSharingServer(
        decks: [ours('a', 'French'), ours('b', 'German')],
      );
      final app = await SharingApp.open(tester, server: server);
      await app.browse();
      expect(shownText('2 notes by knowno'), findsOneWidget);
      expect(find.byType(OfficialMark), findsOneWidget);
      expect(
        tester.getSemantics(widgetWithShownText(PublicDeckRow, 'French')).label,
        'French\n60 cards',
      );
      await app.tapText('French');
      expect(shownText('knowno'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // One of a user, whose name a mark is never given for.
      server.decks = [
        ours('a', 'French'),
        publicDeck('c', name: 'Spanish', ownerName: 'knowno'),
      ];
      app.network.online = false;
      await tester.pumpAndSettle();
      app.network.online = true;
      await tester.pumpAndSettle();
      expect(shownTextContaining('by knowno'), findsNothing);
      expect(find.byType(OfficialMark), findsOneWidget);
      expect(
        find.descendant(
          of: widgetWithShownText(PublicDeckRow, 'French'),
          matching: find.byType(OfficialMark),
        ),
        findsOneWidget,
      );
      await app.close();
    },
  );

  testWidgets(
    'a server that keeps no subject lists and is searched, with no subject and no sort to choose',
    (tester) async {
      final app = await SharingApp.open(
        tester,
        server: _server(more: _enough)..narrows = false,
      );
      await app.browse();

      expect(_listed(tester), ['French', 'German', 'Spanish']);
      expect(find.byType(TextField), findsOneWidget);
      expect(shownText('All subjects'), findsNothing);
      expect(shownText('Newest'), findsNothing);
      await app.close();
    },
  );

  testWidgets(
    'scrolling through 200 notes lists each once, one published on the way included',
    (tester) async {
      final server = _server(more: 197);
      final app = await SharingApp.open(tester, server: server);
      await app.browse();
      expect(app.server.listings.map((asked) => asked.offset), [0]);

      final seen = <String>[];
      void look() {
        for (final row in tester.widgetList<PublicDeckRow>(
          find.byType(PublicDeckRow),
        )) {
          if (!seen.contains(row.deck.name)) seen.add(row.deck.name);
        }
        final names = [
          for (final row in tester.widgetList<PublicDeckRow>(
            find.byType(PublicDeckRow),
          ))
            row.deck.name,
        ];
        expect(names.toSet(), hasLength(names.length));
      }

      look();
      // Every later page now starts with the last note of the page before.
      server.decks = [
        publicDeck('new', name: 'New', publishedAt: DateTime.utc(2027)),
        ...server.decks,
      ];
      while (shownText('Extra 197').evaluate().isEmpty) {
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
        await tester.pumpAndSettle();
        look();
      }

      expect(seen, [
        'French',
        'German',
        'Spanish',
        for (var at = 1; at <= 197; at++) 'Extra $at',
      ]);
      expect(server.listings.map((asked) => asked.offset), [
        0,
        50,
        100,
        150,
        200,
      ]);
      await app.close();
    },
  );

  testWidgets(
    'a later page that cannot be read keeps the notes read and is read again when asked',
    (tester) async {
      final server = _server(more: 60);
      final app = await SharingApp.open(tester, server: server);
      await app.browse();
      server.failure = SharingOffline(Exception('timeout'));
      final retry = shownText('Try again');
      await tester.scrollUntilVisible(
        retry,
        400,
        scrollable: find.byType(Scrollable).first,
      );
      expect(shownText('Extra 47'), findsOneWidget);
      server.failure = null;
      await tester.ensureVisible(retry);
      await tester.pumpAndSettle();
      await app.tap(retry);
      await tester.scrollUntilVisible(
        shownText('Extra 60'),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      expect(retry, findsNothing);
      await app.close();
    },
  );

  testWidgets('a search keeps the decks whose name or description holds it', (
    tester,
  ) async {
    final app = await SharingApp.open(tester, server: _server(more: _enough));
    await app.browse();

    await tester.enterText(find.byType(TextField), 'VERBS');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(_listed(tester), ['French']);

    await tester.enterText(find.byType(TextField), 'span');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(_listed(tester), ['Spanish']);

    await tester.enterText(find.byType(TextField), 'italian');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(_listed(tester), isEmpty);
    // What was searched, with the one way on, which empties the field.
    expect(shownText('No note matches ‘italian’'), findsOneWidget);
    expect(find.byType(Mascot), findsNothing);
    final clear = tester.widget<AppButton>(find.byType(AppButton));
    expect(clear.variant, AppButtonVariant.secondary);
    await app.tapText('Clear search');
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '',
    );
    expect(_listed(tester), ['French', 'German', 'Spanish']);
    await app.close();
  });

  testWidgets('offline, browse shows the offline state and lists once online', (
    tester,
  ) async {
    final app = await SharingApp.open(tester, server: _server(), online: false);
    await app.browse();

    expect(shownText("You're offline"), findsOneWidget);
    expect(
      shownText("Public notes appear once you're connected"),
      findsOneWidget,
    );
    expect(find.byType(AppButton), findsNothing, reason: 'it lists by itself');
    expect(_listed(tester), isEmpty);
    expect(app.server.listings, isEmpty);

    app.network.online = true;
    await tester.pumpAndSettle();

    expect(_listed(tester), ['French', 'German', 'Spanish']);
    await app.close();
  });

  testWidgets('a listing that cannot reach the server says so and retries', (
    tester,
  ) async {
    final server = _server()..failure = SharingOffline(Exception('timeout'));
    final app = await SharingApp.open(tester, server: server);
    await app.browse();

    expect(shownText("Couldn't load public notes"), findsOneWidget);
    expect(
      shownText("You're offline. Check your connection and try again."),
      findsOneWidget,
    );
    server.failure = null;
    await app.tapText('Try again');
    expect(_listed(tester), ['French', 'German', 'Spanish']);
    await app.close();
  });

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets(
      'in the ${mode.name} theme browse and its states meet the tap target and contrast guidelines',
      (tester) async {
        final app = await SharingApp.open(
          tester,
          server: _server(more: _enough),
          themeMode: mode,
        );
        await app.meetsGuidelines();
        await app.browse();
        await app.meetsGuidelines();
        app.network.online = false;
        await tester.pumpAndSettle();
        await app.meetsGuidelines();
        await app.close();
      },
    );
  }
}
