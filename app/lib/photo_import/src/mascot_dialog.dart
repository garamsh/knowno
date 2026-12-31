import 'package:flutter/material.dart';

import '../../design/app_button.dart';
import '../../design/mascot.dart';
import '../../design/theme.dart';
import '../../design/word_break.dart';
import '../../l10n/app_localizations.dart';
import 'card_meadow.dart';

/// Opens over the current screen or sheet the card on which the mascot says
/// that a limit is met: [title], [line] under it, read as one where it is of
/// two lines, and, on 홈's meadow under the
/// mascot, [action] and the way to close it (ADR 0362). Resolves to whether
/// [action] was pressed; what is under it stays as it was.
Future<bool> showMascotDialog(
  BuildContext context, {
  required String title,
  String? line,
  String? action,
}) async {
  final colors = AppColors.of(context);
  final pressed = await showDialog<bool>(
    context: context,
    useRootNavigator: false,
    barrierColor: colors.scrim,
    animationStyle: MediaQuery.disableAnimationsOf(context)
        ? AnimationStyle.noAnimation
        : null,
    builder: (_) => _MascotDialog(title: title, line: line, action: action),
  );
  return pressed ?? false;
}

class _MascotDialog extends StatelessWidget {
  const _MascotDialog({
    required this.title,
    required this.line,
    required this.action,
  });

  final String title;
  final String? line;
  final String? action;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final line = this.line;
    final action = this.action;
    // Where the words are large or the screen is low, they and the buttons
    // take the mascot's room, and scroll where even that is too little.
    final roomy =
        MediaQuery.textScalerOf(context).scale(1) < 1.6 &&
        MediaQuery.sizeOf(context).height >= AppSize.mascotDialogScreen;
    return Dialog(
      backgroundColor: colors.surface,
      elevation: 0,
      insetPadding: const EdgeInsets.all(AppSpace.s28),
      constraints: const BoxConstraints(maxWidth: AppSize.mascotDialogWidth),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.s20,
                AppSpace.s28,
                AppSpace.s20,
                AppSpace.s20,
              ),
              child: Column(
                spacing: AppSpace.s8,
                children: [
                  Semantics(
                    header: true,
                    namesRoute: true,
                    child: Text(
                      keepWords(title),
                      semanticsLabel: title,
                      textAlign: TextAlign.center,
                      style: AppType.headline.copyWith(color: colors.ink),
                    ),
                  ),
                  if (line != null)
                    Text(
                      keepWords(line),
                      semanticsLabel: line.replaceAll('\n', ' '),
                      textAlign: TextAlign.center,
                      style: AppType.body.copyWith(color: colors.muted),
                    ),
                ],
              ),
            ),
            CardMeadow(
              flowers: action != null,
              mascot: roomy
                  ? const Mascot(
                      expression: MascotExpression.happy,
                      size: AppSize.mascotDialog,
                      still: true,
                    )
                  : null,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.s20,
                  // The slope, with its flowers, between the feet and the
                  // buttons.
                  AppSpace.s40 + AppSpace.s4,
                  AppSpace.s20,
                  AppSpace.s12,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpace.s4,
                  children: [
                    if (action != null)
                      AppButton(
                        label: action,
                        size: AppButtonSize.cta,
                        onPressed: () => Navigator.of(context).pop(true),
                      ),
                    AppButton(
                      label: AppLocalizations.of(context).close,
                      variant: action == null
                          ? AppButtonVariant.flat
                          : AppButtonVariant.text,
                      onPressed: () => Navigator.of(context).pop(false),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
