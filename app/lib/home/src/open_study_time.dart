import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../account/account.dart' show paidPlanProvider;
import '../../deck/deck.dart' show DeckFailure, deckRepositoryProvider;
import '../../design/app_sheet.dart';
import '../../study/study.dart';
import 'above_menu.dart';
import 'exam_days.dart';
import 'open_exam.dart';
import 'study_time_sheet.dart';

/// Opens the sheet of the daily study time above the menu, [today] as its
/// screen read it, and the exam sheet after it where the user asks to set the
/// day by an exam. The study time is open in [today].
Future<void> openStudyTime(
  BuildContext context,
  WidgetRef ref,
  DayProgress today,
) async {
  final over = aboveMenu(context);
  final repository = ref.read(studyRepositoryProvider);
  final clock = ref.read(studyClockProvider);
  final decks = ref.read(deckRepositoryProvider);
  final scheduler = ref.read(schedulerProvider);
  final zone = ref.read(studyZoneProvider);
  final exams = ref.read(examProvider.notifier);
  // The screen it is opened from has read it.
  final exam = ref.read(examProvider).value;
  final daysLeft = exam == null ? 0 : examDaysLeft(exam.date, examToday(ref));
  // Where it cannot be read, the sheet opens on what today was counted with.
  var minutes = today.studyMinutes!;
  var examCards = today.goal;
  var examShort = false;
  try {
    minutes = await repository.studyTimeChoice() ?? minutes;
    if (exam != null) {
      final plan = await exams.previewExam(exam.date, exam.deckIds);
      (examCards, examShort) = (plan.perDay, plan.shortOfTime);
    }
  } on StudyFailure {
    // Saving says what is wrong with the storage.
  }
  if (!over.mounted) return;
  // A day an exam is on holds no basis: it is read once the exam is off.
  var basis = today.time?.basis;
  final next = await showAppSheet<StudyTimeNext>(
    over,
    builder: (context) => StudyTimeSheet(
      minutes: minutes,
      startedToday: today.finished > 0,
      exam: exam == null
          ? null
          : (
              date: exam.date,
              notes: exam.deckIds.length,
              daysLeft: daysLeft,
              cards: examCards,
              short: examShort,
            ),
      plus: ref.read(paidPlanProvider) != false,
      preview: (minutes) async {
        try {
          basis ??= (await readDayProgress(
            decks,
            repository,
            scheduler,
            clock(),
            zone,
          )).time!.basis;
        } on DeckFailure catch (failure) {
          // The sheet says a study failure in the count's place.
          throw StudyStorageFailure(failure);
        }
        return timePreviewOf(minutes, basis!);
      },
      onSave: (minutes) => repository.saveStudyTimeChoice(minutes, at: clock()),
      onEndExam: exams.endExam,
    ),
  );
  if (next == StudyTimeNext.exam && context.mounted) {
    await openExam(context, ref);
  }
}
