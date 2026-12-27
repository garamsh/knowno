import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../design/app_button.dart';
import '../../design/app_list_row.dart';
import '../../design/app_sheet.dart';
import '../../design/theme.dart';
import '../../design/word_break.dart';
import '../../l10n/app_localizations.dart';
import '../../photo_import/photo_import.dart';

/// The ways the add sheet offers to add a card; [plus] leads to a plan with
/// more photos.
enum AddCardWay { photo, pdf, plus, spreadsheet, byHand }

/// Asks how to add cards: from photos, the sheet's one primary, from a
/// spreadsheet or by hand; null when it is dismissed. Without [photos] it offers
/// only the last two, and it offers a PDF only where the plan takes one. Where the
/// plan's photos are used up it says so, and when
/// they are back, in the photos' place, with the way to a plan with more where
/// [offersPlus].
Future<AddCardWay?> showAddCardSheet(
  BuildContext context, {
  required bool photos,
  required PhotoImports? imports,
  required bool offersPlus,
  required DateTime Function() clock,
}) => showAppSheet<AddCardWay>(
  context,
  builder: (context) => ListenableBuilder(
    listenable: Listenable.merge([imports]),
    builder: (context, _) {
      final l10n = AppLocalizations.of(context);
      final allowance = photos ? imports?.allowance : null;
      final usedUp = allowance != null && allowance.usedUp;
      void choose(AddCardWay way) => Navigator.of(context).pop(way);
      return AppSheet(
        title: l10n.newCard,
        body: allowance == null || usedUp
            ? null
            : describeLeft(l10n, allowance),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpace.s12,
          children: [
            if (allowance != null && usedUp) ...[
              _UsedUp(allowance: allowance, now: clock()),
              if (offersPlus)
                AppButton(
                  label: l10n.planLearnPlus,
                  size: AppButtonSize.cta,
                  onPressed: () => choose(AddCardWay.plus),
                ),
            ] else if (photos)
              AppButton(
                label: l10n.photosFrom,
                icon: LucideIcons.image,
                size: AppButtonSize.cta,
                onPressed: () => choose(AddCardWay.photo),
              ),
            AppGroup(
              children: [
                for (final (way, icon, label) in [
                  if (allowance?.pdf != null && !usedUp)
                    (AddCardWay.pdf, LucideIcons.fileText, l10n.pdfFrom),
                  (
                    AddCardWay.spreadsheet,
                    LucideIcons.table,
                    l10n.spreadsheetPick,
                  ),
                  (AddCardWay.byHand, LucideIcons.pencil, l10n.createManually),
                ])
                  AppListRow(
                    leading: Icon(icon, color: AppColors.of(context).ink2),
                    title: label,
                    onTap: () => choose(way),
                  ),
              ],
            ),
          ],
        ),
      );
    },
  ),
);

/// That the plan's photos are used up, and when they are back.
class _UsedUp extends StatelessWidget {
  const _UsedUp({required this.allowance, required this.now});

  final ExtractionAllowance allowance;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final (:title, :again) = describeUsedUp(
      AppLocalizations.of(context),
      allowance,
      now,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.brandTint,
        borderRadius: BorderRadius.circular(AppRadius.group),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpace.s4,
          children: [
            Text(
              keepWords(title),
              semanticsLabel: title,
              style: AppType.bodyStrong.copyWith(color: colors.ink),
            ),
            Text(
              keepWords(again),
              semanticsLabel: again,
              style: AppType.note.copyWith(color: colors.muted),
            ),
          ],
        ),
      ),
    );
  }
}
