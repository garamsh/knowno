import 'package:flutter/material.dart';

import '../../deck/deck.dart';
import '../../design/app_button.dart';
import '../../design/app_sheet.dart';
import '../../design/theme.dart';
import '../../design/word_break.dart';
import '../../l10n/app_localizations.dart';
import 'model.dart';

/// The two sides of a card a model made, as a report sends them.
typedef MadeCard = ({List<Content> front, List<Content> back});

/// Asks why something is reported, under [title] and, when given, what the
/// report sends as [body]; pops with the reason, or nothing when dismissed.
class ReportSheet extends StatefulWidget {
  const ReportSheet({
    super.key,
    required this.title,
    required this.reasons,
    this.body,
  });

  final String title;
  final String? body;

  /// What can be chosen, in this order.
  final List<ReportReason> reasons;

  @override
  State<ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<ReportSheet> {
  ReportReason? _reason;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final reason = _reason;
    return AppSheet(
      title: widget.title,
      body: widget.body,
      content: RadioGroup<ReportReason>(
        groupValue: reason,
        onChanged: (value) => setState(() => _reason = value),
        child: Column(
          children: [
            for (final option in widget.reasons)
              RadioListTile<ReportReason>(
                value: option,
                contentPadding: EdgeInsets.zero,
                title: Text(switch (option) {
                  ReportReason.inappropriate => l10n.reportInappropriate,
                  ReportReason.sexual => l10n.reportSexual,
                  ReportReason.spam => l10n.reportSpam,
                  ReportReason.wrong => l10n.reportWrong,
                  ReportReason.copyright => l10n.reportCopyright,
                  ReportReason.other => l10n.reportOther,
                }, style: AppType.body),
              ),
          ],
        ),
      ),
      actions: [
        AppButton(
          label: l10n.reportConfirm,
          size: AppButtonSize.cta,
          onPressed: reason == null
              ? null
              : () => Navigator.of(context).pop(reason),
        ),
      ],
    );
  }
}

/// Asks which of [cards] is reported; pops with it, or nothing when
/// dismissed.
class MadeCardSheet extends StatefulWidget {
  const MadeCardSheet({super.key, required this.cards});

  final List<MadeCard> cards;

  @override
  State<MadeCardSheet> createState() => _MadeCardSheetState();
}

class _MadeCardSheetState extends State<MadeCardSheet> {
  int? _chosen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final chosen = _chosen;
    return AppSheet(
      title: l10n.reportCardPick,
      content: RadioGroup<int>(
        groupValue: chosen,
        onChanged: (value) => setState(() => _chosen = value),
        child: Column(
          children: [
            for (final (i, card) in widget.cards.indexed)
              RadioListTile<int>(
                value: i,
                contentPadding: EdgeInsets.zero,
                title: Text(
                  keepWords(describeContent(l10n, card.front)),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.body.copyWith(color: colors.ink),
                ),
                subtitle: Text(
                  keepWords(describeContent(l10n, card.back)),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.body.copyWith(color: colors.muted),
                ),
              ),
          ],
        ),
      ),
      actions: [
        AppButton(
          label: l10n.reportCardNext,
          size: AppButtonSize.cta,
          onPressed: chosen == null
              ? null
              : () => Navigator.of(context).pop(widget.cards[chosen]),
        ),
      ],
    );
  }
}
