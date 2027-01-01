import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design/app_button.dart';
import '../../design/app_icon.dart';
import '../../design/app_list_row.dart';
import '../../design/app_sheet.dart';
import '../../design/theme.dart';
import '../../design/word_break.dart';
import '../../l10n/app_localizations.dart';
import '../../photo_import/photo_import.dart';

/// The ways the add sheet offers to add a card.
enum AddCardWay { photo, pdf, spreadsheet, byHand }

/// Asks how to add cards: from photos, the sheet's one primary, from a
/// PDF or a spreadsheet or by hand; null when it is dismissed. Without [photos]
/// it offers only the last two, and it offers a PDF unless the plan takes none.
///
/// Photos and a PDF look the same with none of the plan's photos left: pressing
/// one then says so over the sheet, which stays, with the way to a plan with
/// more where one is offered.
Future<AddCardWay?> showAddCardSheet(
  BuildContext context, {
  required bool photos,
  required PhotoImports? imports,
  required DateTime Function() clock,
}) => showAppSheet<AddCardWay>(
  context,
  builder: (_) => _AddCardSheet(photos: photos, imports: imports, clock: clock),
);

class _AddCardSheet extends ConsumerStatefulWidget {
  const _AddCardSheet({
    required this.photos,
    required this.imports,
    required this.clock,
  });

  final bool photos;
  final PhotoImports? imports;
  final DateTime Function() clock;

  @override
  ConsumerState<_AddCardSheet> createState() => _AddCardSheetState();
}

class _AddCardSheetState extends ConsumerState<_AddCardSheet> {
  /// Whether what the plan lets through is read as a PDF was pressed, and
  /// whether it could not be.
  var _reading = false;
  var _unread = false;

  @override
  void initState() {
    super.initState();
    // A plan with more, bought there or once its offer was left.
    ref.listenManual(photoLimitOfferProvider, (before, now) {
      if (before != null && now == null) unawaited(widget.imports?.readLeft());
    });
  }

  void _go(AddCardWay way) => Navigator.of(context).pop(way);

  /// Goes on to [way], from photos or a PDF, unless the plan has no photo left
  /// and none with more is bought from there.
  /// Where that is not known, the function still refuses what is past it.
  Future<void> _count(AddCardWay way) async {
    final imports = widget.imports;
    final allowance = imports?.allowance;
    if (imports == null || allowance == null || !allowance.usedUp) {
      return _go(way);
    }
    final offer = ref.read(photoLimitOfferProvider);
    final offered = await showLimit(
      context,
      imports,
      describeUsedUp(
        AppLocalizations.of(context),
        allowance,
        widget.clock(),
        offered: offer != null,
      ),
      offer: offer,
    );
    if (offered && mounted && !(imports.allowance?.usedUp ?? true)) _go(way);
  }

  /// Goes on to a PDF once what the plan takes of one is known.
  Future<void> _pdf(PhotoImports imports) async {
    if (_reading) return;
    if (imports.allowance == null) {
      setState(() {
        _reading = true;
        _unread = false;
      });
      await imports.readAllowance();
      if (!mounted) return;
      setState(() {
        _reading = false;
        _unread = imports.allowance == null;
      });
    }
    if (imports.allowance?.pdf != null) await _count(AddCardWay.pdf);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.imports]),
    builder: (context, _) {
      final l10n = AppLocalizations.of(context);
      final colors = AppColors.of(context);
      final imports = widget.photos ? widget.imports : null;
      final allowance = imports?.allowance;
      Widget row(
        AppGlyph icon,
        String label,
        VoidCallback onTap, {
        Widget? trailing,
      }) => AppListRow(
        leading: AppIcon(icon, color: colors.ink2),
        title: label,
        trailing: trailing,
        onTap: onTap,
      );
      return AppSheet(
        title: l10n.newCard,
        body: allowance == null || allowance.usedUp
            ? null
            : describeLeft(l10n, allowance),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpace.s12,
          children: [
            if (widget.photos)
              AppButton(
                label: l10n.photosFrom,
                glyph: AppGlyph.photo,
                size: AppButtonSize.cta,
                onPressed: () => _count(AddCardWay.photo),
              ),
            AppGroup(
              children: [
                if (imports != null &&
                    (allowance == null || allowance.pdf != null))
                  row(
                    AppGlyph.pdf,
                    l10n.pdfFrom,
                    () => _pdf(imports),
                    trailing: _reading
                        ? const SizedBox.square(
                            dimension: AppSpace.s20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : null,
                  ),
                row(
                  AppGlyph.spreadsheet,
                  l10n.spreadsheetPick,
                  () => _go(AddCardWay.spreadsheet),
                ),
                row(
                  AppGlyph.write,
                  l10n.createManually,
                  () => _go(AddCardWay.byHand),
                ),
              ],
            ),
            if (_unread && allowance == null)
              Semantics(
                liveRegion: true,
                child: Text(
                  keepWords(l10n.allowanceUnread),
                  semanticsLabel: l10n.allowanceUnread,
                  style: AppType.note.copyWith(color: colors.muted),
                ),
              ),
          ],
        ),
      );
    },
  );
}
