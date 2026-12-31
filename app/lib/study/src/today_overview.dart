import 'package:flutter/material.dart' hide Card;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../deck/deck.dart' show DeckFailure, DeckSelection, describeFailure;
import '../../l10n/app_localizations.dart';
import 'failure.dart';
import 'failure_message.dart';
import 'overview.dart';
import 'providers.dart';
import 'queue.dart';
import 'study_days.dart';
import 'study_goals.dart';
import 'study_rereads.dart';
import 'today.dart';
import 'today_counter.dart';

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

/// Today's [count], the [streak] of study days, the [nextReview] and the
/// last [week].
final class TodayOverview extends TodayOverviewRead {
  const TodayOverview({
    required this.count,
    required this.streak,
    required this.nextReview,
    required this.days,
    required this.studied,
    required this.week,
    required this.grass,
  });

  final TodayCounted count;
  final int streak;

  /// The first later day with a card due within [chartDays], as
  /// [nextReviewOf] finds it; null when none has one.
  final ({int after, int cards})? nextReview;

  /// The calendar date each of the [chartDays] study days from today starts
  /// on, at midnight UTC: the days the next review names.
  final List<DateTime> days;

  /// The distinct cards answered today, across every deck.
  final int studied;

  /// How each of the last [chartDays] study days stands towards its goal,
  /// oldest first and today's last, with the calendar date each starts on.
  final List<({DateTime date, DayState state})> week;

  /// How many days the grass on 홈 has grown by, today's included once its goal
  /// is met.
  final int grass;

  /// The whole minutes [cards] reviews take at the user's pace, rounded up.
  int minutesFor(int cards) => count.pace.minutes(reviews: cards, fresh: 0);
}

/// Builds what the caller shows of a [TodayOverviewRead].
typedef TodayOverviewBuilder = Widget Function(
  BuildContext context,
  TodayOverviewRead overview,
);

/// Reads [decks]' [TodayOverview]: [TodayCounter]'s count, the streak as the
/// finished screen counts it, and the next review; shows it through
/// [builder].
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
  void read() => _overview = _readOverview();

  Future<TodayOverview> _readOverview() async {
    final repository = ref.read(studyRepositoryProvider);
    final zone = ref.read(studyZoneProvider);
    final now = ref.read(studyClockProvider)();
    // The days gone by change with a sync, which settles them itself, or as a
    // new one starts.
    final opened = studyDayStart(now, zone);
    if (_settled != opened) {
      await repository.settleGoals(now, zone);
      _settled = opened;
    }
    final today = await readToday(widget.decks, ref);
    final start = today.day.start;
    final studied = {
      for (final answer in await repository.answersSince(start)) answer.card,
    }.length;
    final answered = studied > 0;
    // A session keeps the day's goal with each answer; this keeps what changes
    // it apart from one: a pull, a card added or deleted, and an answer given
    // after 04:00 in a session of the day before.
    if (answered) {
      await repository.saveGoal(
        DayGoal(
          date: studyDateOf(start, zone),
          done: today.plan.done.length,
          left: today.plan.left,
          answered: true,
        ),
        at: now,
        offsetAt: zone,
      );
    }
    final days = <DateTime>[start];
    while (days.length < chartDays) {
      days.add(studyDayEnd(days.last, zone));
    }
    final states = await readRecentDays(
      repository,
      start,
      offsetAt: zone,
      atLeast: chartDays,
    );
    final date = studyDateOf(start, zone);
    final week = states.sublist(states.length - chartDays);
    // As the week shows today.
    final state = keepsGoal(date) && states.last is DayMet
        ? states.last
        : _todayState(today.plan, answered: answered);
    return TodayOverview(
      count: today.count,
      streak: streakOf(states),
      nextReview: nextReviewOf(
        today.states.values,
        today.day,
        reviews: today.load.reviews(today.dailyMinutes),
        offsetAt: zone,
      ),
      days: [for (final day in days) studyDateOf(day, zone)],
      studied: studied,
      grass: grassWith(
        await readGrassBefore(repository, start, offsetAt: zone),
        state,
      ),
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

  /// How today stands as its [plan] says, before its goal is stored.
  static DayState _todayState(DayPlan plan, {required bool answered}) {
    final done = plan.done.length;
    return plan.left > 0
        ? DayPartly(finished: done, goal: done + plan.left)
        : answered
        ? const DayMet()
        : const DayRest();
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
