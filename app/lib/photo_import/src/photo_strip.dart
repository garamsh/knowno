import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../design/theme.dart';
import '../../l10n/app_localizations.dart';
import 'import_job.dart';

/// Several photos in a row that scrolls sideways, each small, under its number
/// or, once read or failed, under a mark of it; the one [shown] large
/// elsewhere has a ring. A tap shows another.
class PhotoStrip extends StatelessWidget {
  const PhotoStrip({
    super.key,
    required this.photos,
    required this.shown,
    required this.onShow,
  });

  final List<({ImageProvider? image, PhotoState state})> photos;
  final int shown;
  final ValueChanged<int> onShow;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    // Room for the ring above and under the photos.
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpace.gutter,
      vertical: AppSpace.s8,
    ),
    child: Row(
      spacing: AppSpace.s8,
      children: [
        for (final (i, photo) in photos.indexed)
          _StripPhoto(
            number: i + 1,
            image: photo.image,
            state: photo.state,
            shown: i == shown,
            onTap: () => onShow(i),
          ),
      ],
    ),
  );
}

class _StripPhoto extends StatelessWidget {
  const _StripPhoto({
    required this.number,
    required this.image,
    required this.state,
    required this.shown,
    required this.onTap,
  });

  final int number;
  final ImageProvider? image;
  final PhotoState state;
  final bool shown;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final image = this.image;
    final radius = BorderRadius.circular(AppRadius.chip);
    final (IconData? mark, String status) = switch (state) {
      PhotoRead(:final cards) => (
        LucideIcons.check,
        l10n.cardCount(cards.length),
      ),
      PhotoFailed() => (LucideIcons.circleAlert, l10n.photoFailed),
      PhotoReading() => (null, l10n.photoReading),
      PhotoWaiting() => (null, l10n.photoWaiting),
    };
    return Semantics(
      container: true,
      button: true,
      selected: shown,
      label: '${l10n.photoNumber(number)}, $status',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            boxShadow: [
              if (shown) ...[
                BoxShadow(color: colors.accent, spreadRadius: 5),
                BoxShadow(color: colors.ground, spreadRadius: 2),
              ],
            ],
          ),
          child: ClipRRect(
            borderRadius: radius,
            child: SizedBox.fromSize(
              size: AppSize.stripPhoto,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (image == null)
                    ColoredBox(color: colors.hairline)
                  else
                    Image(
                      image: ResizeImage.resizeIfNeeded(
                        thumbnailDecodeWidth,
                        null,
                        image,
                      ),
                      fit: BoxFit.cover,
                    ),
                  if (mark != null)
                    ColoredBox(
                      color: colors.scrim,
                      // White over the scrim in both themes, as on the hero.
                      child: Icon(mark, color: colors.onHero),
                    )
                  else
                    Align(
                      alignment: Alignment.topLeft,
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpace.s4),
                        child: _Number(number),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A photo's number on it, no larger than its place at any text size, since
/// the photo is named by it to a screen reader.
class _Number extends StatelessWidget {
  const _Number(this.number);

  final int number;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      constraints: const BoxConstraints(minWidth: AppSize.stripNumber),
      height: AppSize.stripNumber,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s4),
      decoration: ShapeDecoration(
        color: colors.ink,
        shape: const StadiumBorder(),
      ),
      // As wide as the number, and not as the photo it stands on.
      child: Center(
        widthFactor: 1,
        child: Text(
          '$number',
          textScaler: TextScaler.noScaling,
          style: AppType.note.copyWith(
            color: colors.onInk,
            height: 1,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

/// A photo filling its place, which a tap opens whole; plain until it is
/// prepared.
class LargePhoto extends StatelessWidget {
  const LargePhoto({super.key, required this.image, required this.onTap});

  final ImageProvider? image;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final image = this.image;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSize.largePhotoMin),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.button),
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: colors.hairline),
            // Laid in the stack, so the photo's own size asks for no room.
            if (image != null)
              Positioned.fill(
                child: Semantics(
                  container: true,
                  button: true,
                  image: true,
                  label: AppLocalizations.of(context).photoThumbnail,
                  excludeSemantics: true,
                  onTap: onTap,
                  child: GestureDetector(
                    onTap: onTap,
                    child: Image(
                      image: image,
                      fit: BoxFit.cover,
                      alignment: Alignment.topCenter,
                      gaplessPlayback: true,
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
