import '../../media/media.dart';
import 'card_frame.dart';
import 'card_key.dart';
import 'content.dart';

/// Identifies a deck.
extension type const DeckId(String value) {}

/// Identifies a card.
extension type const CardId(String value) {}

/// One or more decks studied together; never empty.
final class DeckSelection {
  /// The selection of [first] and every deck in [rest].
  DeckSelection(DeckId first, [Iterable<DeckId> rest = const []])
    : ids = Set.unmodifiable({first, ...rest});

  final Set<DeckId> ids;

  /// The selection of [decks], or null when there is none.
  static DeckSelection? of(Iterable<DeckId> decks) =>
      decks.isEmpty ? null : DeckSelection(decks.first, decks.skip(1));
}

/// Where a deck stands with the server's screening (ADR 0238), which the
/// device learns when it publishes and on each pull: one state, so a deck
/// cannot be public and refused at once. Only [PublicDeck] is shown to
/// others.
sealed class DeckVisibility {
  const DeckVisibility();

  /// Whether the owner asked for the deck to be public and the server has
  /// not turned that down: checking, held or public. Such a deck can be made
  /// private.
  bool get requested => switch (this) {
    PrivateDeck() || RefusedDeck() => false,
    CheckingDeck() || HeldDeck() || PublicDeck() => true,
  };
}

/// Only its owner sees the deck; the default.
final class PrivateDeck extends DeckVisibility {
  const PrivateDeck();
}

/// Published at [publishedAt] and being checked by rules; not yet visible.
final class CheckingDeck extends DeckVisibility {
  const CheckingDeck(this.publishedAt);

  final DateTime publishedAt;
}

/// Published at [publishedAt] and waiting for an admin; not visible.
final class HeldDeck extends DeckVisibility {
  const HeldDeck(this.publishedAt);

  final DateTime publishedAt;
}

/// The screening found something that cannot be public; the deck is private
/// until its owner fixes it and publishes again.
final class RefusedDeck extends DeckVisibility {
  const RefusedDeck();
}

/// Others can find, preview and copy the deck, since [publishedAt].
final class PublicDeck extends DeckVisibility {
  const PublicDeck(this.publishedAt);

  final DateTime publishedAt;
}

/// The state `publish-note` answers and the server stores for a deck; the
/// device holds it as a [DeckVisibility].
enum DeckPublication {
  private,
  checking,
  held,
  refused,
  public;

  /// The state stored as [name]; [private] for one this build does not know.
  static DeckPublication fromName(String name) {
    for (final state in values) {
      if (state.name == name) return state;
    }
    return private;
  }
}

/// A named collection of cards.
final class Deck {
  const Deck({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    this.visibility = const PrivateDeck(),
    this.description,
    this.icon,
    this.image,
  });

  final DeckId id;
  final String name;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DeckVisibility visibility;

  /// What the owner wrote about the deck when publishing it, if anything.
  final String? description;

  /// What the deck stores for its cover: the owner's choice or its cards'
  /// (`coverOf`); null while neither chose.
  final String? icon;

  /// The photo the owner chose before the covers, drawn in place of the
  /// cover (ADR 0325); null for none.
  final MediaId? image;
}

/// Where a card came from: the editor writes [manual], photo import
/// [import], and a copy of another user's public deck [copy].
enum CardSource { manual, import, copy }

/// A card without its content: what a day's count and a deck's progress are
/// made from.
final class DatedCard {
  const DatedCard({required this.id, required this.createdAt});

  final CardId id;
  final DateTime createdAt;
}

/// A card inside a deck.
final class Card implements DatedCard {
  const Card({
    required this.id,
    required this.deckId,
    required this.front,
    required this.back,
    required this.cardKey,
    required this.source,
    required this.createdAt,
    required this.updatedAt,
    this.originDeckId,
    this.template,
    this.templateVersion,
    this.cells,
  });

  @override
  final CardId id;
  final DeckId deckId;
  final List<Content> front;
  final List<Content> back;
  final CardKey cardKey;
  final CardSource source;
  @override
  final DateTime createdAt;
  final DateTime updatedAt;

  /// The public deck a [CardSource.copy] card was copied from; null for any
  /// other card.
  final DeckId? originDeckId;

  /// The template the card was made from, as stored: `flip`, `cloze`,
  /// `table`, or one a later build added. It only decides how the editor
  /// opens the card; null until the card's first write in a build that
  /// records it (ADR 0106).
  final String? template;

  /// The version of [template] the card was written in; null with it.
  final int? templateVersion;

  /// The 칸 list a framed card stores, of which [front] and [back] are the
  /// projection; null on an earlier card (ADR 0137). Read through [cellsOf].
  final List<Cell>? cells;
}
