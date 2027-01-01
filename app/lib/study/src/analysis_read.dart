import 'package:flutter/foundation.dart';

import '../../deck/deck.dart';
import 'analysis.dart';
import 'day_progress.dart';
import 'days_ahead.dart';
import 'exam_today.dart';
import 'model.dart';
import 'overview.dart';
import 'queue.dart';
import 'scheduler.dart';
import 'study_days.dart';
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

  /// The current streak, as the finished screen counts it.
  final int streak;

  /// The longest streak ever.
  final int bestStreak;
}

/// Past this many answers the figures are computed on another isolate, so they
/// hold up no frame.
const _answersHere = 2000;

Analysis _analyse(
  (List<AnalysisCard>, List<StoredAnswer>, DateTime, List<int>, UtcOffsetAt) of,
) => Analysis.of(of.$1, of.$2, of.$3, ahead: of.$4, offsetAt: of.$5);

/// Reads the [AnalysisRead] of [decks] at [now] in the time zone [offsetAt]
/// gives.
///
/// The study days and the time count every stored answer, whether or not its
/// card is still in a note, and both streaks the days whose goal was met
/// ([DayState]).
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
  final answers = await repository.allAnswers();
  final read = <AnalysisCard>[];
  for (final card in live) {
    final state = states[card.id];
    read.add((
      id: card.id,
      deck: card.deckId,
      progress: progressOf(state),
      recall: state == null ? null : await scheduler.retrievability(state, now),
    ));
  }
  final byDeck = <DeckId, List<Card>>{};
  for (final card in live) {
    byDeck.putIfAbsent(card.deckId, () => []).add(card);
  }
  final today = studyDayStart(now, offsetAt);
  final date = studyDateOf(today, offsetAt);
  ExamAhead? exam;
  if (await readExamToday(repository, now, offsetAt) case final on?) {
    final theirs = [
      for (final card in live)
        if (on.deckIds.contains(card.deckId)) card.id,
    ];
    final reviewed = theirs.where(states.containsKey).toSet();
    exam = (
      on: on,
      cards: reviewed,
      unstarted: theirs.length - reviewed.length,
      head: (await readDayProgress(
        cards,
        repository,
        scheduler,
        now,
        offsetAt,
      )).head,
    );
  }
  final ahead = await readDaysAhead(
    scheduler,
    repository,
    states: states,
    unstarted: live.where((card) => !states.containsKey(card.id)).length,
    now: now,
    offsetAt: offsetAt,
    exam: exam,
  );
  final analysis = answers.length > _answersHere
      ? await compute(_analyse, (read, answers, now, ahead, offsetAt))
      : _analyse((read, answers, now, ahead, offsetAt));
  final answered = analysis.studied.keys.toSet();
  final goals = await repository.goals();
  final days = dayStates(
    goals: goals,
    answered: answered,
    first: [
      date,
      ...answered,
      for (final day in goals.keys) DateTime.parse('${day}T00:00:00Z'),
    ].reduce((a, b) => a.isBefore(b) ? a : b),
    today: date,
  );
  return AnalysisRead(
    analysis: analysis,
    notes: {
      for (final deck in decks)
        deck.id: (
          deck: deck,
          progress: DeckProgress.of(byDeck[deck.id] ?? const [], states),
        ),
    },
    cards: {for (final card in live) card.id: card},
    today: date,
    streak: streakOf(days),
    bestStreak: bestStreakOf(days),
  );
}
