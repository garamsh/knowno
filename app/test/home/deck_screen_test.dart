import 'dart:convert';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart' hide Card;
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/database/database.dart';
import 'package:knowno/deck/deck.dart';
import 'package:knowno/design/app_button.dart';
import 'package:knowno/design/app_icon.dart';
import 'package:knowno/design/app_list_row.dart';
import 'package:knowno/design/app_text_field.dart';
import 'package:knowno/design/bottom_actions.dart';
import 'package:knowno/design/mascot.dart';
import 'package:knowno/design/theme.dart';
import 'package:knowno/home/src/deck_screen.dart';
import 'package:knowno/photo_import/photo_import.dart';
import 'package:knowno/study/study.dart' show BridgeMarkupEngine, StudyScreen;

import '../deck/two_sides.dart';
import '../deck/whole_cards.dart';
import '../photo_import/fakes.dart';
import '../study/minutes_sheet.dart';
import '../word_breaks.dart';
import '../contrast.dart';
import 'deck_screens.dart';

/// The front of every card row on screen, top to bottom.
List<String> _rowFronts(WidgetTester tester) => [
  for (final row in tester.widgetList<CardBackRow>(find.byType(CardBackRow)))
    plainText(row.front),
];

/// The text drawn on the hatch in every card row on screen, top to bottom.
List<String> _answers(WidgetTester tester) => [
  for (final text in tester.widgetList<RichText>(
    find.descendant(
      of: find.byWidgetPredicate(
        (widget) =>
            widget is DecoratedBox && widget.decoration is HatchDecoration,
      ),
      matching: find.byType(RichText),
    ),
  ))
    text.text.toPlainText().replaceAll('\u2060', ''),
];

/// The deck page's "이 노트 학습" button, with its count or without.
Finder get _studyButton => find.byWidgetPredicate(
  (widget) => widget is AppButton && widget.label.startsWith('Study this note'),
);

/// Hands out [csv] as the file picked.
final class _OneFile implements SpreadsheetPick {
  const _OneFile(this.csv);

  final String csv;

  @override
  Future<OpenedFile?> pick() async =>
      parseSpreadsheet('words.csv', utf8.encode(csv));
}

/// The bridge's parser, keeping each text it reads.
class _CountingEngine implements MarkupEngine {
  static const _engine = BridgeMarkupEngine();

  final read = <String>{};

  @override
  List<MarkupBlock> parse(String text) {
    read.add(text);
    return _engine.parse(text);
  }

  @override
  List<int> clozeNumbers(String text) => _engine.clozeNumbers(text);

  @override
  String plainText(String text) {
    read.add(text);
    return _engine.plainText(text);
  }

  @override
  String escapeLiteral(String text) => _engine.escapeLiteral(text);
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  const cards = {'Chat': 'cat', 'Chien': 'dog', 'Hund': 'DOG'};

