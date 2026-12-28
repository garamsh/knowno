import 'package:flutter/material.dart';

import '../../deck/deck.dart';
import '../../design/app_button.dart';
import '../../design/app_sheet.dart';
import '../../l10n/app_localizations.dart';
import 'choices.dart';
import 'model.dart';

/// The two sides of a card a model made, as a report sends them.
typedef MadeCard = List<Cell>;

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
      content: ChoiceRows<ReportReason>(
        choices: [
          for (final option in widget.reasons)
            (
              title: switch (option) {
                ReportReason.inappropriate => l10n.reportInappropriate,
                ReportReason.sexual => l10n.reportSexual,
                ReportReason.spam => l10n.reportSpam,
                ReportReason.wrong => l10n.reportWrong,
                ReportReason.copyright => l10n.reportCopyright,
                ReportReason.other => l10n.reportOther,
              },
              value: option,
            ),
        ],
        chosen: reason,
        onChosen: (value) => setState(() => _reason = value),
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
    final chosen = _chosen;
    final sides = [for (final card in widget.cards) sidesOf(card)];
    return AppSheet(
      title: l10n.reportCardPick,
      content: ChoiceRows<int>(
        choices: [
          for (final (i, side) in sides.indexed)
            (title: describeContent(l10n, side.front), value: i),
        ],
        subtitleOf: (i) => describeContent(l10n, sides[i].back),
        chosen: chosen,
        onChosen: (value) => setState(() => _chosen = value),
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
