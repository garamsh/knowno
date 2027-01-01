import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../deck/deck.dart'
    show DeckFailure, DeckSelection, deckRepositoryProvider, describeFailure;
import '../../l10n/app_localizations.dart';
import 'failure.dart';
import 'failure_message.dart';
import 'providers.dart';
import 'queue.dart';
import 'study_order.dart';
import 'study_rereads.dart';

/// How many cards of a selection wait to be reviewed today.
sealed class TodayCount {
  const TodayCount();
}

/// The count is being read.
final class TodayPending extends TodayCount {
  const TodayPending();
}

/// [due] cards wait ([dueCount]).
final class TodayCounted extends TodayCount {
  const TodayCounted(this.due);

  final int due;
}

/// The count could not be read; [message] says why, for the user.
final class TodayUnavailable extends TodayCount {
  const TodayUnavailable(this.message);

  final String message;
}

/// How many cards of [decks] wait to be reviewed today ([dueCount]), read
/// through [ref].
///
/// A failed read throws the [DeckFailure] or `StudyFailure` that reports it.
Future<int> readDueCount(DeckSelection decks, WidgetRef ref) async {
  final repository = ref.read(studyRepositoryProvider);
  final zone = ref.read(studyZoneProvider);
  final start = studyDayStart(ref.read(studyClockProvider)(), zone);
  final (cards, states) = await readDatedCards(
    decks,
    ref.read(deckRepositoryProvider),
    repository,
  );
  return dueCount(
    [for (final card in cards) card.id],
    states,
    [
      for (final answer in await repository.answersSince(start))
        (card: answer.card, answer: answer.answer, at: answer.at),
    ],
    StudyDay(
      start: start,
      end: studyDayEnd(start, zone),
      newCardsLeft: 0,
      extra: const {},
    ),
  );
}

/// Builds what the caller shows of a [TodayCount].
typedef TodayBuilder = Widget Function(BuildContext context, TodayCount count);

/// Counts the cards of [decks] that wait to be reviewed today and shows the
/// count through [builder].
///
/// The count is read again when [decks] changes, whenever the route that
/// shows it comes back on top, and, while it is on top, after the cards, their
/// states or the reviews change.
class TodayCounter extends ConsumerStatefulWidget {
  const TodayCounter({super.key, required this.decks, required this.builder});

  final DeckSelection decks;
  final TodayBuilder builder;

  @override
  ConsumerState<TodayCounter> createState() => _TodayCounterState();
}

class _TodayCounterState extends ConsumerState<TodayCounter> with StudyRereads {
  late Future<TodayCounted> _count = _readCount();

  @override
  DeckSelection get decks => widget.decks;

  @override
  Future<Object?> get shown => _count;

  @override
  void read() => _count = _readCount();

  Future<TodayCounted> _readCount() async =>
      TodayCounted(await readDueCount(widget.decks, ref));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FutureBuilder(
      future: _count,
      builder: (context, count) => widget.builder(context, switch (count) {
        AsyncSnapshot(hasError: true, :final error?) => TodayUnavailable(
          _describe(l10n, error, count.stackTrace ?? StackTrace.empty),
        ),
        AsyncSnapshot<TodayCount>(:final data?) => data,
        _ => const TodayPending(),
      }),
    );
  }
}

/// The message for a failed count; any error other than a domain failure is
/// rethrown, since no user message can explain it.
String _describe(AppLocalizations l10n, Object error, StackTrace stackTrace) =>
    switch (error) {
      DeckFailure() => describeFailure(l10n, error),
      StudyFailure() => describeStudyFailure(l10n, error),
      _ => Error.throwWithStackTrace(error, stackTrace),
    };
