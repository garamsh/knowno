import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../design/app_button.dart';
import '../../design/bottom_actions.dart';
import '../../design/mascot.dart';
import '../../design/theme.dart';
import '../../design/word_break.dart';
import '../../l10n/app_localizations.dart';
import 'failure.dart';
import 'import_job.dart';
import 'photo_strip.dart';
import 'photo_viewer.dart';
import 'source_words.dart';

/// The photos of a job's batch while cards are made of them: one photo large,
/// under what it is used for, and how far the reading is beside the mascot.
/// With several, a strip marks each one read or failed, and "사진 n장 중 k장
/// 읽음" states k over a bar of it.
class MakingView extends StatefulWidget {
  const MakingView({
    super.key,
    required this.job,
    required this.onClose,
    required this.onCancel,
    required this.onShowCards,
  });

  final ImportJob job;

  /// Leaves the screen while the photos go on being read.
  final VoidCallback onClose;

  /// Sends no more photos, or ends the import while none is read.
  final VoidCallback onCancel;

  /// Shows the cards there are already, while the rest are read.
  final VoidCallback onShowCards;

  @override
  State<MakingView> createState() => _MakingViewState();
}

class _MakingViewState extends State<MakingView> {
  /// The photo the user chose to see; until then the one being read is shown.
  JobPhoto? _chosen;

  /// The photo shown large, by its place in [photos].
  int _shownOf(List<JobPhoto> photos) {
    if (_chosen case final chosen? when photos.contains(chosen)) {
      return photos.indexOf(chosen);
    }
    for (final reading in [
      photos.indexWhere((photo) => photo.state is PhotoReading),
      photos.indexWhere((photo) => photo.state is PhotoWaiting),
    ]) {
      if (reading >= 0) return reading;
    }
    return photos.length - 1;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final job = widget.job;
    final photos = job.batch;
    final images = [for (final photo in photos) job.imageOf(photo)];
    final several = photos.length > 1 || job.list != null;
    final shown = _shownOf(photos);
    final words = SourceWords.of(l10n, photos);
    final status = several
        ? words.readOf(job.read, photos.length)
        : words.reading(shown);
    final limitNote = switch (job.limitLeft) {
      (:final count, period: LimitPeriod.day) when words.pdf =>
        l10n.pagesLeftToday(count),
      (:final count, period: LimitPeriod.month) when words.pdf =>
        l10n.pagesLeftThisMonth(count),
      (:final count, period: LimitPeriod.day) => l10n.photosLeftToday(count),
      (:final count, period: LimitPeriod.month) => l10n.photosLeftThisMonth(
        count,
      ),
      null => null,
    };
    final note = AppType.note.copyWith(color: colors.muted);
    final cancel = AppButton(
      label: l10n.cancel,
      variant: AppButtonVariant.flat,
      onPressed: widget.onCancel,
    );
    // The cards of a photo read wait for no other photo.
    final showCards = switch (job.list) {
      final list? => AppButton(
        label: l10n.makingShowCards(list.rows.length),
        variant: AppButtonVariant.flat,
        onPressed: widget.onShowCards,
      ),
      null => null,
    };
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: IconButton(
          tooltip: l10n.close,
          icon: const Icon(LucideIcons.x),
          onPressed: widget.onClose,
        ),
      ),
      body: SafeArea(
        top: false,
        // The photo takes the room left; where a large text size or failures
        // leave it too little, the screen scrolls.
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
                          liveRegion: true,
                          child: Text(
                            keepWords(l10n.extractingTitle),
                            semanticsLabel: l10n.extractingTitle,
                            style: AppType.title.copyWith(color: colors.ink),
                          ),
                        ),
                        for (final line in [words.note, ?limitNote])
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
                        image: images.elementAtOrNull(shown),
                        label: words.pdf ? words.name(shown) : null,
                        onTap: () => showPhotoViewer(
                          context,
                          images,
                          shown,
                          words: words,
                        ),
                      ),
                    ),
                  ),
                  if (several) ...[
                    const SizedBox(height: AppSpace.s8),
                    PhotoStrip(
                      photos: [
                        for (final (i, photo) in photos.indexed)
                          (image: images[i], state: photo.state),
                      ],
                      words: words,
                      shown: shown,
                      onShow: (i) => setState(() => _chosen = photos[i]),
                    ),
                  ],
                  _Progress(
                    status: status,
                    value: several ? job.read / photos.length : null,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: showCards != null && !job.waiting
          // Every photo is sent, so nothing is left to stop.
          ? BottomActions(secondary: showCards)
          : BottomActions(secondary: cancel, primary: showCards),
    );
  }
}

/// How far the reading is: [status] over a bar of [value], which moves without
/// end while it is null, beside the thinking mascot.
class _Progress extends StatelessWidget {
  const _Progress({required this.status, required this.value});

  final String status;
  final double? value;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.all(AppSpace.gutter),
      child: Row(
        spacing: AppSpace.s12,
        children: [
          const Mascot(
            expression: MascotExpression.thinking,
            size: AppSize.mascotState,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpace.s8,
              children: [
                Semantics(
                  liveRegion: true,
                  child: Text(
                    keepWords(status),
                    semanticsLabel: status,
                    style: AppType.body.copyWith(
                      color: colors.ink,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                ExcludeSemantics(
                  child: LinearProgressIndicator(
                    value: value,
                    minHeight: AppSize.stateBar,
                    color: colors.accent,
                    backgroundColor: colors.line,
                    borderRadius: BorderRadius.circular(AppSize.stateBar),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
