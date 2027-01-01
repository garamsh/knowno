import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../deck/deck.dart';
import '../../design/settings_list.dart';
import '../../l10n/app_localizations.dart';
import '../../study/study.dart';
import 'open_study_time.dart';
import 'study_time_sheet.dart';

/// 학습's "하루 학습 시간", with the picked time, which opens its sheet. It
/// shows where today is counted from a picked time, and the screen leaves it
/// out where that is not open or there is no note.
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
    return TodayOverviewReader(
      decks: decks,
      builder: (_, overview) => switch (overview) {
        TodayOverview(:final progress) when progress.time != null =>
          SettingsRow(
            title: l10n.studyTimeTitle,
            value: studyTimeWords(l10n, progress.time!.chosen),
            trailing: const SettingsChevron(),
            onTap: () => unawaited(
              openStudyTime(context, ref, progress, progress.time!),
            ),
          ),
        _ => const SizedBox.shrink(),
      },
    );
  }
}
