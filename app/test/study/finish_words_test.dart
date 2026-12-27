import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/design/theme.dart';
import 'package:knowno/l10n/app_localizations.dart';
import 'package:knowno/study/src/finish_view.dart';
import 'package:knowno/study/src/session.dart';

import '../word_breaks.dart';

void main() {
  for (final (spent, line) in [
    (Duration.zero, '2장, 1분도 안 걸렸어요'),
    (const Duration(milliseconds: 59999), '2장, 1분도 안 걸렸어요'),
    (const Duration(minutes: 1), '2장, 1분 걸렸어요'),
    (const Duration(milliseconds: 60001), '2장, 2분 걸렸어요'),
  ]) {
    testWidgets(
      'after ${spent.inMilliseconds} ms the finished screen reads $line',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: lightTheme,
              locale: const Locale('ko'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              home: FinishView(
                finish: SessionFinish(
                  kind: FinishKind.extra,
                  cards: 2,
                  timeSpent: spent,
                  streak: 0,
                  week: const [],
                  left: (cards: 0, minutes: 0),
                ),
                onDone: () {},
                onGoOn: () {},
              ),
            ),
          ),
        );
        expect(shownText(line), findsOneWidget);
      },
    );
  }
}
