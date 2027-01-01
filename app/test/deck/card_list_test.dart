import 'package:flutter/material.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/database/database.dart';
import 'package:knowno/deck/deck.dart';
import 'package:knowno/deck/src/image_block.dart';
import 'package:knowno/deck/src/marked_text.dart';
import 'package:knowno/design/theme.dart';
import 'package:knowno/l10n/app_localizations.dart';
import 'package:knowno/media/media.dart';
import 'package:uuid/uuid.dart';

import '../design/harness.dart';
import '../media/fakes.dart';
import '../word_breaks.dart';

import 'whole_cards.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets(
    'a row draws a card converted from its sides: a cloze whole, its blanks '
    "marked, and a text card's back unmarked beside its front",
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          home: const Scaffold(
            body: Column(
              children: [
                CardBackRow(
                  key: Key('whole'),
                  front: [
                    ClozeContent('The capital of France is {{c1::Paris}}'),
                  ],
                  back: [TextContent('The capital of France is Paris')],
                ),
                CardBackRow(
                  key: Key('plain'),
                  front: [TextContent('Chat')],
                  back: [TextContent('cat')],
                ),
              ],
            ),
          ),
        ),
      );

      Iterable<Decoration> marksOver(Finder of) => tester
          .widgetList<DecoratedBox>(
            find.ancestor(of: of, matching: find.byType(DecoratedBox)),
          )
          .map((box) => box.decoration)
          .where(isHidden);
      final whole = find.byKey(const Key('whole'));
      expect(markedBlanksUnder(whole), ['Paris']);
      expect(
        find.descendant(of: whole, matching: shownText('cat')),
        findsNothing,
      );
      // The text card keeps its back, with no mark: its place tells it.
      final plain = find.byKey(const Key('plain'));
      expect(markedBlanksUnder(plain), isEmpty);
      expect(marksOver(shownText('cat')), isEmpty);
      expect(
        tester.getTopLeft(shownText('cat')).dx,
        greaterThan(tester.getTopRight(shownText('Chat')).dx),
      );
    },
  );

  testWidgets(
    'a row starts a cloze near its first blank where its lines would not '
    'reach it, and as written where they do',
    (tester) async {
      Future<RichText> row(String text) async {
        await pumpComponent(
          tester,
          Center(
            child: SizedBox(
              width: 360,
              child: CardBackRow(front: [ClozeContent(text)], back: const []),
            ),
          ),
        );
        return tester.widget<RichText>(
          find.descendant(
            of: find.byType(CardBackRow),
            matching: find.byType(RichText),
          ),
        );
      }

      /// Whether the blank's last character ends inside the lines shown.
      bool shows(String answer) {
        final text = tester.renderObject<RenderParagraph>(
          find.descendant(
            of: find.byType(CardBackRow),
            matching: find.byType(RichText),
          ),
        );
        final plain = text.text.toPlainText();
        final end = plain.indexOf(answer) + answer.length;
        final boxes = text.getBoxesForSelection(
          TextSelection(baseOffset: end - 1, extentOffset: end),
        );
        return boxes.isNotEmpty && boxes.last.bottom <= text.size.height + 1;
      }

      final far = await row(
        '${'one two three four five six seven eight nine ten ' * 6}'
        'the {{c1::moon}} rose',
      );
      final plain = far.text.toPlainText().replaceAll('\u2060', '');
      expect(far.maxLines, 8);
      expect(plain, startsWith('…'));
      expect(plain, endsWith('the  moon  rose'));
      expect(markedBlanksUnder(find.byType(CardBackRow)), ['moon']);
      expect(shows('n'), isTrue);

      // Control: a blank the lines reach leaves the text as written.
      final near = await row(
        'one {{c1::moon}} two three four five six seven eight nine ten '
        'eleven twelve thirteen fourteen fifteen sixteen',
      );
      expect(
        near.text.toPlainText().replaceAll('\u2060', ''),
        startsWith('one  moon  two'),
      );
    },
  );

  testWidgets(
    'a row given nothing to open is no button and has no hint, read as its '
    'front then its back, where one given a callback is a button that edits',
    (tester) async {
      final handle = tester.ensureSemantics();
      Future<void> pump(VoidCallback? onOpen) => tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          home: Scaffold(
            body: CardBackRow(
              front: const [TextContent('Chat')],
              back: const [TextContent('cat')],
              onOpen: onOpen,
            ),
          ),
        ),
      );
      final row = find.bySemanticsLabel('Chat, back cat');

      await pump(null);
      expect(
        tester.getSemantics(row),
        isSemantics(
          label: 'Chat, back cat',
          isButton: false,
          hasTapAction: false,
        ),
      );
      expect(
        find.descendant(
          of: find.byType(CardBackRow),
          matching: find.byType(InkWell),
        ),
        findsNothing,
      );

      // Control: given a callback, the same row is a button that edits.
      var opened = 0;
      await pump(() => opened++);
      expect(
        tester.getSemantics(row),
        isSemantics(
          label: 'Chat, back cat',
          isButton: true,
          hasTapAction: true,
          onTapHint: 'Edit card',
        ),
      );
      await tester.tap(find.byType(CardBackRow));
      expect(opened, 1);
      handle.dispose();
    },
  );

  testWidgets(
    'a deck row draws a long Korean cloze sentence on a 390 wide phone cut at '
    'its line cap, inside the row and broken only between words, its blanks '
    'marked (#477, #629)',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844) * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('ko'),
          home: Scaffold(
            body: ListView(
              padding: const EdgeInsets.all(AppSpace.s16),
              children: [
                CardBackRow(
                  front: [
                    ClozeContent(
                      '3인칭 재귀칭은 높임에서 {{c1::당신}} 를 쓰고 예사에서는 '
                      '{{c2::자기}} 를 쓰며 낮춤에서는 저를 쓰는데 '
                      '${'이는 문장의 주어를 다시 가리킬 때 쓰인다 ' * 10}',
                    ),
                  ],
                  back: const [],
                  onOpen: () {},
                ),
              ],
            ),
          ),
        ),
      );

      final row = find.byType(CardBackRow);
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(of: row, matching: find.byType(RichText)),
      );
      final plain = paragraph.text.toPlainText();
      // The sentence laid out alone at the paragraph's width: its full
      // height and its lines.
      final whole = TextPainter(
        text: paragraph.text,
        textDirection: paragraph.textDirection,
        textScaler: paragraph.textScaler,
      )..layout(maxWidth: paragraph.size.width);
      addTearDown(whole.dispose);
      final ends = <int>[];
      for (var offset = 0; offset < plain.length;) {
        offset = whole.getLineBoundary(TextPosition(offset: offset)).end;
        ends.add(offset);
      }
      // It wraps past the cap at this width, so the cut is tested.
      expect(ends.length, greaterThan(8));
      // The row shows its first lines, cut with an ellipsis.
      expect(paragraph.didExceedMaxLines, isTrue);
      expect(paragraph.size.height, lessThan(whole.height));
      expect(markedBlanksUnder(row), ['당신', '자기']);
      final text = tester.getRect(
        find.descendant(of: row, matching: find.byType(RichText)),
      );
      final bounds = tester.getRect(row);
      expect(text.top, greaterThanOrEqualTo(bounds.top));
      expect(text.bottom, lessThanOrEqualTo(bounds.bottom));
      bool space(String char) => char == ' ' || char == ' ';
      // The first line, the one the cut leaves whole, breaks between words.
      final end = ends.first;
      expect(
        space(plain[end - 1]) || space(plain[end]),
        isTrue,
        reason: 'a break at $end in "$plain"',
      );
    },
  );

  group('a whole card with a kept back', () {
    const cloze = ClozeContent('The capital is {{c1::Paris}}');
    const front = [cloze];
    const back = [TextContent('on the Seine')];

    Future<void> pump(WidgetTester tester, Widget row) => tester.pumpWidget(
      MaterialApp(
        theme: lightTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: Scaffold(body: row),
      ),
    );

    testWidgets('its deck row shows the back on the hatch, and reads it after '
        'the answer', (tester) async {
      await pump(tester, CardBackRow(front: front, back: back, onOpen: () {}));
      expect(shownText('on the Seine'), findsOneWidget);
      expect(markedBlanksUnder(find.byType(CardBackRow)), ['Paris']);
      expect(
        find.bySemanticsLabel(
          'The capital is blank, back The capital is Paris. on the Seine',
        ),
        findsOneWidget,
      );
    });

    testWidgets('a row draws the 칸 a framed card stores, a back in the 칸 it '
        'was written on', (tester) async {
      const cells = [
        BlankCell(cloze),
        TextCell(front: 'one'),
        TextCell(front: 'two', back: 'of two'),
      ];
      final sides = sidesOf(cells);
      await pump(
        tester,
        CardBackRow(front: sides.front, back: sides.back, cells: cells),
      );
      double top(String text) => tester.getTopLeft(shownText(text)).dy;
      expect(top('one'), lessThan(top('two')));
      expect(top('two'), lessThan(top('of two')));
    });
  });

  group('a card list row shows each kind whole, what study hides '
      'marked (#629)', () {
    Future<void> pumpRow(
      WidgetTester tester,
      List<Cell> cells, {
      ThemeMode themeMode = ThemeMode.light,
      VoidCallback? onOpen,
      // Two sides to draw as they are, in place of [cells].
      ({List<Content> front, List<Content> back})? split,
    }) {
      final sides = split ?? sidesOf(cells);
      // A store whose files no test writes: a photo is drawn as its
      // fallback, which has the photo's frame.
      final media = MediaStore(
        AppDatabase(NativeDatabase.memory()),
        FakeMediaServer(),
        directory: unusedMediaDirectory,
        clock: DateTime.now,
        newId: const Uuid().v7,
      );
      return pumpComponent(
        tester,
        ProviderScope(
          overrides: [mediaStoreProvider.overrideWithValue(media)],
          // In a scroll view, as the card list lays its rows out: as tall
          // as their content.
          child: SingleChildScrollView(
            child: CardBackRow(
              front: sides.front,
              back: sides.back,
              cells: split == null ? cells : null,
              onOpen: onOpen ?? () {},
            ),
          ),
        ),
        themeMode: themeMode,
      );
    }

    /// The marks [of] sits in.
    Iterable<Decoration> marksOver(WidgetTester tester, Finder of) => tester
        .widgetList<DecoratedBox>(
          find.ancestor(of: of, matching: find.byType(DecoratedBox)),
        )
        .map((box) => box.decoration)
        .where(isHidden);

    for (final MapEntry(key: themeMode, value: colors) in themeModes.entries) {
      testWidgets('a 글 shows its front and its back side by side, neither '
          'marked, both in ink, in ${themeMode.name}', (tester) async {
        await pumpRow(tester, const [
          TextCell(front: '조선의 최고 법전은?', back: '경국대전'),
        ], themeMode: themeMode);
        final front = shownText('조선의 최고 법전은?');
        final back = shownText('경국대전');
        expect(
          tester.getTopLeft(back).dx,
          greaterThan(tester.getTopRight(front).dx),
        );
        expect(marksOver(tester, back), isEmpty);
        expect(marksOver(tester, front), isEmpty);
        final drawn = tester.widget<RichText>(
          find.descendant(of: back, matching: find.byType(RichText)).first,
        );
        expect(drawn.text.style?.color, colors.ink);
      });

      testWidgets('a blank is filled plain, in ${themeMode.name}', (
        tester,
      ) async {
        await pumpRow(tester, const [
          BlankCell(ClozeContent('The capital is {{c1::Paris}}')),
        ], themeMode: themeMode);
        final fills = <Color>[];
        for (final text in tester.widgetList<RichText>(find.byType(RichText))) {
          text.text.visitChildren((span) {
            if (span.style?.backgroundColor case final fill?) fills.add(fill);
            return true;
          });
        }
        expect(fills, [colors.hidden.withValues(alpha: 0)]);
        expect(find.byType(MarkedText), paints..rrect(color: colors.hidden));
      });
    }

    testWidgets('a 단어 shows its word, and its meanings beside it', (
      tester,
    ) async {
      await pumpRow(tester, const [
        WordCell(
          term: 'ephemeral',
          senses: [CardSense(meaning: '덧없는')],
          ask: WordAsk.term,
        ),
      ]);
      expect(marksOver(tester, shownText('덧없는')), isEmpty);
      expect(
        tester.getTopLeft(shownText('덧없는')).dx,
        greaterThan(tester.getTopRight(shownText('ephemeral')).dx),
      );
    });

    testWidgets('a 빈칸 shows its sentence with each blank filled and marked, '
        'none empty', (tester) async {
      await pumpRow(tester, const [
        BlankCell(ClozeContent('세종대왕은 {{c1::1443}}년에 {{c2::훈민정음}}을 창제했다.')),
      ]);
      final row = find.byType(CardBackRow);
      expect(markedBlanksUnder(row), ['1443', '훈민정음']);
      expect(blanksUnder(row), {
        '1443': true,
        '훈민정음': true,
      }, reason: 'none empty');
    });

    testWidgets('a 표 shows its first three rows, its hidden cells marked, '
        'and how many rows it leaves', (tester) async {
      await pumpRow(tester, const [
        BlankCell(
          TableContent(
            columns: ['왕', '업적'],
            rows: [
              ['태종', '호패법'],
              ['세종', '훈민정음'],
              ['세조', '직전법'],
              ['성종', '경국대전'],
              ['연산군', '무오사화'],
            ],
            blanks: [
              (row: 0, column: 1),
              (row: 1, column: 1),
              (row: 2, column: 1),
              (row: 3, column: 1),
              (row: 4, column: 1),
            ],
          ),
        ),
      ]);
      expect(markedBlanksUnder(find.byType(CardBackRow)), [
        '호패법',
        '훈민정음',
        '직전법',
      ]);
      expect(find.text('2 more rows'), findsOneWidget);
      expect(find.textContaining('성종'), findsNothing);
      // Control: a shown cell is drawn.
      expect(find.textContaining('태종'), findsOneWidget);
      // The head alone is bold, its two cells the table's first.
      final cells = tester.widgetList<Text>(
        find.descendant(of: find.byType(Table), matching: find.byType(Text)),
      );
      expect(cells.map((cell) => cell.style?.fontWeight), [
        FontWeight.w700,
        FontWeight.w700,
        for (var cell = 0; cell < 6; cell++) AppType.body.fontWeight,
      ]);
      final spans = <TextStyle?>[];
      for (final cell in cells) {
        cell.textSpan?.visitChildren((span) {
          spans.add(span.style);
          return true;
        });
      }
      expect(spans.map((style) => style?.fontWeight), everyElement(isNull));
      // The first column starts where the line under the table does.
      final left = tester.getTopLeft(find.text('2 more rows')).dx;
      final table = find.byType(Table);
      for (final first in [0, 2]) {
        final cell = find.descendant(of: table, matching: find.byType(Text));
        expect(tester.getTopLeft(cell.at(first)).dx, left);
      }
    });

    testWidgets('a side\'s 사진 thumbnail is decoded at the pixels it covers', (
      tester,
    ) async {
      await pumpRow(
        tester,
        const [],
        split: (
          front: const [
            ImageContent(media: MediaId('m'), width: 1200, height: 1600),
          ],
          back: const [TextContent('뒤')],
        ),
      );
      expect(
        tester.widget<ImagePhoto>(find.byType(ImagePhoto)).decodeWidth,
        (AppSize.tapTarget * tester.view.devicePixelRatio).ceil(),
      );
    });

    testWidgets('a 사진 draws its photo at the thumbnail height, each box '
        'filled over it, and its answers beside it, the row no taller than '
        'the photo', (tester) async {
      await pumpRow(tester, const [
        BlankCell(
          ImageContent(
            media: MediaId('m'),
            width: 1200,
            height: 800,
            boxes: [
              ImageBox(id: 'a', x: 0.1, y: 0.1, w: 0.3, h: 0.2, answer: '한양'),
              ImageBox(id: 'b', x: 0.5, y: 0.6, w: 0.3, h: 0.2, answer: '개성'),
            ],
          ),
        ),
      ]);
      for (final id in ['a', 'b']) {
        final box = tester.widget<DecoratedBox>(
          find.descendant(
            of: find.byKey(ValueKey(('listed box', id))),
            matching: find.byType(DecoratedBox),
          ),
        );
        expect(box.decoration, predicate(isHidden));
      }
      final answers = shownText('한양, 개성');
      expect(answers, findsOneWidget);
      expect(marksOver(tester, answers), isEmpty);
      // The photo's frame: the thumbnail's height at the photo's 3:2.
      final frame = tester.getRect(
        find
            .ancestor(
              of: find.byKey(const ValueKey(('listed box', 'a'))),
              matching: find.byType(Stack),
            )
            .first,
      );
      expect(frame.height, AppSize.listedPhoto);
      // The photo is decoded at the pixels it is drawn in, not its own.
      expect(
        tester.widget<ImagePhoto>(find.byType(ImagePhoto)).decodeWidth,
        (frame.width * tester.view.devicePixelRatio).ceil(),
      );
      // Its corners are rounded, as the thumbnail's are.
      final clip = find.ancestor(
        of: find.byKey(const ValueKey(('listed box', 'a'))),
        matching: find.byType(ClipRRect),
      );
      expect(tester.getRect(clip.first), frame);
      expect(
        tester.widget<ClipRRect>(clip.first).borderRadius,
        BorderRadius.circular(AppSpace.s8),
      );
      expect(frame.width, AppSize.listedPhoto * 3 / 2);
      expect(tester.getTopLeft(answers).dx, greaterThan(frame.right));
      expect(
        tester.getSize(find.byType(CardBackRow)).height,
        // A row alone keeps the gap after it.
        frame.height + 2 * AppSpace.s12 + AppSpace.s8,
      );
    });

    testWidgets('a long card is cut at the row\'s line cap on each side, '
        'each with an ellipsis, and a tap still opens it', (tester) async {
      var opened = 0;
      final long = List.filled(200, '낱말').join(' ');
      await pumpRow(tester, [
        TextCell(front: '앞 $long', back: '뒤 $long'),
      ], onOpen: () => opened++);
      RenderParagraph paragraph(String start) => tester
          .renderObjectList<RenderParagraph>(
            find.descendant(
              of: find.byType(CardBackRow),
              matching: find.byType(RichText),
            ),
          )
          .firstWhere((text) => text.text.toPlainText().startsWith(start));
      for (final start in ['앞', '뒤']) {
        final text = paragraph(start);
        expect(text.maxLines, 8, reason: start);
        expect(text.overflow, TextOverflow.ellipsis, reason: start);
        expect(text.didExceedMaxLines, isTrue, reason: start);
      }
      await tester.tap(find.byType(CardBackRow));
      expect(opened, 1);
    });
  });
}
