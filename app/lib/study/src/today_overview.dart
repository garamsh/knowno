import 'package:flutter/material.dart' hide Card;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../deck/deck.dart'
    show DeckFailure, DeckSelection, deckRepositoryProvider, describeFailure;
import '../../l10n/app_localizations.dart';
import 'day_progress.dart';
import 'failure.dart';
import 'failure_message.dart';
import 'overview.dart';
import 'providers.dart';
import 'queue.dart';
import 'study_days.dart';
import 'study_goals.dart';
import 'study_rereads.dart';

/// What a selection holds for today, as the home screen shows it.
sealed class TodayOverviewRead {
  const TodayOverviewRead();
}

/// The overview is being read.
final class OverviewPending extends TodayOverviewRead {
  const OverviewPending();
}

/// The overview could not be read; [message] says why, for the user.
final class OverviewUnavailable extends TodayOverviewRead {
  const OverviewUnavailable(this.message);

  final String message;
}

/// Today's [progress] towards the goal, the [streak] of study days and the
/// last [week].
final class TodayOverview extends TodayOverviewRead {
  const TodayOverview({
    required this.progress,
    required this.streak,
    required this.week,
    required this.grass,
    required this.grew,
  });

  final DayProgress progress;
  final int streak;

  /// How each of the last [chartDays] study days stands towards its goal,
  /// oldest first and today's last, with the calendar date each starts on.
  final List<({DateTime date, DayState state})> week;

  /// How many days have grown the grass, today's included once it is met.
  final int grass;

  /// Whether today added a day to [grass].
  final bool grew;
}

/// Builds what the caller shows of a [TodayOverviewRead].
typedef TodayOverviewBuilder = Widget Function(
  BuildContext context,
  TodayOverviewRead overview,
);

/// Reads [decks]' [TodayOverview]: today's goal over every deck, the streak as
/// 홈 shows it and the last week; shows it through
/// [builder]. Reading it changes no answer and no card's memory.
///
/// It is read again when [decks] changes, whenever the route that shows it
/// comes back on top, and, while it is on top, after the cards, their states
/// or the reviews change.
class TodayOverviewReader extends ConsumerStatefulWidget {
  const TodayOverviewReader({
    super.key,
    required this.decks,
    required this.builder,
  });

  final DeckSelection decks;
  final TodayOverviewBuilder builder;

  @override
  ConsumerState<TodayOverviewReader> createState() =>
      _TodayOverviewReaderState();
}

class _TodayOverviewReaderState extends ConsumerState<TodayOverviewReader>
    with StudyRereads {
  late Future<TodayOverview> _overview = _readOverview();

  /// The start of the study day the goals before it were last settled in.
  DateTime? _settled;

  @override
  DeckSelection get decks => widget.decks;

  @override
  Future<Object?> get shown => _overview;

  @override
  void read() => _overview = _readOverview();

  Future<TodayOverview> _readOverview() async {
    final repository = ref.read(studyRepositoryProvider);
    final zone = ref.read(studyZoneProvider);
    final now = ref.read(studyClockProvider)();
    final start = studyDayStart(now, zone);
    // A day gone by with no review due is kept as a rest, which holds the
    // streak: whether or not anything was studied since. A sync settles the
    // days itself, so this is once as a new day starts.
    if (_settled != start) {
      await repository.settleGoals(now, zone);
      _settled = start;
    }
    final progress = await readDayProgress(
      ref.read(deckRepositoryProvider),
      repository,
      ref.read(schedulerProvider),
      now,
      zone,
    );
    // A session keeps the day's goal with each answer; this keeps what changes
    // it apart from one: a pull, or the cards left being deleted.
    if (progress.finished > 0) {
      await repository.saveGoal(
        DayGoal.counted(
          date: studyDateOf(start, zone),
          goal: progress.goal,
          finished: progress.finished,
          met: progress.met,
        ),
        at: now,
        offsetAt: zone,
      );
    }
    final states = await readRecentDays(
      repository,
      start,
      offsetAt: zone,
      atLeast: chartDays,
    );
    final date = studyDateOf(start, zone);
    final week = states.sublist(states.length - chartDays);
    // As the week shows today: while no goal is kept for it, as its progress
    // says.
    final state = todayState(
      progress,
      keepsGoal(date) ? states.last : const DayRest(),
    );
    final before = await readGrassBefore(repository, start, offsetAt: zone);
    final grass = grassWith(before, state);
    return TodayOverview(
      progress: progress,
      streak: streakOf(states),
      grass: grass,
      grew: grass > before,
      week: [
        for (final (index, day) in week.indexed)
          (
            date: DateTime.utc(
              date.year,
              date.month,
              date.day - (week.length - 1 - index),
            ),
            state: index < week.length - 1 ? day : state,
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FutureBuilder(
      future: _overview,
      builder: (context, read) => widget.builder(context, switch (read) {
        AsyncSnapshot(hasError: true, :final error?) => OverviewUnavailable(
          switch (error) {
            DeckFailure() => describeFailure(l10n, error),
            StudyFailure() => describeStudyFailure(l10n, error),
            _ => Error.throwWithStackTrace(
              error,
              read.stackTrace ?? StackTrace.empty,
            ),
          },
        ),
        AsyncSnapshot<TodayOverview>(:final data?) => data,
        _ => const OverviewPending(),
      }),
    );
  }
}

/// How today stands as its [progress] says, [stored] being what its stored
/// goal and answers make of it: a day met stays met.
DayState todayState(DayProgress progress, DayState stored) {
  if (stored is DayMet || progress.met) return const DayMet();
  return progress.goal > 0
      ? DayPartly(finished: progress.finished, goal: progress.goal)
      : const DayRest();
}
