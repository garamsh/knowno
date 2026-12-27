import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/design/app_button.dart';
import 'package:knowno/design/app_icon.dart';
import 'package:knowno/design/theme.dart';
import 'package:knowno/l10n/app_localizations.dart';
import 'package:knowno/photo_import/src/failure.dart';
import 'package:knowno/photo_import/src/failure_message.dart';
import 'package:knowno/photo_import/src/failure_view.dart';

import '../word_breaks.dart';

void main() {
  Future<void> open(
    WidgetTester tester,
    PhotoImportFailure failure,
    Locale locale,
    List<FailureAction> actions,
  ) => tester.pumpWidget(
    MaterialApp(
      theme: lightTheme,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: locale,
      home: FailureView(
        failure: failure,
        image: null,
        onOpenPhoto: () {},
        actions: actions,
      ),
    ),
  );

  for (final failure in const [ModelFailed(), NoCardsFound()]) {
    testWidgets('$failure says what to do and that it cost nothing, none of it '
        'red, over its two ways on', (tester) async {
      final taps = <String>[];
      await open(tester, failure, const Locale('en'), [
        (label: 'First', onTap: () => taps.add('first')),
        (label: 'Second', onTap: () => taps.add('second')),
      ]);
      final l10n = lookupAppLocalizations(const Locale('en'));
      final (title, body) = describeNoCards(l10n, failure);
      expect(find.bySemanticsLabel(title), findsOneWidget);
      expect(find.bySemanticsLabel(body), findsOneWidget);
      expect(body, contains(l10n.photoNotCounted));
      for (final text in tester.widgetList<Text>(find.byType(Text))) {
        expect(text.style?.color, isNot(AppColors.light.dontKnowText));
      }
      expect(find.byType(AppIcon), findsOneWidget, reason: 'the close alone');
      final buttons = tester.widgetList<AppButton>(find.byType(AppButton));
      expect(
        [for (final button in buttons) button.variant],
        [AppButtonVariant.secondary, AppButtonVariant.primary],
      );
      for (final button in buttons) {
        button.onPressed!();
      }
      expect(taps, ['second', 'first'], reason: 'the first is the primary');
    });
  }

  test('a try that did cost, or may have, or was never made, says nothing of the cost', () {
    final l10n = lookupAppLocalizations(const Locale('en'));
    for (final failure in const [
      PhotoLimitReached(limit: 10, period: LimitPeriod.month),
      PhotoAccessDenied('denied'),
      NoAnswerInTime(),
    ]) {
      final (_, body) = describeNoCards(l10n, failure);
      expect(body, isNot(contains(l10n.photoNotCounted)));
    }
  });

  testWidgets(
    'the refused-access message breaks only between Korean words on a phone, '
    'and reads as written (#454)',
    (tester) async {
      tester.view
        ..physicalSize = const Size(390, 844)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final semantics = tester.ensureSemantics();
      await open(
        tester,
        const PhotoAccessDenied('denied'),
        const Locale('ko'),
        const [],
      );
      final message = describePhotoImportFailure(
        lookupAppLocalizations(const Locale('ko')),
        const PhotoAccessDenied('denied'),
      );

      expectBreaksBetweenWords(tester, message);
      expect(find.bySemanticsLabel(message), findsOneWidget);
      semantics.dispose();
    },
  );
}
