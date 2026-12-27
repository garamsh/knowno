import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../deck/deck.dart' show DeckSelection, deckRepositoryProvider;
import 'providers.dart';
import 'queue.dart';
import 'study_time.dart';
import 'today_counter.dart';

/// What a choice of daily study minutes means for today and the days after,
/// across every deck: the date of [today]'s study day, as [studyDateOf] gives
/// it, the [minutes] the user set, null while none is stored, today's [load] as it stood when it started, the cards [started] in it, and
/// the [unstarted] cards never answered.
final class MinutesPlan {
  const MinutesPlan({
    required this.today,
    required this.minutes,
    required this.load,
    required this.started,
    required this.unstarted,
  });

  final DateTime today;
  final int? minutes;
  final DayLoad load;
  final int started;
  final int unstarted;

  /// The minutes a day takes now: the stored ones, or the default.
  int get current => minutes ?? defaultDailyMinutes;

  /// At [minutes] a day: the new cards left today, and how many study days
  /// after today the last unstarted card is first answered
  /// ([daysToStartAll]), null when none is left or they are never all taken.
  ({int fresh, int? after}) at(int minutes) {
    final perDay = load.newCards(minutes);
    final fresh = min(unstarted, max(0, perDay - started));
    return (
      fresh: fresh,
      after: unstarted == 0
          ? null
          : daysToStartAll(remaining: unstarted, today: fresh, perDay: perDay),
    );
  }
}

/// The [MinutesPlan] over every deck, read through [ref].
///
/// A failed read throws the `DeckFailure` or `StudyFailure` that reports it.
Future<MinutesPlan> readMinutesPlan(WidgetRef ref) async {
  final repository = ref.read(studyRepositoryProvider);
  final zone = ref.read(studyZoneProvider);
  final minutes = await repository.dailyMinutes();
  final decks = DeckSelection.of([
    for (final deck
        in await ref.read(deckRepositoryProvider).watchDecks().first)
      deck.id,
  ]);
  if (decks == null) {
    final (:day, :load, :started, dailyMinutes: _) = await readStudyDay(
      repository,
      ref.read(studyClockProvider)(),
      zone,
    );
    return MinutesPlan(
      today: studyDateOf(day.start, zone),
      minutes: minutes,
      load: load,
      started: started,
      unstarted: 0,
    );
  }
  final today = await readToday(decks, ref);
  return MinutesPlan(
    today: studyDateOf(today.day.start, zone),
    minutes: minutes,
    load: today.load,
    started: today.started,
    unstarted: newCards(today.cards, today.states).length,
  );
}
