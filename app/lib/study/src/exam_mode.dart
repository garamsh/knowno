import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../account/account.dart' show paidPlanProvider;
import '../../deck/deck.dart' show DeckId;
import 'exam_cards.dart';
import 'exam_goal.dart';
import 'providers.dart';
import 'queue.dart' show studyDayEnd, studyDayStart;
import 'scheduler.dart' show latestModel;
import 'study_repository.dart';
import 'study_time.dart';

/// The exam that is on: its day, a UTC midnight holding the date alone, and its
/// notes, those deleted since left out.
typedef Exam = ({DateTime date, Set<DeckId> deckIds});

/// When exam mode opens to every account: 2027-01-11 00:00 in Korea.
final examModeOpensAt = DateTime.utc(2027, 1, 10, 15);

/// Whether the server opened exam mode to the account early, as last synced.
final _openEarlyProvider = StreamProvider<bool>((ref) async* {
  final repository = ref.watch(studyRepositoryProvider);
  yield (await repository.exam()).openEarly;
  await for (final _ in repository.examChanges) {
    yield (await repository.exam()).openEarly;
  }
});

/// Whether exam mode is open to the account: where it is not, nothing of it
/// shows.
final examOpenProvider = Provider<bool>((ref) {
  final until = examModeOpensAt.difference(ref.watch(studyClockProvider)());
  if (until <= Duration.zero) return true;
  final timer = Timer(until, ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  return ref.watch(_openEarlyProvider).value ?? false;
});

/// The exam that is on, or null, and its writes. One is on while it is saved,
/// its day has not passed, a note of it is left, the account's plan is above
/// Free and exam mode is open.
final examProvider = StreamNotifierProvider<ExamController, Exam?>(
  ExamController.new,
);

class ExamController extends StreamNotifier<Exam?> {
  @override
  Stream<Exam?> build() async* {
    final repository = ref.watch(studyRepositoryProvider);
    final open = ref.watch(examOpenProvider);
    final paid = ref.watch(paidPlanProvider);
    // Kept for when the server cannot say what the plan is.
    if (paid != null) await repository.saveExamPlus(paid);
    // The exam's day passes as a study day ends.
    final now = ref.watch(studyClockProvider)();
    final zone = ref.watch(studyZoneProvider);
    final end = studyDayEnd(studyDayStart(now, zone), zone);
    final timer = Timer(end.difference(now), ref.invalidateSelf);
    ref.onDispose(timer.cancel);
    yield await _on(repository, open: open, paid: paid);
    await for (final _ in repository.examChanges) {
      yield await _on(repository, open: open, paid: paid);
    }
  }

  Future<Exam?> _on(
    StudyRepository repository, {
    required bool open,
    required bool? paid,
  }) async {
    final stored = await repository.exam();
    final row = stored.row;
    final day = row?.examDate;
    if (!open || !(paid ?? stored.plus) || row == null || day == null) {
      return null;
    }
    final date = DateTime.parse('${day}T00:00:00Z');
    final zone = ref.read(studyZoneProvider);
    final start = studyDayStart(ref.read(studyClockProvider)(), zone);
    if (examDaysLeft(date, start, zone) < 0) return null;
    final decks = await repository.liveDecks({
      for (final id in row.deckIds.split(',')) DeckId(id),
    });
    return decks.isEmpty ? null : (date: date, deckIds: decks);
  }

  /// Turns exam mode on, or changes it: [date] and the notes [deckIds]. A
  /// failed write throws a `StudyFailure`.
  Future<void> saveExam(DateTime date, Set<DeckId> deckIds) => ref
      .read(studyRepositoryProvider)
      .saveExam(
        date.toIso8601String().substring(0, 10),
        deckIds,
        at: ref.read(studyClockProvider)(),
      );

  /// Turns exam mode off. A failed write throws a `StudyFailure`.
  Future<void> endExam() => ref
      .read(studyRepositoryProvider)
      .saveExam(null, const {}, at: ref.read(studyClockProvider)());

  /// The plan an exam on [date] over [deckIds] would have, were it saved today.
  /// A failed read throws a `StudyFailure`.
  Future<ExamPlan> previewExam(DateTime date, Set<DeckId> deckIds) async {
    final repository = ref.read(studyRepositoryProvider);
    final zone = ref.read(studyZoneProvider);
    final start = studyDayStart(ref.read(studyClockProvider)(), zone);
    final answered = {
      for (final answer in await repository.answersSince(start)) answer.card,
    };
    final cards = examCardsOf(
      await repository.liveCards(deckIds),
      states: await repository.allStates(),
      answeredToday: answered,
      answeredBefore: await repository.latestAnswersBefore(
        answered.toList(),
        start,
      ),
      start: start,
      offsetAt: zone,
    );
    final left = examDaysLeft(date, start, zone);
    return examPlanOf(
      await readStudyDays(repository, start, zone),
      daysLeft: left < 0 ? 0 : left,
      cards: cards,
      model: latestModel(await repository.scheduleModels()),
    );
  }
}
