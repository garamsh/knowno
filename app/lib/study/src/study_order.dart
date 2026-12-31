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

/// How many of [cards] wait to be reviewed in [day]: those due before it ends
/// with no answer in it, and those answered "Don't know" every time in it.
int dueCount(
  Iterable<CardId> cards,
  Map<CardId, CardState> states,
  Iterable<DayAnswer> answers,
  StudyDay day,
) => todayOf(
  cards,
  states,
  answers,
  day,
).values.where((place) => place == Today.left).length;
