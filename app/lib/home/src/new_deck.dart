import 'package:flutter/material.dart';

import '../../deck/deck.dart';
import 'above_menu.dart';

/// Opens [deck]'s screen in the 노트 tab, with the add-card sheet up while
/// [addingCard].
typedef OpenDeck = void Function(Deck deck, {bool addingCard});

/// Opens 새 노트 over the menu, then the deck it made through [open].
Future<void> openNewDeck(BuildContext context, void Function(Deck) open) async {
  final made = await showNewDeckSheet(aboveMenu(context));
  if (made != null) open(made);
}
