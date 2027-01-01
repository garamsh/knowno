import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/design/app_button.dart';
import 'package:knowno/design/mascot.dart';
import 'package:knowno/design/screen_skeleton.dart';
import 'package:knowno/design/theme.dart';
import 'package:knowno/design/word_break.dart';
import 'package:knowno/design/empty_state.dart';

import 'harness.dart';
import '../word_breaks.dart';

const _phone = Size(390, 844);

/// Pumps [state] as the body of a tab's screen.
Future<void> _pump(
  WidgetTester tester,
  Widget state, {
  double scale = 1,
  ThemeMode mode = ThemeMode.light,
}) async {
  await tester.binding.setSurfaceSize(_phone);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      theme: lightTheme,
      darkTheme: darkTheme,
      themeMode: mode,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: ScreenSkeleton(title: 'Notes', topLevel: true, body: [state]),
    ),
  );
  await tester.pumpAndSettle();
}

Widget _state({
  bool first = false,
  String? line,
  VoidCallback? onPressed,
  String title = 'Nothing here',
}) => SliverEmptyState(
  first: first,
  title: title,
  line: line,
  action: (label: 'Do this', onPressed: onPressed ?? () {}),
);

void main() {
  testWidgets(
    'breaks a line that does not fit where it says to, and cuts neither side at a large text size',
    (tester) async {
      const line = 'Retake,$clauseBreak or type';
      final first = shownText('Retake, ');
      final second = shownText('or type');

      await _pump(tester, _state(line: line));
      expect(tester.getTopLeft(second).dy, tester.getTopLeft(first).dy);
      expect(find.bySemanticsLabel('Retake, or type'), findsOneWidget);

      await _pump(tester, _state(line: line), scale: 2);
      expect(
        tester.getTopLeft(second).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(first).dy),
      );

      await _pump(tester, _state(line: line), scale: 3.12);
      for (final side in [first, second]) {
        expect(tester.getRect(side).left, greaterThanOrEqualTo(0));
        expect(tester.getRect(side).right, lessThanOrEqualTo(_phone.width));
      }
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'stands in the middle between the header and the foot, under one title and one action, with nothing to scroll',
    (tester) async {
      var pressed = 0;
      await _pump(tester, _state(line: 'Try', onPressed: () => pressed++));

      final header =
          tester.getRect(find.byType(ScreenHeader)).bottom + AppSpace.s12;
      final top = tester.getRect(shownText('Nothing here')).top;
      final bottom = tester.getRect(find.byType(AppButton)).bottom;
      final foot = _phone.height - AppSpace.s24;
      expect(top - header, moreOrLessEquals(foot - bottom, epsilon: 1));
      expect(
        tester
            .state<ScrollableState>(find.byType(Scrollable))
            .position
            .maxScrollExtent,
        0,
      );
      expect(shownText('Try'), findsOneWidget);
      await tester.tap(shownText('Do this'));
      expect(pressed, 1);
    },
  );

  testWidgets(
    'the first of a list has the thinking mascot over it and the primary, and a search with nothing found neither',
    (tester) async {
      AppButtonVariant variant() =>
          tester.widget<AppButton>(find.byType(AppButton)).variant;

      await _pump(tester, _state(first: true));
      expect(
        tester.widget<Mascot>(find.byType(Mascot)).expression,
        MascotExpression.thinking,
      );
      expect(variant(), AppButtonVariant.primary);

      await _pump(tester, _state());
      expect(find.byType(Mascot), findsNothing);
      expect(variant(), AppButtonVariant.secondary);
    },
  );

  testWidgets(
    'keeps 40 over and under it and scrolls where the screen has less room than it takes',
    (tester) async {
      await _pump(
        tester,
        _state(first: true, title: 'Nothing here to list yet, ' * 6),
        scale: 2,
      );
      final position = tester
          .state<ScrollableState>(find.byType(Scrollable))
          .position;
      expect(position.maxScrollExtent, greaterThan(0));
      expect(
        tester.getRect(find.byType(Mascot)).top,
        moreOrLessEquals(
          tester.getRect(find.byType(ScreenHeader)).bottom + AppSpace.s12 + 40,
          epsilon: 1,
        ),
      );
      position.jumpTo(position.maxScrollExtent);
      await tester.pump();
      expect(
        tester.getRect(find.byType(AppButton)).bottom,
        moreOrLessEquals(_phone.height - AppSpace.s24 - 40, epsilon: 8),
      );
    },
  );

  testWidgets('a failure shows what it failed on over its words, says them as '
      'they come, and has no button of its own', (tester) async {
    await _pump(
      tester,
      const SliverEmptyState(
        title: 'Not read',
        line: 'Later',
        picture: SizedBox.square(key: Key('photo'), dimension: 106),
      ),
    );
    expect(find.byType(Mascot), findsNothing);
    expect(find.byType(AppButton), findsNothing);
    expect(
      tester.getRect(find.byKey(const Key('photo'))).bottom,
      lessThan(tester.getRect(shownText('Not read')).top),
    );
    for (final words in ['Not read', 'Later']) {
      expect(
        tester.getSemantics(shownText(words)),
        isSemantics(isLiveRegion: true, label: words),
      );
    }
  });

  testWidgets('meets the contrast and tap target guidelines in both themes', (
    tester,
  ) async {
    for (final mode in themeModes.keys) {
      await _pump(tester, _state(first: true, line: 'Try'), mode: mode);
      await meetsGuidelines(tester);
      await _pump(tester, _state(line: 'Try'), mode: mode);
      await meetsGuidelines(tester);
    }
  });
}
