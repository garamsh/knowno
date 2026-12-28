import 'package:drift/native.dart';
import 'package:flutter/material.dart' hide Card;
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/database/database.dart';
import 'package:knowno/deck/deck.dart';
import 'package:knowno/design/theme.dart';
import 'package:knowno/l10n/app_localizations.dart';
import 'package:knowno/sharing/sharing.dart';
import 'package:knowno/sharing/src/failure_message.dart';

import '../word_breaks.dart';
import 'fakes.dart';

/// A server that fails a card report as no expected failure does.
class _BrokenServer extends FakeSharingServer {
  @override
  Future<void> reportCard(ReportReason reason, List<Cell> card) async =>
      throw StateError('could not write ${plainText(sidesOf(card).front)}');
}

/// A button that reports one of [cards], as the photo import's ⋯ does.
Future<FakeSharingServer> _report(
  WidgetTester tester,
  List<({String front, String back})> cards, {
  Locale? locale,
  FakeSharingServer? on,
}) async {
  final db = AppDatabase(NativeDatabase.memory());
  addTearDown(db.close);
  final server = on ?? FakeSharingServer();
  final sharing = SharingService(
    server: server,
    decks: DeckRepository(db, clock: DateTime.now, newId: () => 'id'),
    reachability: FakeReachability(true),
    clock: DateTime.now,
  );
  await tester.pumpWidget(
    MaterialApp(
      theme: lightTheme,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => sharing.reportMadeCard(context, [
              for (final card in cards)
                [TextCell.literal(front: card.front, back: card.back)],
            ]),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return server;
}

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.tap(shownText(text));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the picked card is sent with the picked reason', (tester) async {
    final server = await _report(tester, [
      (front: 'perro', back: 'dog'),
      (front: 'gato', back: 'cat'),
    ]);

    await _tap(tester, 'gato');
    await _tap(tester, 'Next');
    expect(
      shownText('What the chosen card says is sent with your report.'),
      findsOneWidget,
    );
    expect(shownText('Spam'), findsNothing);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
      reason: 'nothing is chosen for the user',
    );
    await _tap(tester, 'Wrong content');
    await _tap(tester, 'Report');

    expect(server.cardReports, [(ReportReason.wrong, 'gato', 'cat')]);
    expect(shownText("Reported. We'll review it."), findsOneWidget);
  });

  testWidgets('a single card is not asked for, and leaving sends nothing', (
    tester,
  ) async {
    final server = await _report(tester, [(front: 'perro', back: 'dog')]);

    expect(shownText('Why are you reporting this card?'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    expect(server.cardReports, isEmpty);
  });

  testWidgets('an error nothing expects says the report failed, and is '
      'recorded without the card\'s text', (tester) async {
    await _report(tester, [(front: 'perro', back: 'dog')], on: _BrokenServer());
    await _tap(tester, 'Wrong content');
    final recorded = <FlutterErrorDetails>[];
    final onError = FlutterError.onError;
    FlutterError.onError = recorded.add;
    await _tap(tester, 'Report');
    FlutterError.onError = onError;

    final l10n = AppLocalizations.of(tester.element(find.byType(Scaffold)));
    expect(
      shownText(describeSharingFailure(l10n, SharingFailed(Exception('any')))),
      findsOneWidget,
    );
    expect(recorded.single.exception, StateError);
    expect('${recorded.single}', isNot(contains('perro')));
  });

  testWidgets('the notice of a report breaks only between words at text scale '
      '3.12', (tester) async {
    tester.view.physicalSize = const Size(390, 844) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _report(tester, [
      (front: 'perro', back: 'dog'),
    ], locale: const Locale('ko'));
    await _tap(tester, '틀린 내용');
    await _tap(tester, '신고');

    tester.platformDispatcher.textScaleFactorTestValue = 3.12;
    await tester.pumpAndSettle();

    expectBreaksBetweenWords(tester, '신고했어요. 검토할게요.');
  });
}
