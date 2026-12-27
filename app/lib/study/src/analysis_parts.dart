import 'package:flutter/material.dart' hide Card;
import 'package:intl/intl.dart';

import '../../deck/deck.dart';
import '../../design/app_button.dart';
import '../../design/app_icon.dart';
import '../../design/theme.dart';
import '../../design/word_break.dart';
import '../../l10n/app_localizations.dart';
import 'analysis_style.dart';

/// A surface on the ground that only shows: no edge and no border.
class AnalysisPanel extends StatelessWidget {
  const AnalysisPanel({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppColors.of(context).surface,
      borderRadius: BorderRadius.circular(AnalysisStyle.panelRadius),
    ),
    child: Padding(
      // A heading is as tall as a touch target, which holds room over its
      // title already.
      padding: const EdgeInsets.all(AnalysisStyle.panelPadding).copyWith(
        top: children.firstOrNull is PanelTitle
            ? AnalysisStyle.panelPadding - AnalysisStyle.titleRoom
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );
}

/// A panel's heading: its [glyph] and [title], and the [link] at its end where
/// it leads somewhere.
class PanelTitle extends StatelessWidget {
  const PanelTitle({
    super.key,
    required this.glyph,
    required this.title,
    this.link,
    this.onLink,
  });

  final AppGlyph glyph;
  final String title;
  final String? link;
  final VoidCallback? onLink;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final link = this.link;
    return Padding(
      padding: const EdgeInsets.only(
        bottom: AppSpace.s16 - AnalysisStyle.titleRoom,
      ),
      // The link goes under the heading where both do not fit.
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: AppSpace.s8,
        children: [
          Semantics(
            header: true,
            // As tall as the link, so a title stands as high without one.
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AnalysisStyle.headingHeight,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: AnalysisStyle.titleIconGap,
                children: [
                  AppIcon(glyph, size: AnalysisStyle.titleIcon),
                  Flexible(
                    child: Text(
                      keepWords(title),
                      semanticsLabel: title,
                      style: AnalysisStyle.title.copyWith(color: colors.ink),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (link != null)
            AppButton(
              label: link,
              variant: AppButtonVariant.onward,
              onPressed: onLink,
            ),
        ],
      ),
    );
  }
}

/// A card often missed: its front, what it answers and how often, parted by a
/// vertical line, the shorter side in the middle of the row.
class MissedRow extends StatelessWidget {
  const MissedRow({super.key, required this.card, required this.times});

  final Card card;

  /// The study days it was not known on review.
  final int times;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final front = describeContent(l10n, card.front);
    final back = describeContent(l10n, card.back);
    final count = Text.rich(
      TextSpan(
        children: [
          TextSpan(text: '$times', style: AppType.bodyStrong),
          TextSpan(text: l10n.analysisWrongSuffix),
        ],
      ),
      style: AnalysisStyle.small.copyWith(color: colors.dontKnowText),
    );
    Widget side(String text) => Text(
      keepWords(text),
      semanticsLabel: text,
      style: AppType.body.copyWith(color: colors.ink),
    );
    // Large text leaves no width for three columns, so they stack.
    final stacked =
        MediaQuery.textScalerOf(context).scale(AppType.body.fontSize!) >
        AppType.body.fontSize! * AnalysisStyle.stackedScale;
    return MergeSemantics(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AnalysisStyle.rowMin),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
          child: stacked
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [side(front), side(back), count],
                )
              : IntrinsicHeight(
                  child: Row(
                    children: [
                      SizedBox(
                        width: AnalysisStyle.frontWidth,
                        child: side(front),
                      ),
                      VerticalDivider(
                        width: AppSpace.s32,
                        thickness: AnalysisStyle.rule,
                        color: colors.outline,
                      ),
                      Expanded(child: side(back)),
                      const SizedBox(width: AppSpace.s8),
                      count,
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

/// The missed rows with a line between two.
List<Widget> missedRows(BuildContext context, Iterable<(Card, int)> missed) => [
  for (final (index, (card, times)) in missed.indexed) ...[
    if (index > 0)
      Divider(
        height: AnalysisStyle.rule,
        thickness: AnalysisStyle.rule,
        color: AppColors.of(context).hairline,
      ),
    MissedRow(card: card, times: times),
  ],
];

/// [time] in minutes, with the hours once there is one.
String analysisTime(AppLocalizations l10n, Duration time) {
  final minutes = time.inMinutes;
  return minutes < 60
      ? l10n.analysisMinutes(minutes)
      : l10n.analysisHours(minutes ~/ 60, minutes % 60);
}

/// The calendar [date] written for [context]'s locale.
String analysisDate(BuildContext context, DateTime date) =>
    DateFormat.MMMd(Localizations.localeOf(context).toLanguageTag())
        .format(DateTime(date.year, date.month, date.day));

/// The weekday of the calendar [date] for [context]'s locale: its one letter
/// with [short], else its name.
String analysisWeekday(
  BuildContext context,
  DateTime date, {
  bool short = false,
}) {
  final locale = Localizations.localeOf(context).toLanguageTag();
  return (short ? DateFormat.E(locale) : DateFormat.EEEE(locale)).format(
    DateTime(date.year, date.month, date.day),
  );
}
