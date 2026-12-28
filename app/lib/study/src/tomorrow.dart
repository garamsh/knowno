import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../deck/deck.dart'
    show
        CardId,
        DatedCard,
        DeckRepository,
        DeckSelection,
        deckRepositoryProvider;
import 'model.dart' show CardState;
import 'providers.dart';
import 'queue.dart';
import 'scheduler.dart' show latestModel;
import 'study_repository.dart';
import 'study_time.dart';

/// [tomorrowOf] of the app's decks, answers and clock, read through [ref].
Future<({int cards, int minutes})> readTomorrow(WidgetRef ref) => tomorrowOf(
  ref.read(deckRepositoryProvider),
  ref.read(studyRepositoryProvider),
  ref.read(studyClockProvider)(),
  ref.read(studyZoneProvider),
);

/// The cards the study day after the one holding [now] is expected to take over
/// every deck, and their whole minutes ([dayAfter]), read once every answer
/// given so far is stored. A card left today counts for tomorrow.
///
/// A failed read throws the `DeckFailure` or `StudyFailure` that reports it.
Future<({int cards, int minutes})> tomorrowOf(
  DeckRepository decks,
  StudyRepository repository,
  DateTime now, [
  UtcOffsetAt offsetAt = localOffsetAt,
]) async {
  final start = studyDayEnd(studyDayStart(now, offsetAt), offsetAt);
  final end = studyDayEnd(start, offsetAt);
  final every = DeckSelection.of([
    for (final deck in await decks.watchDecks().first) deck.id,
  ]);
  final (cards, states) = every == null
      ? (const <DatedCard>[], const <CardId, CardState>{})
      : await readDatedCards(every, decks, repository);
  final day = dayAfter(
    await readStudyDays(repository, start, offsetAt),
    due: states.values.where((state) => state.due.isBefore(end)).length,
    unstarted: newCards(cards, states).length,
    dailyMinutes: await repository.dailyMinutes() ?? defaultDailyMinutes,
    model: latestModel(await repository.scheduleModels()),
  );
  return (cards: day.reviews + day.fresh, minutes: day.minutes);
}
