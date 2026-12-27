import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/home/src/progress_bar.dart';
import 'package:knowno/design/theme.dart';

/// The parts of a bar 300 wide, each its colour and width, left to right.
Future<List<(Color, double)>> _parts(
  WidgetTester tester, {
  int mastered = 0,
  int learning = 0,
  int fresh = 0,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: lightTheme,
      home: Center(
        child: SizedBox(
          width: 300,
          child: ProgressBar(
            mastered: mastered,
            learning: learning,
            fresh: fresh,
            semanticsLabel: '$mastered, $learning, $fresh',
          ),
        ),
      ),
    ),
  );
  final found = find.descendant(
    of: find.byType(ProgressBar),
    matching: find.byType(ColoredBox),
  );
  return [
    for (final element in found.evaluate())
      (
        (element.widget as ColoredBox).color,
        // To a hundredth, past the floating point of the shares.
        (tester.getSize(find.byElementPredicate((e) => e == element)).width *
                    100)
                .round() /
            100,
      ),
  ];
}

void main() {
  const colors = AppColors.light;

  testWidgets('each part is as wide as its share, with a gap between', (
    tester,
  ) async {
    expect(await _parts(tester, mastered: 1, learning: 1, fresh: 2), [
      (colors.accent, 74),
      (colors.progressLearning, 74),
      (colors.progressNew, 148),
    ]);
    expect(await _parts(tester, learning: 1, fresh: 2), [
      (colors.progressLearning, 99.33),
      (colors.progressNew, 198.67),
    ]);
  });

  testWidgets('new cards alone, or one card, fill the bar with their part', (
    tester,
  ) async {
    expect(await _parts(tester, fresh: 6), [(colors.progressNew, 300)]);
    expect(await _parts(tester, learning: 1), [(colors.progressLearning, 300)]);
  });

  testWidgets('one card among thousands still shows, out of the widest part', (
    tester,
  ) async {
    expect(await _parts(tester, mastered: 1, learning: 1, fresh: 2998), [
      (colors.accent, ProgressBar.minPart),
      (colors.progressLearning, ProgressBar.minPart),
      (colors.progressNew, 296 - 2 * ProgressBar.minPart),
    ]);
  });

  testWidgets('a screen reader reads the words it is given', (tester) async {
    await _parts(tester, mastered: 1, fresh: 2);
    expect(find.bySemanticsLabel('1, 0, 2'), findsOneWidget);
  });
}
