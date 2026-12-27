import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../design/app_button.dart';
import '../../design/bottom_actions.dart';
import '../../design/theme.dart';
import '../../design/word_break.dart';
import '../../l10n/app_localizations.dart';
import 'allowance_words.dart';
import 'extraction_client.dart';
import 'gathered_photos.dart';
import 'photo_strip.dart';
import 'photo_viewer.dart';
import 'source_words.dart';

/// The photos gathered before cards are made of them: one large, which can be
/// turned or left out, and under it all of them in the order they are read in,
/// which a drag or two arrows change. Nothing is sent until the button at the
/// bottom.
class GatherView extends StatelessWidget {
  const GatherView({
    super.key,
    required this.gathered,
    required this.allowance,
    required this.most,
    required this.starting,
    required this.onClose,
    required this.onAdd,
    required this.onMake,
    required this.onLearnPlus,
  });

  /// At least one photo.
  final GatheredPhotos gathered;

  /// What the plan lets through; null while it is not known.
  final ExtractionAllowance? allowance;

  /// How many photos cards may be made of now.
  final int most;

  /// Whether making the cards has been asked for and is about to begin.
  final bool starting;

  final VoidCallback onClose;
  final VoidCallback onAdd;
  final VoidCallback onMake;

  /// Opens the offer of a plan that takes several photos; null where none is
  /// made.
  final VoidCallback? onLearnPlus;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final photos = gathered.photos;
    final shown = gathered.shown;
    final note = AppType.note.copyWith(color: colors.muted);
    final title = l10n.gatherTitle(photos.length);
    final line = describePick(l10n, allowance);
    final reading = photos.length < most ? photos.length : most;
    final single = allowance?.single ?? false;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: IconButton(
          tooltip: l10n.close,
          icon: const Icon(LucideIcons.x),
          onPressed: onClose,
        ),
      ),
      body: SafeArea(
        top: false,
        // The photo takes the room left; where a large text size leaves it too
        // little, the screen scrolls.
        child: CustomScrollView(
          slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.gutter,
                      AppSpace.s4,
                      AppSpace.gutter,
                      AppSpace.s16,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: AppSpace.s4,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            keepWords(title),
                            semanticsLabel: title,
                            style: AppType.title.copyWith(color: colors.ink),
                          ),
                        ),
                        Text(
                          keepWords(line),
                          semanticsLabel: line,
                          style: note,
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpace.gutter,
                      ),
                      child: LargePhoto(
                        image: photos[shown].image,
                        turns: photos[shown].turns,
                        onTap: () => showPhotoViewer(
                          context,
                          [for (final photo in photos) photo.image],
                          shown,
                          words: SourceWords.photos(l10n),
                          turns: [for (final photo in photos) photo.turns],
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.gutter,
                      AppSpace.s12,
                      AppSpace.gutter,
                      0,
                    ),
                    child: _Actions(
                      onTurn: starting ? null : gathered.turn,
                      // Without its last photo there is nothing to gather.
                      onDrop: starting
                          ? null
                          : photos.length == 1
                          ? onClose
                          : gathered.removeShown,
                    ),
                  ),
                  if (photos.length > 1)
                    _Order(gathered: gathered, still: starting),
                  if (single && photos.length == 1)
                    _One(
                      image: photos.first.image,
                      turns: photos.first.turns,
                      onLearnPlus: onLearnPlus,
                    )
                  else
                    _Strip(
                      gathered: gathered,
                      still: starting,
                      onAdd: photos.length < most && !starting ? onAdd : null,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: BottomActions(
        secondary: AppButton(
          label: reading == 1 ? l10n.makeCards : l10n.makeCardsOf(reading),
          size: AppButtonSize.cta,
          loading: starting,
          onPressed: onMake,
        ),
      ),
    );
  }
}

/// What is done to the photo shown: turning it and leaving it out, side by side
/// on one surface, or one over the other at the largest text sizes.
class _Actions extends StatelessWidget {
  const _Actions({required this.onTurn, required this.onDrop});

  final VoidCallback? onTurn;
  final VoidCallback? onDrop;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final turn = AppButton(
      label: l10n.photoTurn,
      icon: LucideIcons.rotateCw,
      variant: AppButtonVariant.text,
      onPressed: onTurn,
    );
    final drop = AppButton(
      label: l10n.photoDrop,
      variant: AppButtonVariant.text,
      onPressed: onDrop,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppRadius.button),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s4),
        child: MediaQuery.textScalerOf(context).scale(1) >= 2.5
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [turn, drop],
              )
            : Row(
                children: [
                  Expanded(child: turn),
                  SizedBox(
                    height: AppSpace.s20,
                    child: VerticalDivider(width: 1, color: colors.edge),
                  ),
                  Expanded(child: drop),
                ],
              ),
      ),
    );
  }
}

/// How the order is changed: a line saying a drag does, and the two arrows
/// that move the photo shown one place, which say where it then is.
class _Order extends StatelessWidget {
  const _Order({required this.gathered, required this.still});

  final GatheredPhotos gathered;

  /// Whether the order can no longer be changed.
  final bool still;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final shown = gathered.shown;
    final last = gathered.photos.length - 1;
    // 이, 사, 오 and 구 end in a vowel, as the last digit of a number is read;
    // so do no tens.
    final particle = const {2, 4, 5, 9}.contains((shown + 1) % 10)
        ? 'reul'
        : 'eul';
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.gutter,
        AppSpace.s8,
        AppSpace.s8,
        0,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              keepWords(l10n.photoOrder),
              semanticsLabel: l10n.photoOrder,
              style: AppType.note.copyWith(color: colors.muted),
            ),
          ),
          for (final (icon, label, to) in [
            (
              LucideIcons.arrowLeft,
              l10n.photoMoveBefore(shown + 1, particle),
              shown == 0 ? null : shown - 1,
            ),
            (
              LucideIcons.arrowRight,
              l10n.photoMoveAfter(shown + 1, particle),
              shown == last ? null : shown + 1,
            ),
          ])
            IconButton(
              tooltip: label,
              icon: Icon(icon),
              onPressed: to == null || still
                  ? null
                  : () {
                      gathered.move(shown, to);
                      announcePlace(context, to, last + 1);
                    },
            ),
        ],
      ),
    );
  }
}

