import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/deck/deck.dart';

/// Waits until the open daily minutes sheet shows its picker, read by its
/// [more] step's tooltip, then lets it settle: the sheet reads the deck list
/// from a stream, which delivers on real time.
Future<void> waitForPicker(
  WidgetTester tester, {
  String more = '5 minutes more',
}) async {
  for (var tries = 0; find.byTooltip(more).evaluate().isEmpty; tries++) {
    if (tries == 100) fail('the sheet never showed its picker');
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

/// Stores a deck of [count] cards never answered through [decks], and gives
/// their ids.
Future<List<CardId>> storeNewCards(DeckRepository decks, int count) async {
  final deck = await decks.createDeck('French');
  return [
    for (var i = 0; i < count; i++)
      switch (await decks.addCard(
        deck.id,
        front: [TextContent('front $i')],
        back: [TextContent('back $i')],
      )) {
        CardSaved(:final card) => card.id,
        DuplicateFront() => fail('the deck held no duplicate'),
      },
  ];
}
