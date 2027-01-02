import '../../deck/deck.dart' show CardId;
import 'rust/api/engine.dart' show Answer;

/// What a study day's answers count to (ADR 0389): the distinct cards [drawn],
/// answered either way, which tell whether the day draws another, and of those
/// the cards [finished], answered "Know" at least once, which the day's goal is
/// filled with.
typedef DayCount = ({Set<CardId> drawn, Set<CardId> finished});

/// The [DayCount] of [answers], those of one study day, in any order.
DayCount dayCountOf(Iterable<({CardId card, Answer answer})> answers) {
  final drawn = <CardId>{};
  final finished = <CardId>{};
  for (final (:card, :answer) in answers) {
    drawn.add(card);
    if (answer == Answer.know) finished.add(card);
  }
  return (drawn: drawn, finished: finished);
}

/// Whether a session takes only the cards still missed: the day has [drawn] as
/// many cards as its [goal] holds without finishing it, and was not [filled]
/// before. A session with no missed card of its own takes its cards as ever.
bool holdsMissed({
  required int drawn,
  required int finished,
  required int goal,
  required bool filled,
}) => !filled && goal > 0 && drawn >= goal && finished < goal;
