import 'dart:convert';
import 'dart:typed_data';

import '../../deck/deck.dart';

/// The most characters [InWords] holds, as `String.length` counts them.
const maxAskChars = 300;

/// The most characters a [TextMaterial] holds, as `String.length` counts them.
const maxMaterialChars = 20000;

/// The most cards, and characters in them, one request changes.
const _maxCards = 100;
const _maxCardChars = 20000;

/// What the user wants done to the cards sent.
sealed class RefineAsk {
  const RefineAsk();
}

final class MakeEasier extends RefineAsk {
  const MakeEasier();
}

final class MakeShorter extends RefineAsk {
  const MakeShorter();
}

/// Each card that holds more than one thing becomes several.
final class SplitUp extends RefineAsk {
  const SplitUp();
}

/// More cards from [material], none of them one of the cards sent.
final class MakeMore extends RefineAsk {
  const MakeMore(this.material);

  final RefineMaterial material;
}

/// What the user typed, up to [maxAskChars]; it changes, splits and leaves out
/// the cards sent, and adds none beside them.
final class InWords extends RefineAsk {
  const InWords(this.text);

  final String text;
}

/// What [MakeMore] makes cards from.
sealed class RefineMaterial {
  const RefineMaterial();
}

/// A text of up to [maxMaterialChars].
final class TextMaterial extends RefineMaterial {
  const TextMaterial(this.text);

  final String text;
}

/// A photo as photo import sent it.
final class PhotoMaterial extends RefineMaterial {
  const PhotoMaterial(this.jpeg);

  final Uint8List jpeg;
}

/// A card a refinement added right after the card sent at [from], or, with
/// none, after every card.
typedef AddedCard = ({int? from, List<Cell> cells});

/// How often the cards' sets were refined, this time included, and how often
/// they may be; null for no limit.
typedef RefineUse = ({int? limit, int used});

/// Whether the user may refine new cards, and a note's cards ([notes]); how
/// often one set of new cards, null for no limit; and how often the sets asked
/// about were, null when none was or they can no longer be.
typedef RefineAllowance = ({bool open, bool notes, int? setLimit, int? used});

/// What came back for the cards sent, each named by its place among them,
/// counted from 0. A card in none of [changed], [removed] and [notDone] is as
/// it was.
final class Refinement {
  const Refinement({
    this.changed = const {},
    this.added = const [],
    this.removed = const {},
    this.notDone = const {},
    this.use,
  });

  final Map<int, List<Cell>> changed;

  /// The new cards; those of one [AddedCard.from] in their order.
  final List<AddedCard> added;

  final Set<int> removed;

  /// The cards that were to change and could not be.
  final Set<int> notDone;

  /// Null for a note's cards, which are not counted so.
  final RefineUse? use;
}

/// [items] in the lists one request each may hold, in their order: as many as
/// fit, the cards of one of them, as [cardsOf] gives them, never apart. One too
/// long for any request is alone in its list, for the service to refuse.
List<List<T>> refineBatches<T>(
  Iterable<T> items,
  List<List<Cell>> Function(T item) cardsOf,
) {
  final batches = <List<T>>[];
  var count = 0;
  var chars = 0;
  for (final item in items) {
    final cards = cardsOf(item);
    final length = cards.fold(0, (sum, cells) => sum + _charsOf(cells));
    if (batches.isEmpty ||
        count + cards.length > _maxCards ||
        chars + length > _maxCardChars) {
      batches.add([]);
      count = 0;
      chars = 0;
    }
    batches.last.add(item);
    count += cards.length;
    chars += length;
  }
  return batches;
}

/// The characters of every text [cells] send, counted as the service does and
/// each 칸's id with them, so never fewer than it counts.
int _charsOf(List<Cell> cells) {
  int count(Object? value) => switch (value) {
    final String text => text.length,
    final List<Object?> items => items.fold(
      0,
      (sum, item) => sum + count(item),
    ),
    final Map<String, Object?> fields => fields.entries.fold(
      0,
      (sum, field) => switch (field.key) {
        'type' || 'ask' => sum,
        _ => sum + count(field.value),
      },
    ),
    _ => 0,
  };
  return count(jsonDecode(encodeCells(cells, newId: () => _anId)));
}

/// As long as every id a 칸 is given.
const _anId = '00000000-0000-0000-0000-000000000000';
