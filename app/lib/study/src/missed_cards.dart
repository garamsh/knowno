import '../../deck/deck.dart';

/// The fewest other cards answered before a missed card is shown again at its
/// time (ADR 0292).
const reshowOthersMin = 3;

/// The cards missed in a session and not yet shown again, each with when its
/// recall falls to the level it is shown again at (ADR 0292).
///
/// It reads no clock: the session passes the time, and how many answers it has
/// taken.
final class MissedCards {
  final _waiting = <_Missed>[];

  Iterable<Card> get cards => _waiting.map((missed) => missed.card);

  /// Puts [card], missed at [missedAt], to wait until [showAt], counting other
  /// cards from the session's first [answered] answers on.
  void add(
    Card card, {
    required DateTime missedAt,
    required DateTime showAt,
    required int answered,
  }) {
    remove(card.id);
    final missed = _Missed(card, missedAt, showAt, answered);
    // The earliest miss first; of two at one time, the first put here.
    final later = _waiting.indexWhere((other) => other.at.isAfter(missedAt));
    _waiting.insert(later == -1 ? _waiting.length : later, missed);
  }

  bool contains(CardId card) =>
      _waiting.any((missed) => missed.card.id == card);

  /// Takes [card] out, and returns whether it was waiting.
  bool remove(CardId card) {
    final at = _waiting.indexWhere((missed) => missed.card.id == card);
    if (at == -1) return false;
    _waiting.removeAt(at);
    return true;
  }

  /// Takes out the card to show at [now], after [answered] answers of the
  /// session: the earliest missed of those whose time has come and that
  /// [reshowOthersMin] others were answered after; with [nothingElse] to show,
  /// the earliest missed of all; otherwise null.
  ///
  /// A clock set back before a card's miss would hold it for as long as the
  /// clock moved, so its time counts as come.
  Card? next(DateTime now, {required int answered, required bool nothingElse}) {
    final ready = _waiting.indexWhere(
      (missed) =>
          answered - missed.answered >= reshowOthersMin &&
          (!now.isBefore(missed.showAt) || now.isBefore(missed.at)),
    );
    if (ready != -1) return _waiting.removeAt(ready).card;
    return nothingElse && _waiting.isNotEmpty
        ? _waiting.removeAt(0).card
        : null;
  }
}

final class _Missed {
  const _Missed(this.card, this.at, this.showAt, this.answered);

  final Card card;
  final DateTime at;
  final DateTime showAt;
  final int answered;
}
