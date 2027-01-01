import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design/app_sheet.dart';
import '../../study/study.dart';
import 'above_menu.dart';
import 'exam_days.dart';
import 'open_exam.dart';
import 'study_time_sheet.dart';

/// Opens the sheet of the daily study time above the menu, [today] as its
/// screen read it, and the exam sheet after it where the user asks to set the
/// day by an exam.
Future<void> openStudyTime(
  BuildContext context,
  WidgetRef ref,
  DayProgress today,
  DayTime time,
) async {
  final over = aboveMenu(context);
  final repository = ref.read(studyRepositoryProvider);
  final clock = ref.read(studyClockProvider);
  final exams = ref.read(examProvider.notifier);
  // The screen it is opened from has read it.
  final exam = ref.read(examProvider).value;
  final daysLeft = exam == null ? 0 : examDaysLeft(exam.date, examToday(ref));
  // Where it cannot be read, the sheet opens on what today was counted with.
  var minutes = time.chosen;
  var examCards = today.goal;
  try {
    minutes = await repository.studyTimeChoice() ?? minutes;
    if (exam != null) {
      examCards = (await exams.previewExam(exam.date, exam.deckIds)).perDay;
    }
  } on StudyFailure {
    // Saving says what is wrong with the storage.
  }
  if (!over.mounted) return;
  final next = await showAppSheet<StudyTimeNext>(
    over,
    builder: (context) => StudyTimeSheet(
      minutes: minutes,
      startedToday: today.finished > 0,
      exam: exam == null ? null : (daysLeft: daysLeft, cards: examCards),
      preview: (minutes) async => timePreviewOf(minutes, time.basis),
      onSave: (minutes) => repository.saveStudyTimeChoice(minutes, at: clock()),
      onEndExam: exams.endExam,
    ),
  );
  if (next == StudyTimeNext.exam && context.mounted) {
    await openExam(context, ref);
  }
}