/// Says to a screen reader that a photo of [total] now stands at [place].
void announcePlace(BuildContext context, int place, int total) => unawaited(
  SemanticsService.sendAnnouncement(
    View.of(context),
    AppLocalizations.of(context).photoMoved(place + 1, total),
    Directionality.of(context),
  ),
);

/// The gathered photos in order, the one shown ringed, and + after them where
/// more may be added. Holding one and dragging it changes the order.
class _Strip extends StatefulWidget {
  const _Strip({
    required this.gathered,
    required this.still,
    required this.onAdd,
  });

  final GatheredPhotos gathered;
  final bool still;
  final VoidCallback? onAdd;

  @override
  State<_Strip> createState() => _StripState();
}

class _StripState extends State<_Strip> {
  final _scroll = ScrollController();
  GatheredPhoto? _inSight;
  int? _place;

  @override
  void initState() {
    super.initState();
    _keepInSight();
  }

  @override
  void didUpdateWidget(_Strip old) {
    super.didUpdateWidget(old);
    _keepInSight();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Scrolls the strip to the photo shown once another is, or it has moved.
  void _keepInSight() {
    final place = widget.gathered.shown;
    final photo = widget.gathered.photos[place];
    if (identical(photo, _inSight) && place == _place) return;
    _inSight = photo;
    _place = place;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final position = _scroll.position;
      final step = AppSize.stripPhoto.width + AppSpace.s8;
      final start = place * step;
      final end = start + step + 2 * AppSpace.gutter;
      final to = clampDouble(
        position.pixels > start
            ? start
            : position.pixels + position.viewportDimension < end
            ? end - position.viewportDimension
            : position.pixels,
        position.minScrollExtent,
        position.maxScrollExtent,
      );
      if (to == position.pixels) return;
      if (MediaQuery.disableAnimationsOf(context)) {
        _scroll.jumpTo(to);
      } else {
        unawaited(
          _scroll.animateTo(
            to,
            duration: kThemeAnimationDuration,
            curve: Curves.easeOut,
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final gathered = widget.gathered;
    final photos = gathered.photos;
    final onAdd = widget.onAdd;
    return SizedBox(
      // Room for the ring above and under the photos.
      height: AppSize.stripPhoto.height + 2 * AppSpace.s8,
      child: ReorderableListView.builder(
        scrollController: _scroll,
        scrollDirection: Axis.horizontal,
        buildDefaultDragHandles: false,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.gutter,
          vertical: AppSpace.s8,
        ),
        proxyDecorator: (child, _, _) => child,
        itemCount: photos.length,
        itemBuilder: (context, i) => ReorderableDelayedDragStartListener(
          key: ObjectKey(photos[i]),
          index: i,
          enabled: photos.length > 1 && !widget.still,
          child: Padding(
            padding: const EdgeInsets.only(right: AppSpace.s8),
            child: StripPhoto(
              number: i + 1,
              name: AppLocalizations.of(context).photoNumber(i + 1),
              image: photos[i].image,
              turns: photos[i].turns,
              state: null,
              shown: i == gathered.shown,
              onTap: () => gathered.show(i),
            ),
          ),
        ),
        footer: onAdd == null ? null : _Add(onTap: onAdd),
        onReorderItem: (from, to) {
          gathered.move(from, to);
          announcePlace(context, to, photos.length);
        },
      ),
    );
  }
}

/// + after the gathered photos, as large as one of them.
class _Add extends StatelessWidget {
  const _Add({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Semantics(
      container: true,
      button: true,
      label: AppLocalizations.of(context).gatherAdd,
      child: SizedBox.fromSize(
        size: AppSize.stripPhoto,
        child: Material(
          color: colors.surface,
          borderRadius: BorderRadius.circular(AppRadius.chip),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Icon(LucideIcons.plus, color: colors.accent),
          ),
        ),
      ),
    );
  }
}

/// The one photo of a plan that takes one at a time, beside the offer of a
/// plan that takes several, where one is made.
class _One extends StatelessWidget {
  const _One({
    required this.image,
    required this.turns,
    required this.onLearnPlus,
  });

  final ImageProvider? image;
  final int turns;
  final VoidCallback? onLearnPlus;

  @override
  Widget build(BuildContext context) {
    final onLearnPlus = this.onLearnPlus;
    if (onLearnPlus == null) return const SizedBox(height: AppSpace.s8);
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.gutter,
        vertical: AppSpace.s12,
      ),
      child: Row(
        spacing: AppSpace.s16,
        children: [
          // It is the photo shown large, so it does nothing.
          ExcludeSemantics(
            child: IgnorePointer(
              child: StripPhoto(
                number: 1,
                name: l10n.photoNumber(1),
                image: image,
                turns: turns,
                state: null,
                shown: true,
                onTap: () {},
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  keepWords(l10n.gatherPlus),
                  semanticsLabel: l10n.gatherPlus,
                  style: AppType.note.copyWith(color: colors.muted),
                ),
                AppButton(
                  label: l10n.planLearnPlus,
                  variant: AppButtonVariant.accentText,
                  onPressed: onLearnPlus,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
