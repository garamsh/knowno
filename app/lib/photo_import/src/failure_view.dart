import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../design/app_button.dart';
import '../../design/bottom_actions.dart';
import '../../design/theme.dart';
import '../../design/word_break.dart';
import '../../l10n/app_localizations.dart';
import 'failure.dart';
import 'failure_message.dart';
import 'import_job.dart';

/// What the user can do about a failure, in the words of its button.
typedef FailureAction = ({String label, VoidCallback onTap});

/// No card came of the photos: the photo where there is one, why, in the
/// middle, and at the foot up to two [actions], the first the screen's primary.
class FailureView extends StatelessWidget {
  const FailureView({
    super.key,
    required this.failure,
    this.pdf = false,
    this.unread,
    required this.image,
    required this.onOpenPhoto,
    required this.actions,
  });

  final PhotoImportFailure failure;

  /// Whether it is of pages of a PDF.
  final bool pdf;

  /// That the photos were not read, the title where that is the reason.
  final String? unread;

  /// The photo that was not read; null where the failure came instead of one.
  final ImageProvider? image;
  final VoidCallback onOpenPhoto;
  final List<FailureAction> actions;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final (title, body) = describeNoCards(
      l10n,
      failure,
      pdf: pdf,
      unread: unread,
    );
    final image = this.image;
    AppButton button(FailureAction action, AppButtonVariant variant) =>
        AppButton(
          label: action.label,
          variant: variant,
          size: AppButtonSize.cta,
          onPressed: action.onTap,
        );
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: l10n.close,
          icon: const Icon(LucideIcons.x),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        top: false,
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.s24,
                vertical: AppSpace.s12,
              ),
              sliver: SliverFillRemaining(
                hasScrollBody: false,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (image != null) ...[
                      _FailedPhoto(
                        image: image,
                        label: pdf ? l10n.sourcePdf : l10n.photoThumbnail,
                        onTap: onOpenPhoto,
                      ),
                      const SizedBox(height: AppSpace.s20),
                    ],
                    Semantics(
                      header: true,
                      child: Text(
                        keepWords(title),
                        semanticsLabel: title,
                        textAlign: TextAlign.center,
                        style: AppType.title.copyWith(color: colors.ink),
                      ),
                    ),
                    const SizedBox(height: AppSpace.s4),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        keepWords(body),
                        semanticsLabel: body,
                        textAlign: TextAlign.center,
                        style: AppType.body.copyWith(color: colors.muted),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: switch (actions) {
        [] => null,
        [final only] => BottomActions(
          secondary: button(only, AppButtonVariant.primary),
        ),
        [final first, final second, ...] => BottomActions(
          secondary: button(second, AppButtonVariant.secondary),
          primary: button(first, AppButtonVariant.primary),
        ),
      },
    );
  }
}

/// The photo no card came of, small, under a mark at its corner; a tap opens it
/// whole.
class _FailedPhoto extends StatelessWidget {
  const _FailedPhoto({
    required this.image,
    required this.label,
    required this.onTap,
  });

  /// How far the mark stands out of the photo's corner.
  static const _out = AppSpace.s12;

  final ImageProvider image;

  /// What a screen reader calls it.
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Semantics(
      container: true,
      button: true,
      image: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        onTap: onTap,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.smallPhoto),
              child: ColoredBox(
                color: colors.hairline,
                child: Image(
                  image: ResizeImage.resizeIfNeeded(
                    thumbnailDecodeWidth,
                    null,
                    image,
                  ),
                  width: AppSize.failedPhoto.width,
                  height: AppSize.failedPhoto.height,
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                ),
              ),
            ),
            Positioned(
              right: -_out,
              bottom: -_out,
              child: Container(
                width: AppSize.failedMark,
                height: AppSize.failedMark,
                decoration: BoxDecoration(
                  color: colors.dontKnowText,
                  shape: BoxShape.circle,
                  // Parts the mark from the photo.
                  border: Border.all(
                    color: colors.ground,
                    width: 2,
                    strokeAlign: BorderSide.strokeAlignOutside,
                  ),
                ),
                child: Center(
                  child: Text(
                    '!',
                    textScaler: TextScaler.noScaling,
                    style: AppType.button.copyWith(
                      color: colors.onDontKnowText,
                      height: 1,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
