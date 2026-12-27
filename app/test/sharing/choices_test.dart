import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/design/app_list_row.dart';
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
          .ancestor(of: find.text(title), matching: find.byType(Material))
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
    await tester.tap(find.text('Two'));
    await tester.tap(find.text('Three'));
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

    final check = tester.getCenter(find.byType(Icon));
    expect(find.byType(Icon), findsOneWidget);
    expect(check.dy, tester.getCenter(find.text('Two')).dy);
    await tester.tap(find.text('One'));
    expect(chosen, [1]);
  });

  testWidgets('a row says what its value has under the title, and a row with '
      'nothing to say has its title alone', (tester) async {
    const choices = [(title: 'One', value: 1), (title: 'Two', value: 2)];
    await _pump(
      tester,
      ChoiceRows(
        choices: choices,
        chosen: null,
        subtitleOf: (value) => 'under $value',
        onChosen: (_) {},
      ),
    );
    final row = find.ancestor(
      of: find.text('Two'),
      matching: find.byType(AppListRow),
    );
    final under = find.descendant(of: row, matching: shownText('under 2'));
    expect(
      tester.getTopLeft(under).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(find.text('Two')).dy),
    );

    await _pump(
      tester,
      ChoiceRows(choices: choices, chosen: null, onChosen: (_) {}),
    );
    expect(shownTextContaining('under'), findsNothing);
    expect(find.text('Two'), findsOneWidget);
  });
}
