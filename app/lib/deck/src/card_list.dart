import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../design/app_icon.dart';
import '../../design/side_by_side.dart';
import '../../design/theme.dart';
import '../../design/word_break.dart';
import '../../l10n/app_localizations.dart';
import 'card_frame.dart';
import 'content.dart';
import 'markup.dart';
import 'markup_span.dart';
import 'near_blank.dart';
import 'content_view.dart';
import 'image_block.dart';
import 'whole_card_view.dart';

/// A card's row in a note's card list, a surface of its own, as a made card
/// is: a split card its front and its answer side by side with a line between,
/// a whole card its 칸 as [WholeCardView.listed] draws them (ADR 0370). A
/// photo of the front is a thumbnail and a sound an icon. A tap opens the card
/// with [onOpen], and a screen reader hears the row as one button; without
/// [onOpen] the row opens nothing and is no button.
class CardBackRow extends StatelessWidget {
  const CardBackRow({
    super.key,
    required this.front,
    required this.back,
    this.cells,
    this.onOpen,
  });

  final List<Content> front;
  final List<Content> back;

  /// The 칸 a framed card stores; null on a card converted from its sides.
  final List<Cell>? cells;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final cells = this.cells ?? cellsToDraw(front, back);
    final whole = isDrawnWhole(cells);
    final spokenFront = whole
        ? spokenCells(l10n, cells, revealed: false)
        : spokenContent(l10n, front, revealed: false);
    final spokenBack = whole
        ? spokenCells(l10n, cells, revealed: true)
        : describeContent(l10n, back);
    return Semantics(
      container: true,
      button: onOpen != null,
      label: l10n.cardBackShown(spokenFront, spokenBack),
      onTapHint: onOpen == null ? null : l10n.editCard,
      onTap: onOpen,
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.s8),
        child: Material(
          color: colors.surface,
          borderRadius: BorderRadius.circular(AppRadius.field),
          clipBehavior: Clip.antiAlias,
          child: _pressable(
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppSize.cardRow),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.s16,
                  vertical: AppSpace.s12,
                ),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  heightFactor: 1,
                  child: whole
                      ? WholeCardView.listed(cells, style: AppType.body)
                      : _sides(context),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// [child] under a press's ink where the row opens something, else as it is.
  Widget _pressable(Widget child) =>
      onOpen == null ? child : InkWell(onTap: onOpen, child: child);

  Widget _sides(BuildContext context) {
    final colors = AppColors.of(context);
    final front = _side(context, this.front, AppType.bodyStrong);
    if (back.isEmpty) return front;
    final answer = _side(
      context,
      back,
      AppType.body.copyWith(color: colors.ink),
    );
    return LayoutBuilder(
      builder: (context, constraints) =>
          cardLayoutOf(
            context,
            constraints.maxWidth + 2 * AppSpace.s16,
          ).sideBySide
          ? SideBySide(front: front, back: answer, line: colors.line)
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpace.s8,
              children: [front, answer],
            ),
    );
  }

  /// One side in [style]: its photos as thumbnails, then its words, each
  /// sound an icon after them.
  Widget _side(BuildContext context, List<Content> side, TextStyle style) {
    final l10n = AppLocalizations.of(context);
    final photos = side.whereType<ImageContent>().toList();
    final sounds = side.whereType<AudioContent>().length;
    final words = [
      for (final block in side)
        if (block is! ImageContent && block is! AudioContent) block,
    ];
    final text = Text.rich(
      TextSpan(
        children: [
          contentSpan(l10n, words, wrap: keepWords),
          for (var sound = 0; sound < sounds; sound++)
            const WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Padding(
                padding: EdgeInsetsDirectional.only(start: AppSpace.s4),
                child: AppIcon(AppGlyph.sound),
              ),
            ),
        ],
      ),
      maxLines: listedLines,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
    if (photos.isEmpty) return text;
    return Wrap(
      spacing: AppSpace.s12,
      runSpacing: AppSpace.s8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final photo in photos)
          ClipRRect(
            borderRadius: BorderRadius.circular(AppSpace.s8),
            child: SizedBox.square(
              dimension: AppSize.tapTarget,
              child: FittedBox(
                fit: BoxFit.cover,
                clipBehavior: Clip.hardEdge,
                child: SizedBox(
                  width: photo.width.toDouble(),
                  height: photo.height.toDouble(),
                  child: ImagePhoto(
                    photo,
                    decodeWidth: _thumbnailWidth(context, photo),
                  ),
                ),
              ),
            ),
          ),
        if (words.isNotEmpty || sounds > 0) text,
      ],
    );
  }
}

/// The width [photo] is decoded at for its thumbnail: its shorter side as many
/// pixels as the square it covers, and no wider than it is.
int _thumbnailWidth(BuildContext context, ImageContent photo) {
  final side = AppSize.tapTarget * MediaQuery.devicePixelRatioOf(context);
  final scale = side / math.min(photo.width, photo.height);
  return scale >= 1 ? photo.width : (photo.width * scale).ceil();
}

/// A whole card as a screen reader reads it: its 칸 in order, as
/// [spokenContent] reads their parts, each added part after its first when
/// [revealed] (ADR 0137).
String spokenCells(
  AppLocalizations l10n,
  List<Cell> cells, {
  required bool revealed,
}) => spokenContent(l10n, [
  for (final part in partsOf(cells, revealed: revealed)) part.block,
], revealed: revealed);

/// One line of text for a card side: a cloze or a table with its blanks
/// filled, a photo as "사진", a sound as "소리", and a block this version
/// cannot show named by its type.
String describeContent(AppLocalizations l10n, List<Content> blocks) => blocks
    .map(
      (block) => switch (block) {
        TextContent(:final plain) => plain,
        ClozeContent(:final filled) || TableContent(:final filled) => filled,
        SensesContent(:final lines) => lines,
        ImageContent() => l10n.blockImage,
        AudioContent() => l10n.blockAudio,
        UnsupportedContent(:final type) => l10n.unsupportedContent(type),
      },
    )
    .join(' ');

/// A card side as a screen reader reads it: as [describeContent] has it, but
/// each blank as its answer only when [revealed], else as "빈칸", a table row
/// by row, its cells joined by commas, a span in its cell's text, and the
/// blocks as sentences.
String spokenContent(
  AppLocalizations l10n,
  List<Content> blocks, {
  required bool revealed,
}) {
  String blank(String answer) => revealed ? answer : l10n.blank;
  return blocks
      .map(
        (block) => switch (block) {
          ClozeContent(:final text) => markupPlain(
            markupEngine.parse(text),
            cloze: (run) => blank(answerText(run)),
          ),
          TableContent(:final columns, :final rows) => [
            columns.join(', '),
            for (final (row, cells) in rows.indexed)
              [
                for (final (column, _) in cells.indexed)
                  [
                    for (final run in block.cellRuns(row, column))
                      run.blank ? blank(run.text) : run.text,
                  ].join(),
              ].join(', '),
          ].join('. '),
          // A photo, then each box as a blank, or its answer once revealed.
          ImageContent(:final boxes) => [
            l10n.blockImage,
            for (final box in boxes)
              switch (box.answer) {
                final answer? when answer.trim().isNotEmpty => blank(answer),
                _ => l10n.blank,
              },
          ].join(', '),
          _ => describeContent(l10n, [block]),
        },
      )
      .join('. ');
}
