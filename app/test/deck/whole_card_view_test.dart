import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/deck/src/card_frame.dart';
import 'package:knowno/deck/src/content.dart';
import 'package:knowno/deck/src/whole_card_view.dart';
import 'package:knowno/design/theme.dart';
import 'package:knowno/media/media.dart';

import '../design/harness.dart';
import 'whole_cards.dart';
import '../word_breaks.dart';

void main() {
  const cloze = ClozeContent('The capital is {{c1::Paris}} today');

  /// The blank's span under the card.
  TextSpan blankSpan(WidgetTester tester) {
    TextSpan? found;
    for (final paragraph in tester.widgetList<RichText>(
      find.descendant(
        of: find.byType(WholeCardView),
        matching: find.byType(RichText),
      ),
    )) {
      paragraph.text.visitChildren((span) {
        if (span is TextSpan && blankAnswer(span.text ?? '') == 'Paris') {
          found = span;
        }
        return true;
      });
    }
    return found ?? (throw StateError('no blank drawn'));
  }

  for (final MapEntry(key: themeMode, value: colors) in themeModes.entries) {
    testWidgets('an empty blank is a gap of its answer\'s width over a muted '
        'underline, with no fill, and a filled one keeps the brand tint, in '
        '${themeMode.name}', (tester) async {
      Future<Size> pump({required bool revealed}) async {
        await pumpComponent(
          tester,
          WholeCardView(const [cloze], revealed: revealed, style: AppType.back),
          themeMode: themeMode,
        );
        return tester.getSize(
          find.descendant(
            of: find.byType(WholeCardView),
            matching: find.byType(RichText),
          ),
        );
      }

      final empty = await pump(revealed: false);
      final style = blankSpan(tester).style!;
      expect(style.backgroundColor, isNull, reason: 'no grey bar');
      expect(style.color?.a, 0, reason: 'the answer is not drawn');
      expect(style.decoration, TextDecoration.underline);
      expect(style.decorationColor, colors.muted);
      expect(isEmptyBlank(style), isTrue);
      expect(blanksUnder(find.byType(WholeCardView)), {'Paris': false});

      // Control: filled, the same span is drawn on the brand tint, and the
      // line keeps its size, so the gap was the answer's width.
      final filled = await pump(revealed: true);
      expect(blankSpan(tester).style!.backgroundColor, colors.brandTint);
      expect(blanksUnder(find.byType(WholeCardView)), {'Paris': true});
      expect(filled, empty);
    });
  }

  for (final MapEntry(key: themeMode, value: colors) in themeModes.entries) {
    testWidgets('on study\'s cards an empty blank is a box on the hatch three '
        'ems wide at its line\'s height whatever its answer, with no '
        'underline and no answer, and a filled one its answer on the hatch, '
        'in ${themeMode.name} (#635)', (tester) async {
      const short = ClozeContent('{{c1::A}} is short');
      const long = ClozeContent('{{c1::A much longer answer}} is long');
      for (final (block, answer) in [
        (short, 'A'),
        (long, 'A much longer answer'),
      ]) {
        await pumpComponent(
          tester,
          WholeCardView.studied(
            [BlankCell(block)],
            revealed: false,
            style: AppType.back,
          ),
          themeMode: themeMode,
        );
        final card = find.byType(WholeCardView);
        expect(boxedBlanksUnder(card), 1);
        final hatch = tester.widget<DecoratedBox>(
          find.descendant(
            of: find.byKey(const Key('emptyBlank')),
            matching: find.byType(DecoratedBox),
          ),
        );
        expect(
          hatch.decoration,
          isA<BoxDecoration>().having(
            (it) => it.color,
            'color',
            colors.hiddenBox,
          ),
        );
        final box = tester.getSize(find.byKey(const Key('emptyBlank')));
        expect(box.width, AppType.back.fontSize! * blankEms);
        expect(
          box.height,
          AppType.back.fontSize! * AppType.back.height! - AppSpace.s4,
        );
        // No underline and no answer anywhere in the sentence.
        expect(blanksUnder(card), isEmpty);
        expect(find.textContaining(answer), findsNothing);
      }

      // Control: revealed, the answer is drawn on the hatch's paint, and the
      // box is gone.
      await pumpComponent(
        tester,
        const WholeCardView.studied(
          [BlankCell(long)],
          revealed: true,
          style: AppType.back,
        ),
        themeMode: themeMode,
      );
      expect(boxedBlanksUnder(find.byType(WholeCardView)), 0);
      expect(markedBlanksUnder(find.byType(WholeCardView)), [
        'A much longer answer',
      ]);
    });
  }

  testWidgets('on study\'s cards a box grows with its hint, drawn at the '
      'caption size inside the card, and never with its answer', (
    tester,
  ) async {
    const hint = 'the name of the function that adds all of the numbers';
    Future<Size> box(String text, {double scale = 1}) async {
      await pumpComponent(
        tester,
        MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(scale)),
          child: Center(
            child: WholeCardView.studied(
              [BlankCell(ClozeContent(text))],
              revealed: false,
              style: AppType.back,
              width: 240,
            ),
          ),
        ),
      );
      final box = tester.renderObject<RenderBox>(
        find.byKey(const Key('emptyBlank')),
      );
      return MatrixUtils.transformRect(
        box.getTransformTo(null),
        Offset.zero & box.size,
      ).size;
    }

    double drawnHintSize() {
      final text = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.byKey(const Key('emptyBlank')),
          matching: find.byType(RichText),
        ),
      );
      final scale = text.getTransformTo(null).getMaxScaleOnAxis();
      return text.text.style!.fontSize! * scale;
    }

    final bare = await box('{{c1::A}} is short');
    final hinted = await box('{{c1::A::$hint}} is short');
    expect(drawnHintSize(), AppType.caption.fontSize);
    expect(hinted.width, greaterThan(bare.width));
    expect(hinted.width, lessThanOrEqualTo(240));
    expect(hinted.height, greaterThan(bare.height));
    // The answer's length moves nothing.
    expect(await box('{{c1::A much longer answer::$hint}} is short'), hinted);
    // At twice the text size the box is twice as large, its hint as well.
    expect(
      await box('{{c1::A}} is short', scale: 2),
      Size(bare.width * 2, bare.height * 2),
    );
    await box('{{c1::A::$hint}} is short', scale: 2);
    expect(drawnHintSize(), AppType.caption.fontSize! * 2);
    // The measure makes room for the hint too.
    expect(
      boxedText(const ClozeContent('{{c1::A::$hint}}')).length,
      greaterThan(boxedText(const ClozeContent('{{c1::A}}')).length),
    );
  });

  testWidgets('on study\'s cards a box is joined to the non-space text it '
      'touches, inside bold and italic too, and drawn as measured (#635)', (
    tester,
  ) async {
    const joiner = '\u2060';
    const box = '\uFFFC';
    Future<String> drawn(String text, {required bool revealed}) async {
      await pumpComponent(
        tester,
        WholeCardView.studied(
          [BlankCell(ClozeContent(text))],
          revealed: revealed,
          style: AppType.back,
        ),
      );
      return tester
          .widget<RichText>(
            find.descendant(
              of: find.byType(WholeCardView),
              matching: find.byType(RichText),
            ),
          )
          .text
          .toPlainText();
    }

    for (final (text, joined) in [
      ('{{c1::A}}, {{c2::B}}.', '$box$joiner, $box$joiner.'),
      ('a{{c1::A}}b', 'a$joiner$box${joiner}b'),
      ('x {{c1::A}} y', 'x $box y'),
      ('**a**{{c1::A}}_b_', 'a$joiner$box${joiner}b'),
      ('{{c1::A}}**, b**', '$box$joiner, b'),
      ('{{c1::A}}{{c2::B}}', '$box$joiner$box'),
    ]) {
      final plain = await drawn(text, revealed: false);
      expect(plain, joined, reason: text);
      // The measure agrees with what is drawn.
      expect(
        boxedText(ClozeContent(text)),
        plain.replaceAll(box, List.filled(blankEms, '\u3000').join(joiner)),
        reason: text,
      );
    }
    // Control: revealed, the answers are drawn as before, with no joiner.
    expect(
      await drawn('{{c1::A}}, {{c2::B}}.', revealed: true),
      isNot(contains(joiner)),
    );
  });

  testWidgets('a Korean cloze sentence breaks only between words, its blank '
      'included, and reads as written (#454)', (tester) async {
    const korean = ClozeContent(
      '낮에는 친구들과 함께 춤을 추고 밤에는 {{c1::조용히}} 노래를 부르며 하루를 보냈어요',
    );
    await pumpComponent(
      tester,
      const SizedBox(
        width: 180,
        child: WholeCardView([korean], revealed: false, style: AppType.back),
      ),
      themeMode: ThemeMode.light,
    );
    final paragraph = tester.renderObject<RenderParagraph>(
      find.descendant(
        of: find.byType(WholeCardView),
        matching: find.byType(RichText),
      ),
    );
    final plain = paragraph.text.toPlainText();
    final lines = TextPainter(
      text: paragraph.text,
      textDirection: paragraph.textDirection,
      textScaler: paragraph.textScaler,
    )..layout(maxWidth: paragraph.size.width);
    addTearDown(lines.dispose);
    final ends = <int>[];
    for (var offset = 0; offset < plain.length;) {
      offset = lines.getLineBoundary(TextPosition(offset: offset)).end;
      ends.add(offset);
    }
    // It wraps at this width, so where it breaks is tested.
    expect(ends.length, greaterThan(2));
    bool space(String char) => char == ' ' || char == '\u00a0';
    for (final end in ends.take(ends.length - 1)) {
      expect(
        space(plain[end - 1]) || space(plain[end]),
        isTrue,
        reason: 'a break at $end in "$plain"',
      );
    }
    // The joiners are not read: the card reads as its words.
    expect(find.bySemanticsLabel(RegExp('^낮에는 친구들과 함께 춤을')), findsOneWidget);
  });

  group('a whole card of 칸', () {
    const blank = BlankCell(cloze);
    const glue = TextCell(front: 'Title', back: 'Added');
    const word = WordCell(
      term: 'apple',
      senses: [CardSense(meaning: '사과')],
      ask: WordAsk.term,
    );
    const meaningFirst = WordCell(
      term: 'apple',
      senses: [CardSense(meaning: '사과')],
      ask: WordAsk.meaning,
    );
    final photo = PlacedCell(
      const ImageContent(media: MediaId('m'), width: 4, height: 3),
      CellSide.back,
    );

    List<String> order(WidgetTester tester) => [
      for (final text in tester.widgetList<RichText>(
        find.descendant(
          of: find.byType(WholeCardView),
          matching: find.byType(RichText),
        ),
      ))
        text.text
            .toPlainText()
            .replaceAll('⁠', '')
            .trim()
            .replaceAll(RegExp(r'\s+'), ' '),
    ];

    TextStyle styleOf(WidgetTester tester, String text) =>
        tester.widget<Text>(shownText(text)).style!;

    testWidgets('before the reveal it draws a 글\'s front as a title, a 단어\'s '
        'asked side and the blank empty, in order', (tester) async {
      await pumpComponent(
        tester,
        const WholeCardView.cells(
          [glue, word, blank],
          revealed: false,
          style: AppType.front,
        ),
      );
      expect(order(tester), ['Title', 'apple', 'The capital is Paris today']);
      expect(styleOf(tester, 'Title').fontSize, AppType.wholeFront.fontSize);
      expect(blanksUnder(find.byType(WholeCardView)), {'Paris': false});
      expect(shownText('Added'), findsNothing);
      expect(find.textContaining('사과'), findsNothing);
    });

    for (final MapEntry(key: themeMode, value: colors) in themeModes.entries) {
      testWidgets('after it each added part is under its larger first part '
          'in ink2, the blank filled, in ${themeMode.name}', (tester) async {
        await pumpComponent(
          tester,
          const WholeCardView.cells(
            [glue, word, blank],
            revealed: true,
            style: AppType.front,
          ),
          themeMode: themeMode,
        );
        expect(order(tester), [
          'Title',
          'Added',
          'apple',
          '사과',
          'The capital is Paris today',
        ]);
        final added = styleOf(tester, 'Added');
        expect(added.fontSize, 18);
        expect(added.fontWeight, AppType.wholeAdded.fontWeight);
        expect(styleOf(tester, 'Title').fontSize, 20);
        expect(added.color, colors.ink2);
        expect(blanksUnder(find.byType(WholeCardView)), {'Paris': true});
      });
    }

    testWidgets("a 단어 asking its meaning shows the meaning first, the word "
        'added', (tester) async {
      await pumpComponent(
        tester,
        const WholeCardView.cells(
          [meaningFirst, blank],
          revealed: false,
          style: AppType.front,
        ),
      );
      expect(find.textContaining('사과'), findsOneWidget);
      expect(find.text('apple'), findsNothing);
    });

    testWidgets('a 글 with a back alone draws nothing before the reveal', (
      tester,
    ) async {
      await pumpComponent(
        tester,
        const WholeCardView.cells(
          [blank, TextCell(back: 'Only after')],
          revealed: false,
          style: AppType.front,
        ),
      );
      expect(order(tester), hasLength(1));
      expect(shownText('Only after'), findsNothing);
    });

    testWidgets('in a list row\'s style an added part keeps the row\'s size', (
      tester,
    ) async {
      await pumpComponent(
        tester,
        const WholeCardView.cells(
          [glue, blank],
          revealed: true,
          style: AppType.label,
        ),
      );
      expect(styleOf(tester, 'Added').fontSize, AppType.label.fontSize);
      expect(styleOf(tester, 'Added').color, AppColors.light.ink2);
      expect(styleOf(tester, 'Added').fontWeight, FontWeight.w400);
    });

    testWidgets('in a card list\'s row an added part is read in ink at body '
        'size, the shown part keeping the row\'s size', (tester) async {
      await pumpComponent(
        tester,
        const WholeCardView.listed([glue, blank], style: AppType.label),
      );
      TextStyle rich(String text) => tester
          .widgetList<Text>(find.byType(Text))
          .firstWhere(
            (t) =>
                (t.textSpan?.toPlainText() ?? t.data ?? '')
                    .replaceAll('\u2060', '')
                    .trim() ==
                text,
          )
          .style!;
      expect(rich('Added').fontSize, AppType.body.fontSize);
      expect(rich('Added').color, AppColors.light.ink);
      expect(rich('Added').fontWeight, AppType.body.fontWeight);
      // Control: the shown part keeps the row's size.
      expect(rich('Title').fontSize, AppType.label.fontSize);
    });

    testWidgets('a card list\'s table starts its header and cells at their '
        'left, and a card\'s keeps them centred', (tester) async {
      const table = BlankCell(
        TableContent(
          columns: ['왕', '업적'],
          rows: [
            ['세종', '훈민정음'],
          ],
          blanks: [],
        ),
      );
      Set<TextAlign> aligns(String text) => {
        for (final t in tester.widgetList<Text>(find.textContaining(text)))
          t.textAlign ?? TextAlign.start,
      };

      await pumpComponent(
        tester,
        const WholeCardView.listed([table], style: AppType.label),
      );
      for (final text in ['왕', '훈민정음']) {
        expect(aligns(text), {TextAlign.start}, reason: text);
      }

      // Control: the same table on a card.
      await pumpComponent(
        tester,
        const WholeCardView.cells(
          [table],
          revealed: true,
          style: AppType.front,
        ),
      );
      for (final text in ['왕', '훈민정음']) {
        expect(aligns(text), {TextAlign.center}, reason: text);
      }
    });

    test('a photo on the back is a part after the reveal alone', () {
      final cells = [blank, photo];
      expect(partsOf(cells, revealed: false), hasLength(1));
      expect(partsOf(cells, revealed: true), [
        (block: cloze, added: false),
        (block: photo.block, added: true),
      ]);
    });
  });

  group('the 칸 a card of two sides is drawn from', () {
    test('a block this build cannot show is kept, after the 칸 it knows', () {
      const later = UnsupportedContent('video', {'media': 'm1'});
      final cells = cellsToDraw([cloze, later], [const TextContent('kept')]);
      expect(cells, [
        const BlankCell(cloze),
        const TextCell(back: 'kept'),
        const UnknownCell(later),
      ]);
      expect(isDrawnWhole(cells), isTrue);
      // Control: the same block with no blank beside it stays split.
      expect(isDrawnWhole(cellsToDraw([later], const [])), isFalse);
    });
  });
}
