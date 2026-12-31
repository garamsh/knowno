import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/design/theme.dart';
import 'package:knowno/l10n/app_localizations.dart';
import 'package:knowno/study/src/finish_view.dart';
import 'package:knowno/study/src/session.dart';

import '../word_breaks.dart';

Future<void> _show(
  WidgetTester tester, {
  bool met = false,
  Duration spent = Duration.zero,
  bool grew = false,
}) => tester.pumpWidget(
  ProviderScope(
    child: MaterialApp(
      theme: lightTheme,
      locale: const Locale('ko'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: FinishView(
        finish: SessionFinish(
          cards: 2,
          timeSpent: spent,
          met: met,
          streak: 0,
          week: const [],
          grass: 0,
          grew: grew,
          metFrom: null,
        ),
        onDone: () {},
      ),
    ),
  ),
);

void main() {
  for (final (spent, line) in [
    (Duration.zero, '1분도 안 걸렸어요'),
    (const Duration(milliseconds: 59999), '1분도 안 걸렸어요'),
    (const Duration(minutes: 1), '1분 걸렸어요'),
    (const Duration(milliseconds: 60001), '2분 걸렸어요'),
  ]) {
    testWidgets(
      'after ${spent.inMilliseconds} ms the finished screen reads $line',
      (tester) async {
        await _show(tester, spent: spent);
        expect(shownText(line), findsOneWidget);
      },
    );
  }

  for (final (met, title) in [(true, '2장\n공부했어요!'), (false, '2장\n공부했어요')]) {
    testWidgets('the day ${met ? 'met' : 'not met'} is titled by it', (
      tester,
    ) async {
      await _show(tester, met: met);
      expect(shownText(title), findsOneWidget);
    });
  }

  for (final (met, grew, says) in [
    (true, true, true),
    // A full grass grows no more.
    (true, false, false),
    (false, true, false),
  ]) {
    testWidgets(
      'the day ${met ? 'met' : 'not met'} and the grass '
      '${grew ? 'grown' : 'not grown'}, it '
      '${says ? 'says' : 'does not say'} so',
      (tester) async {
        await _show(tester, met: met, grew: grew);
        expect(shownText('오늘만큼 풀이 자랐어요'), says ? findsOneWidget : findsNothing);
      },
    );
  }
}
