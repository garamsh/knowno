import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../design/app_icon.dart';
import '../../design/theme.dart';
import '../../design/word_break.dart';
import '../../l10n/app_localizations.dart';

/// The row over the 노트 tab's list that opens exam mode: what it does while
/// [exam] is null, and else the days left, or that it is the exam's day, over
/// the date and how many notes it covers.
class ExamModeRow extends StatelessWidget {
  const ExamModeRow({super.key, required this.exam, required this.onTap});

  final ({DateTime date, int daysLeft, int notes})? exam;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final radius = BorderRadius.circular(AppRadius.row);
    final (title, line) = switch (exam) {
      null => (l10n.examMode, l10n.examRowOff),
      (:final date, :final daysLeft, :final notes) => (
        daysLeft > 0 ? l10n.examDaysLeft(daysLeft) : l10n.examToday,
        l10n.examRowOn(DateFormat.MMMMd(l10n.localeName).format(date), notes),
      ),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.rowGap),
      child: MergeSemantics(
        child: Semantics(
          button: true,
          child: Material(
            color: colors.brandTint,
            borderRadius: radius,
            child: InkWell(
              borderRadius: radius,
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.s16),
                child: Row(
                  spacing: AppSpace.s12,
                  children: [
                    const AppIcon(AppGlyph.calendar),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            keepWords(title),
                            semanticsLabel: title,
                            style: AppType.bodyStrong,
                          ),
                          Text(
                            keepWords(line),
                            semanticsLabel: line,
                            style: AppType.caption.copyWith(color: colors.ink2),
                          ),
                        ],
                      ),
                    ),
                    AppIcon(AppGlyph.chevronRight, color: colors.ink2),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