  testWidgets(
    'a deck with no card offers Add card in the header as a deck with cards does and as the primary under its sentence, with no foot bar, no search and no Study this note',
    (tester) async {
      List<AppButtonVariant> variants(String label) => [
        for (final button in tester.widgetList<AppButton>(
          widgetWithShownText(AppButton, label),
        ))
          button.variant,
      ];
      // Control: a deck with a card offers Study this note and the search.
      var screens = await DeckScreens.open(tester, cards: {'Chat': 'cat'});
      await screens.push((deck) => DeckScreen(deck: deck));
      expect(_studyButton, findsOneWidget);
      expect(widgetWithShownText(AppTextField, 'Search cards'), findsOneWidget);
      expect(variants('Add card'), [AppButtonVariant.tonal]);
      await screens.close();

      screens = await DeckScreens.open(tester);
      await screens.push((deck) => DeckScreen(deck: deck));
      expect(shownText('No cards yet'), findsOneWidget);
      expect(_studyButton, findsNothing);
      expect(find.byType(AppTextField), findsNothing);
      expect(
        variants('Add card'),
        unorderedEquals([AppButtonVariant.tonal, AppButtonVariant.primary]),
      );
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: widgetWithShownText(AppButton, 'Add card'),
        ),
        findsOneWidget,
      );
      expect(find.byType(BottomActions), findsNothing);
      await screens.tap(widgetWithShownText(AppButton, 'Add card').first);
      expect(shownText('Enter by hand'), findsOneWidget);
      await screens.close();
    },
  );

  testWidgets(
    'opening a deck reads the text of the cards it draws, and a search the text of every card',
    (tester) async {
      final engine = _CountingEngine();
      installMarkupEngine(engine);
      addTearDown(() => installMarkupEngine(const BridgeMarkupEngine()));
      const count = 200;
      final screens = await DeckScreens.open(
        tester,
        cards: {for (var i = 0; i < count; i++) 'front $i': 'back $i'},
      );
      engine.read.clear();
      await screens.push((deck) => DeckScreen(deck: deck));

      expect(find.byType(CardBackRow), findsWidgets);
      expect(engine.read, contains('front 0'));
      expect(engine.read.length, lessThan(count ~/ 2));

      await screens.enter('Search cards', 'front ${count - 1}');
      await tester.pumpAndSettle();
      expect(find.byType(CardBackRow), findsOneWidget);
      expect(
        engine.read,
        containsAll([for (var i = 0; i < count; i++) 'front $i']),
      );
      await screens.close();
    },
  );

  testWidgets('a deck\'s name is Pretendard, never Jua, as its title', (
    tester,
  ) async {
    final screens = await DeckScreens.open(tester);
    await screens.push((deck) => DeckScreen(deck: deck));

    final style = tester.widget<Text>(shownText('French').first).style!;
    expect(style.fontFamily, appFontFamily);
    expect(style.fontWeight, FontWeight.w800);
    // Control: the style a title we write takes is Jua, so the check can fail.
    expect(AppType.deckTitle.fontFamily, appDisplayFontFamily);
    await screens.close();
  });

  testWidgets(
    'a deck with no card shows no row of its count of none, where a deck with one counts it with those learned',
    (tester) async {
      // Control: a deck with a card has its count and its learned count.
      var screens = await DeckScreens.open(tester, cards: {'Chat': 'cat'});
      await screens.push((deck) => DeckScreen(deck: deck));
      expect(find.text('Cards 1'), findsOneWidget);
      expect(find.text('0 learned'), findsOneWidget);
      await screens.close();

      screens = await DeckScreens.open(tester);
      await screens.push((deck) => DeckScreen(deck: deck));
      expect(shownText('No cards yet'), findsOneWidget);
      expect(find.textContaining('Cards'), findsNothing);
      expect(find.textContaining('learned'), findsNothing);
      await screens.close();
    },
  );
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets(
      'in the ${mode.name} theme the deck screen, its Study this note primary, meets the contrast guideline',
      (tester) async {
        final screens = await DeckScreens.open(
          tester,
          cards: cards,
          due: {'Chat'},
          themeMode: mode,
        );
        await screens.push((deck) => DeckScreen(deck: deck));
        expect(
          tester.widget<AppButton>(_studyButton).variant,
          AppButtonVariant.primary,
        );
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        expectScreenTextReadable(tester);
        await screens.close();
      },
    );
  }

  testWidgets(
    'the top bar holds + Add card in the tonal fill 44 high, over the deck\'s name on its own line, leaving Study this note the screen\'s one primary, and a Note settings button at least 44 square whose menu holds Rename, Customize note and Delete note, over the search field and no magnifier',
    (tester) async {
      final screens = await DeckScreens.open(tester, cards: cards);
      await screens.push((deck) => DeckScreen(deck: deck));
      Finder inTopBar(Finder finder) =>
          find.descendant(of: find.byType(AppBar), matching: finder);

      // The name sits under the bar, a header, over the search.
      expect(inTopBar(shownText('French')), findsNothing);
      final name = shownText('French');
      expect(
        tester.getSemantics(name),
        isSemantics(label: 'French', isHeader: true),
      );
      expect(
        tester.getRect(name).top,
        greaterThanOrEqualTo(tester.getRect(find.byType(AppBar)).bottom),
      );
      final add = inTopBar(widgetWithShownText(AppButton, 'Add card'));
      expect(tester.widget<AppButton>(add).variant, AppButtonVariant.tonal);
      expect(tester.widget<AppButton>(add).glyph, AppGlyph.cardAdd);
      expect(
        tester
            .widgetList<AppButton>(find.byType(AppButton))
            .where((button) => button.variant == AppButtonVariant.primary)
            .map((button) => button.label),
        [tester.widget<AppButton>(_studyButton).label],
      );
      final drawn = find.descendant(of: add, matching: find.byType(Material));
      expect(tester.getSize(drawn.first).height, AppSize.tapTarget);
      final settings = inTopBar(find.byTooltip('Note settings'));
      expect(settings, findsOneWidget);
      expect(tester.getSize(settings).width, greaterThanOrEqualTo(44));
      expect(tester.getSize(settings).height, greaterThanOrEqualTo(44));
      expect(find.byTooltip('Search cards'), findsNothing);

      // The search is always shown, under the bar and not in it.
      final search = widgetWithShownText(AppTextField, 'Search cards');
      expect(search, findsOneWidget);
      expect(inTopBar(find.byType(AppTextField)), findsNothing);
      expect(
        tester.getRect(search).top,
        greaterThanOrEqualTo(tester.getRect(name).bottom),
      );

      await screens.tap(find.byTooltip('Note settings'));
      final items = ['Rename', 'Customize note', 'Delete note'];
      for (final item in items) {
        expect(
          widgetWithShownText(MenuItemButton, item),
          findsOneWidget,
          reason: item,
        );
      }
      // Without sharing, the menu offers no publish.
      expect(widgetWithShownText(MenuItemButton, 'Publish'), findsNothing);
      final tops = [
        for (final item in items) tester.getTopLeft(shownText(item)).dy,
      ];
      expect(tops, orderedEquals([...tops]..sort()));
      await tester.tapAt(const Offset(20, 400));
      await tester.pumpAndSettle();
      await screens.close();
    },
  );

  testWidgets(
    'Customize note in the menu opens the covers, and a tap stores its cover, which the sheet then shows selected',
    (tester) async {
      final screens = await DeckScreens.open(tester, cards: cards);
      await screens.push((deck) => DeckScreen(deck: deck));
      Matcher selected(bool isSelected) => isSemantics(
        isButton: true,
        hasSelectedState: true,
        isSelected: isSelected,
      );
      final lighthouse = find.bySemanticsLabel('Lighthouse');
      // The page draws no cover of its own.
      expect(find.byType(NoteCover), findsNothing);

      await screens.tap(find.byTooltip('Note settings'));
      await screens.tap(shownText('Customize note'));
      expect(tester.getSemantics(lighthouse), selected(false));
      await screens.tap(lighthouse);

      expect(find.byType(BottomSheet), findsNothing);
      final stored = (await tester.runAsync(
        () => screens.repository.getDeck(screens.deck.id),
      ))!;
      expect(stored.icon, chosenCoverKey(Cover.lighthouse));
      await screens.tap(find.byTooltip('Note settings'));
      await screens.tap(shownText('Customize note'));
      expect(tester.getSemantics(lighthouse), selected(true));
      await screens.close();
    },
  );

  testWidgets(
    '"Study this note" at the top counts today\'s cards and opens a session over the deck, and the row under it counts the cards with those learned',
    (tester) async {
      final screens = await DeckScreens.open(
        tester,
        cards: cards,
        due: {'Chat'},
      );
      await screens.push((deck) => DeckScreen(deck: deck));

      // Chat was reviewed after a day's interval, so it is learning.
      expect(find.text('Cards 3'), findsOneWidget);
      expect(find.text('0 learned'), findsOneWidget);
      expect(
        tester.getSemantics(find.text('Cards 3')),
        isSemantics(label: 'Cards 3', isHeader: true),
      );
      final study = widgetWithShownText(AppButton, 'Study this note · 3');
      expect(study, findsOneWidget);
      // At the top: under the top bar, above the cards.
      expect(
        tester.getTopLeft(study).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(find.byType(AppBar)).dy),
      );
      expect(
        tester.getBottomLeft(study).dy,
        lessThanOrEqualTo(tester.getTopLeft(find.text('Cards 3')).dy),
      );

      await screens.tap(study);

      expect(screens.session, {screens.deck.id});
      await screens.close();
    },
  );

  testWidgets(
    'opened from the 노트 tab, the deck screen sits above the tab bar, which stays under it until study covers it',
    (tester) async {
      final screens = await DeckScreens.open(
        tester,
        cards: cards,
        due: {'Chat'},
        fromHome: true,
      );
      final tabs = find.bySemanticsLabel('Tabs');
      await screens.tap(
        find.descendant(of: tabs, matching: find.text('Notes')),
      );
      await screens.tap(shownText('French'));

      expect(find.byType(DeckScreen), findsOneWidget);
      expect(tabs, findsOneWidget);
      expect(
        tester.getBottomLeft(find.byType(DeckScreen)).dy,
        lessThanOrEqualTo(tester.getTopLeft(tabs).dy),
      );
      // Control: study opens over the menu, so the bar can be covered.
      await screens.tap(_studyButton);
      expect(find.byType(StudyScreen), findsOneWidget);
      expect(tabs, findsNothing);
      await screens.close();
    },
  );

  testWidgets(
    'a first session asks for the daily study minutes once, before it opens',
    (tester) async {
      final screens = await DeckScreens.open(
        tester,
        cards: cards,
        minutesAsked: false,
      );
      await screens.push((deck) => DeckScreen(deck: deck));

      await screens.tap(_studyButton);
      expect(
        shownText('How many minutes a day will you study?'),
        findsOneWidget,
      );
      expect(find.byType(StudyScreen), findsNothing);
      await waitForPicker(tester);
      await screens.tap(find.byTooltip('5 minutes less'));
      await screens.tap(shownText('Save'));

      expect(screens.session, {screens.deck.id});
      // Control: once shown, the next session opens at once.
      screens.navigator.currentState?.pop();
      await tester.pumpAndSettle();
      await screens.tap(_studyButton);
      expect(find.byType(BottomSheet), findsNothing);
      expect(screens.session, {screens.deck.id});
      await screens.close();
    },
  );

  testWidgets(
    'with nothing to study today, or no count yet or none readable, Study this note still opens a session over the deck',
    (tester) async {
      for (final (today, open, label) in [
        (
          'nothing to study',
          () =>
              DeckScreens.open(tester, cards: cards, later: cards.keys.toSet()),
          'Study this note · 0',
        ),
        (
          'no count yet',
          () => DeckScreens.open(tester, cards: cards, stalled: true),
          'Study this note',
        ),
        (
          'no count readable',
          () => DeckScreens.open(tester, cards: cards, unreadable: true),
          'Study this note',
        ),
      ]) {
        final screens = await open();
        await screens.push((deck) => DeckScreen(deck: deck));
        // The count is in the state the case names: read as zero, or not
        // read.
        expect(
          widgetWithShownText(AppButton, label),
          findsOneWidget,
          reason: today,
        );

        await screens.tap(_studyButton);

        expect(screens.session, {screens.deck.id}, reason: today);
        await screens.close();
      }
    },
  );

  testWidgets(
    'the cards are one group of rows, each whole with its back on the hatch, and a tap on a row opens that card in the editor',
    (tester) async {
      final screens = await DeckScreens.open(tester, cards: cards);
      await screens.push((deck) => DeckScreen(deck: deck));
      expect(_rowFronts(tester), ['Chat', 'Chien', 'Hund']);
      expect(_answers(tester), ['cat', 'dog', 'DOG']);
      expect(find.bySemanticsLabel('Chien, back dog'), findsOneWidget);
      // There is no switch to show or hide the backs.
      expect(find.byType(Switch), findsNothing);
      // One group holds every row, and no row draws a bar or a pencil.
      expect(find.byType(SliverAppGroup), findsOneWidget);
      for (final row in tester.widgetList(find.byType(CardBackRow))) {
        final drawn = find.descendant(
          of: find.byWidget(row),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Container ||
                (widget is DecoratedBox &&
                    widget.decoration is! HatchDecoration) ||
                widget is IconButton,
          ),
        );
        expect(drawn, findsNothing);
      }

      await screens.tap(shownText('Chien'));

      expect(find.widgetWithText(TextField, 'Chien'), findsOneWidget);
      await screens.close();
    },
  );
  testWidgets(
    'a cloze card shows its sentence with its blank filled on the hatch, read with its back',
    (tester) async {
      const cloze = ClozeContent('The capital of France is {{c1::Paris}}');
      final screens = await DeckScreens.open(tester, cards: {'Chat': 'cat'});
      await tester.runAsync(
        () => storeSides(
          screens.db,
          screens.repository,
          screens.deck.id,
          front: [cloze],
          back: [const TextContent('The capital of France is Paris')],
        ),
      );
      await screens.push((deck) => DeckScreen(deck: deck));
      final row = find.byWidgetPredicate(
        (widget) => widget is CardBackRow && widget.front.first == cloze,
      );
      expect(row, findsOneWidget);
      expect(hatchedBlanksUnder(row), ['Paris']);
      expect(
        find.bySemanticsLabel(
          'The capital of France is blank, back The capital of France is Paris',
        ),
        findsOneWidget,
      );
      // The stored back is never drawn beside the whole card.
      expect(shownText('The capital of France is Paris'), findsNothing);
      await screens.close();
    },
  );
  testWidgets(
    'each back is on the hatch under its front, in ink-2 against the front in ink',
    (tester) async {
      final screens = await DeckScreens.open(tester, cards: cards);
      await screens.push((deck) => DeckScreen(deck: deck));
      expect(find.text('Cards 3'), findsOneWidget);
      final colors = AppColors.of(tester.element(find.byType(DeckScreen)));
      final back = tester.getRect(shownText('dog'));
      final front = tester.getRect(shownText('Chien'));
      expect(back.top, greaterThan(front.bottom), reason: 'under the front');
      RichText drawn(String text) => tester.widget<RichText>(
        find
            .descendant(of: shownText(text), matching: find.byType(RichText))
            .first,
      );
      expect(drawn('dog').text.style?.color, colors.ink2);
      // Control: the front is drawn in ink.
      expect(drawn('Chien').text.style?.color, isNot(colors.ink2));
      await screens.close();
    },
  );
  for (final (name, back, read) in [
    (
      'a new cloze card, with no back,',
      const <Content>[],
      'The capital of France is Paris',
    ),
    (
      'a former cloze card whose stored back no longer matches its front',
      const [TextContent('The capital of France is Lyon')],
      'The capital of France is Paris. The capital of France is Lyon',
    ),
  ]) {
    testWidgets(
      '$name is read on its row as its 칸 revealed, its kept back after them',
      (tester) async {
        const cloze = ClozeContent('The capital of France is {{c1::Paris}}');
        final screens = await DeckScreens.open(tester);
        await tester.runAsync(
          () => storeSides(
            screens.db,
            screens.repository,
            screens.deck.id,
            front: [cloze],
            back: back,
          ),
        );
        // The setup stored the card with the back asked for.
        expect((await screens.cards()).single.back, back);
        await screens.push((deck) => DeckScreen(deck: deck));
        final row = find.byWidgetPredicate(
          (widget) => widget is CardBackRow && widget.front.first == cloze,
        );
        expect(
          find.bySemanticsLabel('The capital of France is blank, back $read'),
          findsOneWidget,
        );
        expect(row, findsOneWidget);
        await screens.close();
      },
    );
  }

  testWidgets(
    'search reads every 칸 revealed, so a cloze card\'s kept back is found',
    (tester) async {
      const cloze = ClozeContent('The capital of France is {{c1::Paris}}');
      final screens = await DeckScreens.open(tester, cards: {'Chat': 'cat'});
      // A 빈칸 card whose back differs from its filled text, which study shows.
      await tester.runAsync(
        () => storeSides(
          screens.db,
          screens.repository,
          screens.deck.id,
          front: [cloze],
          back: [const TextContent('The capital of Italy is Rome')],
        ),
      );
      await screens.push((deck) => DeckScreen(deck: deck));
      expect(find.byType(CardBackRow), findsNWidgets(2));

      final studyThisNote = find.byWidgetPredicate(
        (widget) =>
            widget is AppButton && widget.label.startsWith('Study this note'),
      );
      // Control: the whole note's count, what is mastered of it, and its study
      // button, which a search takes away.
      expect(shownText('Cards 2'), findsOneWidget);
      expect(find.textContaining('learned'), findsOneWidget);
      expect(studyThisNote, findsOneWidget);

      await screens.enter('Search cards', 'rome');
      expect(find.byType(CardBackRow), findsOneWidget);
      expect(shownText('Cards 1'), findsOneWidget);
      expect(find.textContaining('learned'), findsNothing);
      expect(studyThisNote, findsNothing);

      // Controls: a match narrows the list, the cloze card's answer is
      // searched, and a split card's back still is.
      await screens.enter('Search cards', 'nowhere');
      expect(find.byType(CardBackRow), findsNothing);
      // What is missing stands alone, the count of cards gone with them, and
      // its action brings every card back.
      expect(shownText('No card matches ‘nowhere’'), findsOneWidget);
      expect(shownText('Cards 2'), findsNothing);
      await screens.tap(shownText('Clear search'));
      expect(find.byType(CardBackRow), findsNWidgets(2));
      expect(shownText('Cards 2'), findsOneWidget);
      await screens.enter('Search cards', 'paris');
      expect(find.byType(CardBackRow), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (widget) => widget is CardBackRow && widget.front.first == cloze,
        ),
        findsOneWidget,
      );
      await screens.enter('Search cards', 'cat');
      expect(_rowFronts(tester), ['Chat']);
      await screens.close();
    },
  );

  testWidgets('the heading Cards N stays pinned while the list scrolls', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final screens = await DeckScreens.open(
      tester,
      cards: {for (var i = 0; i < 30; i++) 'word $i': 'answer $i'},
    );
    await screens.push((deck) => DeckScreen(deck: deck));

    final heading = find.text('Cards 30');
    final top = tester.getTopLeft(heading).dy;
    expect(shownText('word 0'), findsOneWidget);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
    await tester.pumpAndSettle();
    // The list scrolled past its first card and Study this note.
    expect(shownText('word 0'), findsNothing);
    expect(_studyButton, findsNothing);
    expect(tester.getTopLeft(heading).dy, lessThan(top));
    expect(
      tester.getTopLeft(heading).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(find.byType(AppBar)).dy),
    );
    semantics.dispose();
    await screens.close();
  });

  testWidgets(
    'a screen reader hears each card row as one button whose tap, hinted Edit card, opens that card',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final screens = await DeckScreens.open(tester, cards: cards);
      await screens.push((deck) => DeckScreen(deck: deck));

      final row = find.byType(CardBackRow).at(1);
      expect(
        tester.getSemantics(row),
        isSemantics(
          label: 'Chien, back dog',
          isButton: true,
          hasTapAction: true,
          onTapHint: 'Edit card',
        ),
      );
      tester
          .renderObject(row)
          .owner!
          .semanticsOwner!
          .performAction(tester.getSemantics(row).id, SemanticsAction.tap);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, 'Chien'), findsOneWidget);
      semantics.dispose();
      await screens.close();
    },
  );
  testWidgets(
    'search keeps the cards whose front or back holds the text, ignoring case',
    (tester) async {
      final screens = await DeckScreens.open(tester, cards: cards);
      await screens.push((deck) => DeckScreen(deck: deck));
      await screens.enter('Search cards', 'dog');
      expect(_rowFronts(tester), ['Chien', 'Hund']);

      await screens.enter('Search cards', 'CHAT');
      expect(_rowFronts(tester), ['Chat']);

      await screens.enter('Search cards', 'zebra');
      expect(_rowFronts(tester), isEmpty);
      expect(shownText('No card matches ‘zebra’'), findsOneWidget);

      await screens.enter('Search cards', '');
      expect(_rowFronts(tester), ['Chat', 'Chien', 'Hund']);
      await screens.close();
    },
  );

  testWidgets(
    'while searching above a phone keyboard, the first match starts under the search field and shows above the keyboard',
    (tester) async {
      final screens = await DeckScreens.open(tester, cards: cards);
      await screens.push((deck) => DeckScreen(deck: deck));
      // Control: before the search, Study this note is up.
      expect(_studyButton, findsOneWidget);

      tester.view.viewInsets = const FakeViewPadding(bottom: 336);
      addTearDown(tester.view.resetViewInsets);
      await screens.enter('Search cards', 'ch');
      await tester.pumpAndSettle();
      expect(tester.view.viewInsets.bottom, 336, reason: 'the keyboard is up');

      final first = tester.getRect(find.byType(CardBackRow).first);
      final search = tester.getRect(
        widgetWithShownText(AppTextField, 'Search cards'),
      );
      expect(first.bottom, lessThanOrEqualTo(844 - 336));
      expect(first.top - search.bottom, lessThan(AppSize.tapTarget * 2));
      expect(_studyButton, findsNothing);
      await screens.close();
    },
  );

  testWidgets('the back leaves the screen, a search typed or not', (
    tester,
  ) async {
    final screens = await DeckScreens.open(tester, cards: cards);
    await screens.push((deck) => DeckScreen(deck: deck));
    await screens.enter('Search cards', 'ch');
    expect(_rowFronts(tester), ['Chat', 'Chien']);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(DeckScreen), findsNothing);
    await screens.close();
  });

  testWidgets(
    '"Delete note" is drawn in the destructive text colour, where "Rename" is not',
    (tester) async {
      final screens = await DeckScreens.open(tester);
      await screens.push((deck) => DeckScreen(deck: deck));
      await screens.tap(find.byTooltip('Note settings'));

      final colors = AppColors.of(tester.element(shownText('Delete note')));
      expect(
        tester.widget<Text>(shownText('Delete note')).style?.color,
        colors.dontKnowText,
      );
      expect(
        tester.widget<Text>(shownText('Rename')).style?.color,
        isNot(colors.dontKnowText),
      );
      await screens.close();
    },
  );

  testWidgets(
    'the Add card sheet, titled Add card, offers photos as its one primary, then a file and by hand, each row its title alone with no line under it',
    (tester) async {
      final screens = await DeckScreens.open(tester, photoImport: true);
      await screens.push((deck) => DeckScreen(deck: deck));

      await screens.tap(shownText('Add card').first);

      final sheet = find.byType(BottomSheet);
      Finder within(Finder finder) =>
          find.descendant(of: sheet, matching: finder);
      expect(within(shownText('Add card')), findsOneWidget);
      final button = tester.widget<AppButton>(within(find.byType(AppButton)));
      expect(
        (button.label, button.variant),
        ('Photos', AppButtonVariant.primary),
      );
      final rows = within(find.byType(AppListRow));
      expect(
        [
          for (final row in tester.widgetList<AppListRow>(rows))
            (row.title, row.subtitle),
        ],
        [('Excel or CSV file', null), ('Enter by hand', null)],
      );
      await screens.close();
    },
  );

  group('the Add card sheet by what the plan leaves', () {
    ExtractionAllowance free(int used, {bool pdf = true}) =>
        ExtractionAllowance(
          limit: 3,
          period: LimitPeriod.month,
          used: used,
          photosAtOnce: 1,
          pdf: pdf ? (pagesAtOnce: 1, megabytes: 10) : null,
        );
    ExtractionAllowance plus(int used, [LimitPeriod? period]) =>
        ExtractionAllowance(
          limit: 100,
          period: period ?? LimitPeriod.month,
          used: used,
          pdf: (pagesAtOnce: 20, megabytes: 20),
        );

    /// The sheet over a deck of whoever [client] answers for, [offer] being
    /// made while given, and the ways to add a card it then went on to.
    Future<(DeckScreens, List<String>)> open(
      WidgetTester tester,
      FakeExtractionClient client, {
      Future<void> Function(BuildContext)? offer,
    }) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final imports = PhotoImports(
        pdfs: FakePdfSource(),
        client: client,
        photos: FakePhotoSource(),
        preferences: await openPreferences(tester),
        store: MemoryImportJobStore(),
        decks: DeckRepository(
          db,
          clock: DateTime.now,
          newId: () => throw UnimplementedError('not called'),
        ),
        refiner: null,
        newId: () => throw UnimplementedError('not called'),
      );
      final started = <String>[];
      final screens = await DeckScreens.open(
        tester,
        overrides: [
          photoImportsProvider.overrideWithValue(imports),
          photoLimitOfferProvider.overrideWithValue(offer),
          photoImportProvider.overrideWithValue((_, _) async {
            started.add('photo');
            return null;
          }),
          pdfImportProvider.overrideWithValue((_, _) async {
            started.add('pdf');
            return null;
          }),
        ],
        // Already January in Korea.
        clock: () => DateTime.utc(2026, 12, 31, 15),
      );
      await screens.push((deck) => DeckScreen(deck: deck));
      await screens.tap(shownText('Add card').first);
      return (screens, started);
    }

    const ways = ['Photos', 'PDF file', 'Excel or CSV file', 'Enter by hand'];

    testWidgets(
      'it says how many photos are left, and with none left looks the same without that',
      (tester) async {
        for (final (allowance, left) in [
          (free(2), '1 left this month'),
          (plus(4), '96 left this month'),
          (free(3), null),
          (plus(100), null),
        ]) {
          final (screens, _) = await open(
            tester,
            FakeExtractionClient()..todayAllowance = allowance,
          );
          for (final way in ways) {
            expect(shownText(way), findsOneWidget, reason: way);
          }
          expect(
            shownTextContaining('left this month'),
            left == null ? findsNothing : findsOneWidget,
          );
          if (left != null) expect(shownText(left), findsOneWidget);
          expect(find.byType(Dialog), findsNothing);
          expect(shownText('Learn about Plus'), findsNothing);
          await screens.close();
        }
      },
    );

    testWidgets(
      'with photos left a press goes on to them, and by hand does so with none',
      (tester) async {
        for (final (way, on) in [('Photos', 'photo'), ('PDF file', 'pdf')]) {
          final (screens, started) = await open(
            tester,
            FakeExtractionClient()..todayAllowance = free(2),
          );
          await screens.tap(shownText(way));
          expect(started, [on]);
          expect(find.byType(BottomSheet), findsNothing);
          await screens.close();
        }
        final (screens, _) = await open(
          tester,
          FakeExtractionClient()..todayAllowance = free(3),
        );
        await screens.tap(shownText('Enter by hand'));
        expect(find.byType(Mascot), findsNothing);
        expect(find.byType(BottomSheet), findsNothing);
        await screens.close();
      },
    );

    testWidgets(
      'with none left a press of photos or a PDF says so over the sheet, which closing it leaves as it was',
      (tester) async {
        for (final (allowance, sold, title, line) in [
          (
            free(3),
            true,
            "You've used this month's photos",
            'Subscribe to Plus to use more',
          ),
          (
            free(3),
            false,
            "You've used this month's photos",
            'Available again on February 1',
          ),
          (
            plus(100),
            false,
            "You've used this month's photos",
            'Available again on February 1',
          ),
          (
            plus(100, LimitPeriod.day),
            false,
            "You've used today's photos",
            'Available again tomorrow',
          ),
        ]) {
          final (screens, started) = await open(
            tester,
            FakeExtractionClient()..todayAllowance = allowance,
            offer: sold ? (_) async {} : null,
          );
          for (final way in ['Photos', 'PDF file']) {
            await screens.tap(shownText(way));
            expect(shownText(title), findsOneWidget);
            expect(shownText(line), findsOneWidget);
            expect(
              shownText('Learn about Plus'),
              sold ? findsOneWidget : findsNothing,
            );
            await screens.tap(shownText('Close'));
            expect(shownText(title), findsNothing);
            expect(find.byType(BottomSheet), findsOneWidget);
          }
          expect(started, isEmpty);
          await screens.close();
        }
      },
    );

    testWidgets(
      'once Plus is bought from there what was pressed goes on, and while it is not the sheet stays',
      (tester) async {
        for (final (way, on) in [('Photos', 'photo'), ('PDF file', 'pdf')]) {
          final client = FakeExtractionClient()..todayAllowance = free(3);
          var offers = 0;
          final (screens, started) = await open(
            tester,
            client,
            offer: (_) async {
              if (++offers == 2) client.todayAllowance = plus(3);
            },
          );
          await screens.tap(shownText(way));
          await screens.tap(shownText('Learn about Plus'));
          expect(offers, 1);
          expect(started, isEmpty);
          expect(find.byType(BottomSheet), findsOneWidget);
          await screens.tap(shownText(way));
          await screens.tap(shownText('Learn about Plus'));
          expect(offers, 2);
          expect(started, [on]);
          await screens.close();
        }
      },
    );

    testWidgets(
      'a PDF is offered while the plan is not known, which a press reads again and says where it cannot; a plan known to take none has none',
      (tester) async {
        final client = FakeExtractionClient();
        var (screens, started) = await open(tester, client);
        await screens.tap(shownText('PDF file'));
        const unread = "Couldn't check how many you have left. Try again.";
        expect(shownText(unread), findsOneWidget);
        expect(started, isEmpty);
        client.todayAllowance = free(0);
        await screens.tap(shownText('PDF file'));
        expect(started, ['pdf']);
        await screens.close();

        (screens, started) = await open(
          tester,
          FakeExtractionClient()..todayAllowance = free(0, pdf: false),
        );
        expect(shownText('Photos'), findsOneWidget);
        expect(shownText('PDF file'), findsNothing);
        await screens.close();
      },
    );
  });

  testWidgets(
    'without photo import, Add card offers by hand and a file, no photo',
    (tester) async {
      final screens = await DeckScreens.open(tester);
      await screens.push((deck) => DeckScreen(deck: deck));

      await screens.tap(shownText('Add card').first);

      expect(shownText('Photos'), findsNothing);
      expect(shownText('Excel or CSV file'), findsOneWidget);
      await screens.tap(shownText('Enter by hand'));
      expect(shownText('New card'), findsOneWidget);
      await screens.close();
    },
  );

  testWidgets(
    'Excel or CSV file adds the rows reviewed to this deck, and returns to its list',
    (tester) async {
      final pick = _OneFile('pear,배\nplum,자두');
      final screens = await DeckScreens.open(
        tester,
        cards: const {'apple': '사과'},
        overrides: [spreadsheetPickProvider.overrideWithValue(pick)],
      );
      await screens.push((deck) => DeckScreen(deck: deck));

      await screens.tap(shownText('Add card').first);
      await screens.tap(shownText('Excel or CSV file'));
      expect(shownText('Add cards from a file'), findsOneWidget);
      await screens.tap(shownText('Choose file'));
      expect(find.text('Review cards'), findsOneWidget);

      await tester.tap(widgetWithShownText(AppButton, 'Add 2 cards'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      expect(find.byType(DeckScreen), findsOneWidget);
      expect(find.text('Review cards'), findsNothing);
      final cards = (await tester.runAsync(
        () => screens.repository.listCards(screens.deck.id),
      ))!;
      expect(cards.map((card) => plainText(card.front)), [
        'apple',
        'pear',
        'plum',
      ]);
      await screens.close();
    },
  );

  testWidgets(
    "Add card's photos open photo import for this deck, and by hand the editor",
    (tester) async {
      final screens = await DeckScreens.open(tester, photoImport: true);
      await screens.push((deck) => DeckScreen(deck: deck));

      await screens.tap(shownText('Add card').first);
      await screens.tap(shownText('Photos'));
      expect(find.text('photo import'), findsOneWidget);
      expect(screens.photoImports, [screens.deck.id]);
      screens.navigator.currentState!.pop();
      await tester.pumpAndSettle();
      await screens.tap(shownText('Add card').first);
      await screens.tap(shownText('Enter by hand'));
      expect(shownText('New card'), findsOneWidget);
      await screens.close();
    },
  );

  testWidgets(
    'a photo import into another deck replaces this list with that deck, and one into this deck returns here',
    (tester) async {
      final screens = await DeckScreens.open(tester, photoImport: true);
      final other = (await tester.runAsync(
        () => screens.repository.createDeck('Spanish'),
      ))!;
      await screens.push((deck) => DeckScreen(deck: deck));

      Future<void> saveInto(Deck deck) async {
        await screens.tap(shownText('Add card').first);
        await screens.tap(shownText('Photos'));
        screens.navigator.currentState!.pop(PhotoImportSaved(deck));
        await tester.pumpAndSettle();
      }

      await saveInto(screens.deck);
      expect(shownText('French'), findsOneWidget);

      await saveInto(other);
      expect(shownText('Spanish'), findsOneWidget);
      expect(shownText('French'), findsNothing);
      screens.navigator.currentState!.pop();
      await tester.pumpAndSettle();
      expect(find.byType(DeckScreen), findsNothing);
      await screens.close();
    },
  );

  testWidgets(
    'a photo import left for adding by hand opens the editor on this deck, and one left for a spreadsheet opens the file import on it, back returning to the deck each time',
    (tester) async {
      final pick = _OneFile('pear,배');
      final screens = await DeckScreens.open(
        tester,
        photoImport: true,
        overrides: [spreadsheetPickProvider.overrideWithValue(pick)],
      );
      await screens.push((deck) => DeckScreen(deck: deck));

      Future<void> leaveFor(PhotoImportOutcome outcome) async {
        await screens.tap(shownText('Add card').first);
        await screens.tap(shownText('Photos'));
        screens.navigator.currentState!.pop(outcome);
        await tester.pumpAndSettle();
      }

      await leaveFor(AddByHandInstead(screens.deck.id));
      expect(shownText('New card'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(shownText('New card'), findsNothing);
      expect(shownText('French'), findsOneWidget);

      await leaveFor(AddFromSpreadsheetInstead(screens.deck.id));
      expect(shownText('Add cards from a file'), findsOneWidget);
      await screens.tap(shownText('Choose file'));
      await tester.tap(widgetWithShownText(AppButton, 'Add 1 card'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(shownText('French'), findsOneWidget);
      expect((await screens.cards()).map((card) => plainText(card.front)), [
        'pear',
      ]);
      await screens.close();
    },
  );

  testWidgets('the deck menu renames the deck', (tester) async {
    final screens = await DeckScreens.open(tester);
    await screens.push((deck) => DeckScreen(deck: deck));

    await screens.tap(find.byTooltip('Note settings'));
    await screens.tap(shownText('Rename'));
    await screens.enter('Note name', 'Français');
    await screens.tap(shownText('Save'));

    expect(shownText('Français'), findsOneWidget);
    final decks = await tester.runAsync(
      () => screens.repository.watchDecks().first,
    );
    expect(decks!.single.name, 'Français');
    await screens.close();
  });

  testWidgets(
    'a rename stored while the screen is open, as a sync lands one, shows in the title, the rename sheet, the delete question and the editor',
    (tester) async {
      final screens = await DeckScreens.open(tester);
      await screens.push((deck) => DeckScreen(deck: deck));
      expect(shownText('French'), findsOneWidget, reason: 'the opening name');

      await tester.runAsync(
        () => screens.repository.renameDeck(screens.deck.id, 'Français'),
      );
      await tester.pumpAndSettle();
      expect(shownText('Français'), findsOneWidget);
      expect(shownText('French'), findsNothing);

      await screens.tap(find.byTooltip('Note settings'));
      await screens.tap(shownText('Rename'));
      expect(
        tester
            .widget<EditableText>(
              find.descendant(
                of: widgetWithShownText(AppTextField, 'Note name'),
                matching: find.byType(EditableText),
              ),
            )
            .controller
            .text,
        'Français',
      );
      await tester.tapAt(const Offset(20, 100));
      await tester.pumpAndSettle();

      await screens.tap(find.byTooltip('Note settings'));
      await screens.tap(shownText('Delete note'));
      expect(shownText('Delete "Français"?'), findsOneWidget);
      await screens.tap(shownText('Cancel'));

      await screens.tap(shownText('Add card').first);
      await screens.tap(shownText('Enter by hand'));
      expect(shownText('Français'), findsOneWidget, reason: "the editor's");
      expect(shownText('French'), findsNothing);
      await screens.close();
    },
  );

  testWidgets(
    'the rename sheet opens focused on the current name, refuses an empty one, and saves on Enter',
    (tester) async {
      final screens = await DeckScreens.open(tester);
      await screens.push((deck) => DeckScreen(deck: deck));
      await screens.tap(find.byTooltip('Note settings'));
      await screens.tap(shownText('Rename'));
      EditableText field() => tester.widget<EditableText>(
        find.descendant(
          of: widgetWithShownText(AppTextField, 'Note name'),
          matching: find.byType(EditableText),
        ),
      );
      expect(field().focusNode.hasFocus, isTrue);
      expect(field().controller.text, 'French');

      await screens.enter('Note name', '  ');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.text('Enter a name'), findsOneWidget);
      expect(find.byType(BottomSheet), findsOneWidget);

      await screens.enter('Note name', 'Français');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
      final decks = await tester.runAsync(
        () => screens.repository.watchDecks().first,
      );
      expect(decks!.single.name, 'Français');
      await screens.close();
    },
  );

  testWidgets(
    'the deck menu deletes the deck after confirming, and closes it',
    (tester) async {
      final screens = await DeckScreens.open(tester, cards: cards);
      await screens.push((deck) => DeckScreen(deck: deck));

      await screens.tap(find.byTooltip('Note settings'));
      await screens.tap(shownText('Delete note'));
      expect(shownText('Its 3 cards will be deleted too.'), findsOneWidget);
      await screens.tap(shownText('Delete'));

      expect(find.byType(DeckScreen), findsNothing);
      final decks = await tester.runAsync(
        () => screens.repository.watchDecks().first,
      );
      expect(decks, isEmpty);
      await screens.close();
    },
  );

  for (final scale in [1.0, 2.0]) {
    testWidgets(
      "on a 390 wide phone at text scale $scale the empty deck's Korean line breaks only between words and is read as written",
      (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final screens = await DeckScreens.open(
          tester,
          locale: const Locale('ko'),
        );
        await screens.push((deck) => DeckScreen(deck: deck));

        const line = '아직 카드가 없어요';
        if (scale == 1) {
          expect(lineEnds(tester, line).$1, hasLength(1));
        } else {
          expectBreaksBetweenWords(tester, line);
        }
        // A screen reader reads it as written, without the joiners.
        expect(find.bySemanticsLabel(line), findsOneWidget);
        // Adding a card is the screen's one action: the header's button, and
        // the primary under the line.
        final add = shownText('카드 추가');
        expect(add, findsNWidgets(2));
        expect([
          for (var index = 0; index < 2; index++)
            tester.getTopLeft(add.at(index)).dy >
                tester.getBottomLeft(shownText(line)).dy,
        ], unorderedEquals([false, true]));
        // The mascot stands over it, above the words.
        final mascot = find.byType(Mascot);
        expect(
          tester.widget<Mascot>(mascot).expression,
          MascotExpression.thinking,
        );
        expect(
          tester.getBottomLeft(mascot).dy,
          lessThanOrEqualTo(tester.getTopLeft(shownText(line)).dy),
        );
        await screens.close();
      },
    );
  }
}
