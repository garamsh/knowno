import 'package:drift/native.dart';
import 'package:flutter/material.dart' hide Card;
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/database/database.dart';
import 'package:knowno/deck/deck.dart';
import 'package:knowno/design/theme.dart';
import 'package:knowno/l10n/app_localizations.dart';
import 'package:knowno/sharing/sharing.dart';

import '../word_breaks.dart';
import 'fakes.dart';

/// A button that reports one of [cards], as the photo import's ⋯ does.
Future<FakeSharingServer> _report(
  WidgetTester tester,
  List<({String front, String back})> cards,
) async {
  final db = AppDatabase(NativeDatabase.memory());
  addTearDown(db.close);
  final server = FakeSharingServer();
  final sharing = SharingService(
    server: server,
    decks: DeckRepository(db, clock: DateTime.now, newId: () => 'id'),
    reachability: FakeReachability(true),
    clock: DateTime.now,
  );
  await tester.pumpWidget(
    MaterialApp(
      theme: lightTheme,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => sharing.reportMadeCard(context, [
              for (final card in cards)
                (
                  front: [TextContent(card.front)],
                  back: [TextContent(card.back)],
                ),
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
    expect(find.text("Reported. We'll review it."), findsOneWidget);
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
}
