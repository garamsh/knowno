import '../../deck/deck.dart';
import 'model.dart';

/// The fewest other cards answered before a card is shown again at its time
/// (ADR 0292).
const reshowOthersMin = 3;

/// How long before its time a known card is shown when no other is left, once a
/// study day (ADR 0329).
const earlyRepeatMax = Duration(minutes: 30);

/// The cards answered in a study day that wait to be shown again in it, each at
/// the time the engine sets (ADR 0292, ADR 0329).
///
/// It reads no clock: the session passes the time and how many answers it has
/// taken.
final class WaitingCards {
  final _waiting = <_Waiting>[];

  Iterable<Card> get cards => _waiting.map((waiting) => waiting.card);

  /// Puts [card], last answered at [answeredAt], to wait for [repeat], counting
  /// other cards from the session's first [answered] answers on. It was
  /// [missed] when that answer is "Don't know".
  void add(
    Card card, {
    required bool missed,
    required DateTime answeredAt,
    required DayRepeat repeat,
    required int answered,
  }) {
    remove(card.id);
    final waiting = _Waiting(card, missed, answeredAt, repeat, answered);
    // The earliest answer first; of two at one time, the first put here.
    final later = _waiting.indexWhere((other) => other.at.isAfter(answeredAt));
    _waiting.insert(later == -1 ? _waiting.length : later, waiting);
  }

  /// The cards whose last answer is "Don't know".
  Iterable<Card> get missed => _waiting
      .where((waiting) => waiting.missed)
      .map((waiting) => waiting.card);

  bool contains(CardId card) =>
      _waiting.any((waiting) => waiting.card.id == card);

  /// Takes [card] out, and returns whether it was waiting.
  bool remove(CardId card) {
    final at = _waiting.indexWhere((waiting) => waiting.card.id == card);
    if (at == -1) return false;
    _waiting.removeAt(at);
    return true;
  }

  /// Takes out the card to show at [now], after [answered] answers of the
  /// session, or returns null for the session's queue to go on. In this order:
  ///
  /// - of the cards whose time has come and that [reshowOthersMin] others were
  ///   answered after, the earliest missed, then the known one due first;
  /// - with [nothingElse] to show, the earliest missed, whatever its time;
  /// - with [nothingElse] still, the known card due first, when its time has
  ///   come, or comes within [earlyRepeatMax] and it was not shown early today.
  ///
  /// A clock set back before a card's answer would hold it for as long as the
  /// clock moved, so its time counts as come. With [missedOnly], no known card
  /// is taken.
  Card? next(
    DateTime now, {
    required int answered,
    required bool nothingElse,
    bool missedOnly = false,
  }) {
    final missed = _waiting.where((waiting) => waiting.missed);
    // List.sort is not stable, so equal times keep the order answered in.
    final known =
        _waiting.indexed
            .where((entry) => !missedOnly && !entry.$2.missed)
            .toList()
          ..sort((a, b) {
            final byTime = a.$2.repeat.at.compareTo(b.$2.repeat.at);
            return byTime != 0 ? byTime : a.$1.compareTo(b.$1);
          });
    final next =
        [...missed, for (final (_, waiting) in known) waiting].where((waiting) {
          return answered - waiting.answered >= reshowOthersMin &&
              waiting.isDue(now);
        }).firstOrNull ??
        (nothingElse
            ? missed.firstOrNull ??
                  known
                      .map((entry) => entry.$2)
                      .where(
                        (waiting) =>
                            waiting.isDue(now) ||
                            !waiting.repeat.early &&
                                !waiting.repeat.at.isAfter(
                                  now.add(earlyRepeatMax),
                                ),
                      )
                      .firstOrNull
            : null);
    if (next == null) return null;
    _waiting.remove(next);
    return next.card;
  }
}

final class _Waiting {
  const _Waiting(this.card, this.missed, this.at, this.repeat, this.answered);

  final Card card;
  final bool missed;
  final DateTime at;
  final DayRepeat repeat;
  final int answered;

  bool isDue(DateTime now) => !now.isBefore(repeat.at) || now.isBefore(at);
}
