import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/design/app_button.dart';
import 'package:knowno/design/home_grass.dart';
import 'package:knowno/design/home_scene.dart';
import 'package:knowno/design/theme.dart';
import 'package:knowno/l10n/app_localizations.dart';
import 'package:knowno/study/src/finish_view.dart';
import 'package:knowno/study/src/session.dart';
import 'package:knowno/study/src/streak_days.dart';
import 'package:knowno/study/src/study_days.dart';

/// Shows a finish on a 2-day streak whose session met the day from [metFrom],
/// "완료" closing it onto an empty screen.
Future<void> _show(
  WidgetTester tester, {
  required double? metFrom,
  bool disableAnimations = false,
}) => tester.pumpWidget(
  ProviderScope(
    child: MaterialApp(
      theme: lightTheme,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(disableAnimations: disableAnimations),
        child: child!,
      ),
      initialRoute: '/finish',
      routes: {
        '/': (_) => const SizedBox(),
        '/finish': (context) => FinishView(
          finish: SessionFinish(
            kind: FinishKind.extra,
            cards: 2,
            timeSpent: const Duration(minutes: 1),
            streak: 2,
            week: [
              for (var day = 8; day < 15; day++)
                (
                  date: DateTime.utc(2026, 10, day),
                  state: day < 13 ? const DayMissed() : const DayMet(),
                ),
            ],
            grass: 5,
            grew: metFrom != null,
            left: (cards: 0, minutes: 0),
            metFrom: metFrom,
          ),
          onDone: () => Navigator.pop(context),
          onGoOn: () {},
        ),
      },
    ),
  ),
);

/// How each day of the week is drawn on its way to being met.
List<DayMeeting?> _meetings(WidgetTester tester) => [
  for (final paint in tester.widgetList<CustomPaint>(
    find.descendant(
      of: find.byType(StreakDays),
      matching: find.byType(CustomPaint),
    ),
  ))
    if (paint.painter case DayPainter(:final meeting)) meeting,
];

String _count(WidgetTester tester) => tester
    .widgetList<RichText>(
      find.descendant(
        of: find.byType(StreakDays),
        matching: find.byType(RichText),
      ),
    )
    .first
    .text
    .toPlainText(includeSemanticsLabels: false);

/// How far the grass has grown by the day, on the ground and on the hill.
double _grass(WidgetTester tester) {
  final HomeGrass(:growing) = tester.widget(find.byType(HomeGrass));
  final hill = tester.widget<HomeScene>(find.byType(HomeScene)).growing;
  expect(hill?.value, growing?.value);
  return growing?.value ?? 1;
}

double _line(WidgetTester tester) => tester
    .widget<FadeTransition>(
      find.descendant(
        of: find.byType(FinishView),
        matching: find.byType(FadeTransition),
      ),
    )
    .opacity
    .value;

void main() {
  setUp(() => homeSceneMoves = false);
  tearDown(() => homeSceneMoves = true);

  testWidgets(
    'a day met by the session fills from where it stood, then its check comes with the new count, the grass grows, and then the line under it shows, read as they end throughout',
    (tester) async {
      final semantics = tester.ensureSemantics();
      await _show(tester, metFrom: 0.4);
      expect(_meetings(tester).take(6), everyElement(isNull));
      expect(_meetings(tester).last, (share: 0.4, check: 0.0));
      expect(_count(tester), '1-day streak');
      expect(find.bySemanticsLabel('2-day streak'), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp(r'Today: goal met$')),
        findsOneWidget,
      );

      await tester.pump(const Duration(milliseconds: 250));
      expect(_meetings(tester).last!.share, closeTo(0.7, 0.01));
      expect(_meetings(tester).last!.check, 0);
      await tester.pump(const Duration(milliseconds: 350));
      expect(_meetings(tester).last!.share, 1);
      expect(_meetings(tester).last!.check, closeTo(0.5, 0.01));
      expect(_count(tester), '2-day streak');
      expect(_grass(tester), 0);
      await tester.pump(const Duration(milliseconds: 500));
      expect(_grass(tester), closeTo(0.5, 0.01));
      await tester.pump(const Duration(milliseconds: 400));
      expect(_grass(tester), 1);
      expect(_line(tester), 0);
      await tester.pump(const Duration(milliseconds: 201));
      expect(_meetings(tester).last, isNull);
      expect(_line(tester), 1);
      semantics.dispose();
    },
  );

  for (final (name, metFrom, still) in [
    ('under reduce motion', 0.4, true),
    ('where the session did not meet the day', null, false),
  ]) {
    testWidgets('$name the finished screen shows at once as it ends', (
      tester,
    ) async {
      await _show(tester, metFrom: metFrom, disableAnimations: still);
      expect(_meetings(tester), everyElement(isNull));
      expect(_meetings(tester), hasLength(7));
      expect(_count(tester), '2-day streak');
      expect(_grass(tester), 1);
      expect(_line(tester), 1);
    });
  }

  testWidgets('"완료" works while today fills, and stops it there', (
    tester,
  ) async {
    await _show(tester, metFrom: 0.4);
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(find.byType(AppButton));
    await tester.pump();
    final left = _meetings(tester).last;
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(FinishView), findsOneWidget);
    expect(_meetings(tester).last, left);
    await tester.pumpAndSettle();
    expect(find.byType(FinishView), findsNothing);
  });
}
