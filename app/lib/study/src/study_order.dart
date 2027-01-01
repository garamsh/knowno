import '../../deck/deck.dart';
import 'model.dart';
import 'queue.dart';
import 'rust/api/engine.dart' show Today;
import 'today.dart';

/// The cards of [cards] a session takes first (ADR 0366), for [orderQueue] to
/// order: every one due before [end], the study day's, then every new one,
/// oldest first. None [answered] in the day is among them: a card missed comes
/// back at the time the engine sets.
SelectedQueue<C> studyOrder<C extends DatedCard>(
  List<C> cards,
  Map<CardId, CardState> states, {
  required Set<CardId> answered,
  required DateTime end,
}) => selectQueue(
  [
    for (final card in cards)
      if (!answered.contains(card.id)) card,
  ],
  states,
  StudyDay(start: end, end: end, newCardsLeft: cards.length, extra: const {}),
);

/// The cards of [ordered], those of [studyOrder] once ordered, its last [fresh]
/// the new ones, as a session takes them: the reviews the day's goal still
/// holds, [head] `reviews`, then the new cards it still holds, [head] `fresh`,
/// then the other reviews and the other new cards.
List<C> goalOrder<C>(
  List<C> ordered, {
  required int fresh,
  required ({int reviews, int fresh}) head,
}) {
  final reviews = ordered.sublist(0, ordered.length - fresh);
  final news = ordered.sublist(ordered.length - fresh);
  return [
    ...reviews.take(head.reviews),
    ...news.take(head.fresh),
    ...reviews.skip(head.reviews),
    ...news.skip(head.fresh),
  ];
}

/// [goalOrder] while an exam is on, over every deck (ADR 0376): of the notes
/// [chosen] takes, the reviews the day's goal still holds and the new cards it
/// still holds, then their other reviews, the other notes' reviews, their other
/// new cards and the other notes' new cards.
List<C> examOrder<C>(
  List<C> ordered, {
  required int fresh,
  required ({int reviews, int fresh}) head,
  required bool Function(C card) chosen,
}) {
  final reviews = ordered.sublist(0, ordered.length - fresh);
  final news = ordered.sublist(ordered.length - fresh);
  final theirs = reviews.where(chosen).toList();
  final theirNew = news.where(chosen).toList();
  return [
    ...theirs.take(head.reviews),
    ...theirNew.take(head.fresh),
    ...theirs.skip(head.reviews),
    ...reviews.where((card) => !chosen(card)),
    ...theirNew.skip(head.fresh),
    ...news.where((card) => !chosen(card)),
  ];
}

/// The cards of [cards] to study ahead once those of [studyOrder] are done: the
/// least likely to be recalled now first, a tie going to the lower card id. Only
/// a card with a probability in [recalls] and not [answered] in the day is taken,
/// so a card just studied ahead does not come again.
List<C> earlyOrder<C extends DatedCard>(
  List<C> cards,
  Map<CardId, double> recalls, {
  required Set<CardId> answered,
}) {
  final ahead = [
    for (final card in cards)
      if (recalls[card.id] case final recall? when !answered.contains(card.id))
        (card: card, recall: recall),
  ];
  ahead.sort((a, b) {
    final byRecall = a.recall.compareTo(b.recall);
    return byRecall != 0
        ? byRecall
        : a.card.id.value.compareTo(b.card.id.value);
  });
  return [for (final entry in ahead) entry.card];
}

/// Those of [cards] that wait to be reviewed in [day]: due before it ends with
/// no answer in it, or answered "Don't know" every time in it.
Set<CardId> dueCards(
  Iterable<CardId> cards,
  Map<CardId, CardState> states,
  Iterable<DayAnswer> answers,
  StudyDay day,
) => {
  for (final MapEntry(key: card, value: place) in todayOf(
    cards,
    states,
    answers,
    day,
  ).entries)
    if (place == Today.left) card,
};

/// How many of [cards] wait to be reviewed in [day] ([dueCards]).
int dueCount(
  Iterable<CardId> cards,
  Map<CardId, CardState> states,
  Iterable<DayAnswer> answers,
  StudyDay day,
) => dueCards(cards, states, answers, day).length;
