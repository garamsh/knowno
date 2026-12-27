import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/design/app_icon.dart';
import 'package:knowno/design/theme.dart';
import 'package:knowno/sharing/src/choices.dart';

import '../word_breaks.dart';

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    theme: lightTheme,
    home: Scaffold(body: child),
  ),
);

Color? _fill(WidgetTester tester, String title) => tester
    .widget<Material>(
      find
          .ancestor(of: shownText(title), matching: find.byType(Material))
          .first,
    )
    .color;

void main() {
  testWidgets('a segment chosen is on the primary fill, a press chooses '
      'another, and one not enabled does nothing', (tester) async {
    final chosen = <int>[];
    await _pump(
      tester,
      Segments(
        choices: const [
          (title: 'One', value: 1),
          (title: 'Two', value: 2),
          (title: 'Three', value: 3),
        ],
        chosen: 1,
        enabled: const {1, 2},
        onChosen: chosen.add,
      ),
    );

    expect(_fill(tester, 'One'), AppColors.light.primary);
    expect(_fill(tester, 'Two'), AppColors.light.surface);
    await tester.tap(shownText('Two'));
    await tester.tap(shownText('Three'));
    expect(chosen, [2]);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
  });

  testWidgets('the chosen row alone has a check, and a tap chooses a row', (
    tester,
  ) async {
    final chosen = <int>[];
    await _pump(
      tester,
      ChoiceRows(
        choices: const [(title: 'One', value: 1), (title: 'Two', value: 2)],
        chosen: 2,
        onChosen: chosen.add,
      ),
    );

    final check = tester.getCenter(find.byType(AppIcon));
    expect(find.byType(AppIcon), findsOneWidget);
    expect(check.dy, tester.getCenter(shownText('Two')).dy);
    await tester.tap(shownText('One'));
    expect(chosen, [1]);
  });
}
