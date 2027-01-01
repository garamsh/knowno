import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../deck/deck.dart';
import '../../design/settings_list.dart';
import '../../l10n/app_localizations.dart';
import '../../study/study.dart';
import 'exam_days.dart';
import 'open_study_time.dart';
import 'study_time_sheet.dart';

/// 학습's "하루 학습 시간", with the picked time, or how far off the exam is
/// while one is on, which opens its sheet. It shows where the time is open, and
/// the screen leaves it out where there is no note.
class StudyTimeRow extends ConsumerWidget {
  const StudyTimeRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final decks = DeckSelection.of([
      for (final deck in ref.watch(decksProvider).value ?? const <Deck>[])
        deck.id,
    ]);
    if (decks == null) return const SizedBox.shrink();
    final exam = ref.watch(examProvider).value;
    final days = exam == null
        ? null
        : switch (examDaysLeft(exam.date, examToday(ref))) {
            > 0 && final left => l10n.examDaysLeft(left),
            _ => l10n.examToday,
          };
    return TodayOverviewReader(
      decks: decks,
      builder: (_, overview) => switch (overview) {
        TodayOverview(:final progress) when progress.studyMinutes != null =>
          SettingsRow(
            title: l10n.studyTimeTitle,
            value: days ?? studyTimeWords(l10n, progress.studyMinutes!),
            trailing: const SettingsChevron(),
            onTap: () => unawaited(openStudyTime(context, ref, progress)),
          ),
        _ => const SizedBox.shrink(),
      },
    );
  }
}
