import '../../deck/deck.dart';
import 'analysis.dart';
import 'model.dart';
import 'overview.dart';
import 'queue.dart';
import 'scheduler.dart';
import 'stats.dart';
import 'study_repository.dart';

/// A note the 분석 screen names, with its cards counted.
typedef AnalysisNote = ({Deck deck, DeckProgress progress});

/// What the 분석 screen reads from the device: its [Analysis], and what it
/// draws the analysis's cards and notes with.
final class AnalysisRead {
  const AnalysisRead({
    required this.analysis,
    required this.notes,
    required this.cards,
    required this.today,
    required this.streak,
    required this.bestStreak,
  });

  final Analysis analysis;

  /// Every note read, by id.
  final Map<DeckId, AnalysisNote> notes;

  /// Every live card, by id.
  final Map<CardId, Card> cards;

  /// The calendar date of today's study day, at midnight UTC.
  final DateTime today;

  /// The current streak, as the completion sheet counts it.
  final int streak;

  /// The longest streak ever.
  final int bestStreak;
}

/// Reads the [AnalysisRead] of [decks] at [now] in the time zone [offsetAt]
/// gives.
///
/// The study days, the time and both streaks count every stored answer,
/// whether or not its card is still in a note.
///
/// A failed read throws the [DeckFailure] or `StudyFailure` that reports it,
/// and a refused review the `SchedulingFailure`.
Future<AnalysisRead> readAnalysis(
  List<Deck> decks, {
  required DeckRepository cards,
  required StudyRepository repository,
  required Scheduler scheduler,
  required DateTime now,
  UtcOffsetAt offsetAt = localOffsetAt,
}) async {
  final selection = DeckSelection.of([for (final deck in decks) deck.id]);
  final (live, states) = selection == null
      ? (const <Card>[], const <CardId, CardState>{})
      : await readCards(selection, cards, repository);
  final answers = [
    for (final row in await repository.reviews())
      (
        card: CardId(row.cardId),
        answer: answerOf(row.rating),
        at: row.reviewedAt,
        duration: Duration(milliseconds: row.durationMs),
      ),
  ];
  final read = <AnalysisCard>[];
  for (final card in live) {
    final state = states[card.id];
    read.add((
      id: card.id,
      deck: card.deckId,
      progress: progressOf(state),
      recall: state == null ? null : await scheduler.retrievability(state, now),
      due: state?.due,
    ));
  }
  final byDeck = <DeckId, List<Card>>{};
  for (final card in live) {
    byDeck.putIfAbsent(card.deckId, () => []).add(card);
  }
  final today = studyDayStart(now, offsetAt);
  final wall = today.toUtc().add(offsetAt(today));
  final times = [for (final answer in answers) answer.at];
  return AnalysisRead(
    analysis: Analysis.of(read, answers, now, offsetAt: offsetAt),
    notes: {
      for (final deck in decks)
        deck.id: (
          deck: deck,
          progress: DeckProgress.of(byDeck[deck.id] ?? const [], states),
        ),
    },
    cards: {for (final card in live) card.id: card},
    today: DateTime.utc(wall.year, wall.month, wall.day),
    streak: streak(
      times,
      now,
      since: DateTime.utc(1970),
      daysBefore: 0,
      offsetAt: offsetAt,
    ),
    bestStreak: bestStreak(times, offsetAt: offsetAt),
  );
}
