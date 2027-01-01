import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/deck/src/marked_text.dart';

/// The fills [MarkedText] drew, and the boxes of the glyphs of [answer] in the
/// same coordinates, for a text of `앞 [answer] 뒤` in a column [width] wide.
Future<(List<RRect>, List<Rect>)> _pump(
  WidgetTester tester,
  String answer,
  double width,
) async {
  const colour = Color(0xFF123456);
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: SizedBox(
          width: width,
          child: MarkedText(
            color: colour,
            child: Text.rich(
              TextSpan(
                style: const TextStyle(fontSize: 10),
                children: [
                  const TextSpan(text: '앞'),
                  TextSpan(
                    text: ' $answer ',
                    style: TextStyle(backgroundColor: markOf(colour)),
                  ),
                  const TextSpan(text: '뒤'),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  final fills = <RRect>[];
  expect(
    find.byType(MarkedText),
    paints..everything((method, arguments) {
      if (method == #drawRRect) fills.add(arguments.first as RRect);
      return true;
    }),
  );
  final paragraph = tester.renderObject<RenderParagraph>(find.byType(RichText));
  final glyphs = paragraph.getBoxesForSelection(
    TextSelection(baseOffset: 2, extentOffset: 2 + answer.length),
  );
  return (fills, [for (final box in glyphs) box.toRect()]);
}

void main() {
  testWidgets('a mark is rounded and as far from its text on either side', (
    tester,
  ) async {
    final (fills, glyphs) = await _pump(tester, '가나다', 200);

    final fill = fills.single;
    expect(fill.tlRadiusX, greaterThan(0));
    final text = glyphs.reduce((a, b) => a.expandToInclude(b));
    expect(text.left - fill.left, moreOrLessEquals(4));
    expect(fill.right - text.right, moreOrLessEquals(4));
  });

  testWidgets('a mark that wraps has a fill on each line', (tester) async {
    final (fills, _) = await _pump(tester, '가나다라 마바사아', 70);

    expect(fills, hasLength(2));
    expect(fills.first.center.dy, lessThan(fills.last.center.dy));
    // Four letters of 10 on each line, the space the line breaks at left out.
    for (final fill in fills) {
      expect(fill.width, moreOrLessEquals(40 + 2 * 4));
    }
  });
}
