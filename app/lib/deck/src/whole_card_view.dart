import 'dart:math';

import 'package:flutter/material.dart' hide Card;

import '../../design/side_by_side.dart';
import '../../design/theme.dart';
import '../../design/word_break.dart';
import '../../l10n/app_localizations.dart';
import 'audio_block.dart';
import 'card_frame.dart';
import 'card_list.dart';
import 'card_text.dart';
import 'content.dart';
import 'content_view.dart';
import 'hidden_box.dart';
import 'image_block.dart';
import 'markup.dart';
import 'markup_span.dart';
import 'marked_text.dart';
import 'model.dart';
import 'near_blank.dart';

/// Whether a card of [cells] is drawn whole, each 칸 in place, rather than
/// split: whether it holds a self-revealing 칸 (ADR 0137).
bool isDrawnWhole(List<Cell> cells) => cells.any((cell) => cell is BlankCell);

/// The 칸 a card of [front] and [back] is drawn from: its blocks converted,
/// and each block this build cannot show kept after them.
List<Cell> cellsToDraw(List<Content> front, List<Content> back) {
  List<Content> known(List<Content> side) =>
      side.where((block) => block is! UnsupportedContent).toList();
  return [
    ...?cellsFromSides(known(front), known(back)),
    for (final block in [...front, ...back])
      if (block case final UnsupportedContent kept) UnknownCell(kept),
  ];
}

/// The 칸 [card] is drawn from.
List<Cell> drawnCellsOf(Card card) =>
    card.cells ?? cellsToDraw(card.front, card.back);

/// The rows of a table a card list's row shows.
const _listedRows = 3;

/// One block of a card drawn whole, [added] when the reveal added it.
typedef CardPart = ({Content block, bool added});

/// What [cells] show in order: each 칸's part before the reveal, followed
/// when [revealed] by the part the reveal adds.
List<CardPart> partsOf(List<Cell> cells, {required bool revealed}) => [
  for (final cell in cells) ...[
    for (final block in sidesOf([cell]).front) (block: block, added: false),
    if (revealed)
      for (final block in sidesOf([cell]).back) (block: block, added: true),
  ],
];

/// A whole card's blocks in order: a text block as its title, a
/// cloze as its sentence, a table as its table, an image as its photo and a
/// sound as its play control (ADR 0112),
/// with each blank empty, or each box hidden, or filled or revealed in place
/// when [revealed] (ADR 0068, ADR 0109), a table's span inside its cell's
/// text (ADR 0110). An empty blank keeps its answer's width, so filling it
/// moves nothing.
///
/// A cloze is in [style], centred, scaled down as far as [minFontSize] until
/// its widest word fits [width]. A table is in the body size, [width] wide.
/// Given [height] too, the whole front is scaled down to fit it. Its text
/// blocks are aligned by [textAlign]. It reads as [spokenContent] says, each
/// empty blank as "빈칸".
///
/// [WholeCardView.cells] draws a card's 칸 so: each 칸's part before the
/// reveal and, when [revealed], the part the reveal adds under it at the
/// back's size in `ink2` (ADR 0137).
///
/// [WholeCardView.studied] draws them as study's cards and the card editor's
/// preview do: as [WholeCardView.cells], but each empty blank, a table's
/// hidden cell included, a box of [AppColors.hiddenBox] [blankEms] wide at its
/// line's height, whatever its answer, and as much larger as its hint needs, a
/// filled one its answer on [AppColors.hidden], and each photo's box so, its
/// answer on it once revealed (ADR 0370).
///
/// [WholeCardView.listed] draws them as a note's card list does: every 칸
/// revealed, and what study hides until the reveal marked, each blank in bold
/// on [AppColors.hidden], each added part in a [HiddenBox], each photo's box
/// filled, a part cut at [listedLines] lines, a cloze's near its first blank,
/// and a table at its first three rows. A photo's answers stand beside it.
class WholeCardView extends StatelessWidget {
  const WholeCardView(
    this.blocks, {
    super.key,
    required this.revealed,
    required this.style,
    this.minFontSize,
    this.width,
    this.height,
    this.textAlign = TextAlign.center,
  }) : cells = null,
       _look = _Look.card;

  const WholeCardView.cells(
    List<Cell> this.cells, {
    super.key,
    required this.revealed,
    required this.style,
    this.minFontSize,
    this.width,
    this.height,
    this.textAlign = TextAlign.center,
  }) : blocks = const [],
       _look = _Look.card;

  const WholeCardView.studied(
    List<Cell> this.cells, {
    super.key,
    required this.revealed,
    required this.style,
    this.minFontSize,
    this.width,
    this.height,
    this.textAlign = TextAlign.center,
  }) : blocks = const [],
       _look = _Look.studied;

  const WholeCardView.listed(
    List<Cell> this.cells, {
    super.key,
    required this.style,
  }) : blocks = const [],
       revealed = true,
       _look = _Look.listed,
       minFontSize = null,
       width = null,
       height = null,
       textAlign = TextAlign.start;

  final List<Content> blocks;
  final List<Cell>? cells;
  final bool revealed;
  final TextStyle style;
  final double? minFontSize;
  final double? width;
  final double? height;
  final TextAlign textAlign;

  final _Look _look;

  /// Whether it is drawn as a card list's row draws it.
  bool get listed => _look == _Look.listed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final parts = switch (cells) {
      final cells? => partsOf(cells, revealed: revealed),
      null => <CardPart>[
        for (final block in blocks) (block: block, added: false),
      ],
    };
    Widget column = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: listed ? AppSpace.s8 : AppSpace.s12,
      children: [
        for (final (:block, :added) in parts)
          switch (block) {
            final TextContent text when listed => _listedText(
              context,
              textSpan(text, wrap: keepWords),
              added: added,
            ),
            SensesContent() when listed => _listedText(
              context,
              sensesSpan(block, wrap: keepWords),
              added: added,
            ),
            ImageContent() when listed => _listedImage(context, block),
            final TextContent text when text.markup => Text.rich(
              textSpan(text, wrap: keepWords),
              textAlign: textAlign,
              style: added ? _addedStyle(context) : _titleStyle,
            ),
            TextContent(:final text) => Text(
              text,
              textAlign: textAlign,
              style: added ? _addedStyle(context) : _titleStyle,
            ),
            ClozeContent() => _cloze(context, block),
            TableContent() => _table(context, block),
            SensesContent() => Text.rich(
              sensesSpan(block),
              textAlign: textAlign,
              style: added ? _addedStyle(context) : style,
            ),
            // Inside [width] and [height] itself, so the photo alone is
            // not scaled down with the face and its boxes' chrome stays
            // its size.
            ImageContent() when _look == _Look.studied => _studiedImage(
              context,
              block,
            ),
            ImageContent() => ImageBlockView(
              block,
              revealed: revealed,
              width: this.width,
              maxHeight: height,
            ),
            AudioContent() => Center(child: AudioBlockView(block)),
            UnsupportedContent(:final type) => Text(
              l10n.unsupportedContent(type),
              textAlign: TextAlign.center,
              style: AppType.secondary.copyWith(fontStyle: FontStyle.italic),
            ),
          },
      ],
    );
    // What study hides, shown, on a mark rounded on every line it takes.
    if (_look != _Look.card) {
      column = MarkedText(color: AppColors.of(context).hidden, child: column);
    }
    final width = this.width;
    return Semantics(
      container: true,
      label: spokenContent(l10n, [
        for (final part in parts) part.block,
      ], revealed: revealed),
      excludeSemantics: true,
      child: width == null
          ? column
          : height == null
          ? SizedBox(width: width, child: column)
          : FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(width: width, child: column),
            ),
    );
  }

  /// A text block's style: the headline on a card, or, in a style smaller
  /// than it such as a list row's, that style in bold, so a row keeps its
  /// screen's sizes (#454).
  TextStyle get _titleStyle => _inRow
      ? style.copyWith(fontWeight: FontWeight.w700)
      : AppType.wholeFront.copyWith(color: style.color);

  /// A part the reveal added: the back's size in `ink2` on a card, in a card
  /// list's row [AppType.secondary] in `ink2`, or, in another style such as a
  /// row's, that style at regular weight in `ink2`.
  TextStyle _addedStyle(BuildContext context) {
    final colors = AppColors.of(context);
    if (listed) return AppType.body.copyWith(color: colors.ink);
    final ink2 = colors.ink2;
    return _inRow
        ? style.copyWith(color: ink2, fontWeight: FontWeight.w400)
        : AppType.wholeAdded.copyWith(color: ink2);
  }

  /// A part in a card list's row: a shown one in the title's style cut at two
  /// lines, an [added] one in a [HiddenBox] cut the same.
  Widget _listedText(
    BuildContext context,
    InlineSpan span, {
    required bool added,
  }) => added
      ? HiddenBox(
          child: Text.rich(
            span,
            maxLines: listedLines,
            overflow: TextOverflow.ellipsis,
            style: _addedStyle(context),
          ),
        )
      : Text.rich(
          span,
          maxLines: listedLines,
          overflow: TextOverflow.ellipsis,
          style: _titleStyle,
        );

  /// A photo in a card list's row: the photo [AppSize.listedPhoto] high, or
  /// less where its column is narrower than that at its aspect ratio, each
  /// box filled over what it hides, and the boxes' answers beside it, or
  /// under it where the text size leaves no room beside (ADR 0370).
  Widget _listedImage(BuildContext context, ImageContent image) {
    final colors = AppColors.of(context);
    final answers = [
      for (final box in image.boxes)
        if (box.answer case final answer? when answer.trim().isNotEmpty)
          keepWords(answer),
    ];
    final photo = LayoutBuilder(
      builder: (context, constraints) {
        final size = imageFrame(
          image,
          Size(constraints.maxWidth, AppSize.listedPhoto),
        );
        return Align(
          alignment: AlignmentDirectional.centerStart,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppSpace.s8),
            child: SizedBox.fromSize(
              size: size,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: ImagePhoto(
                      image,
                      decodeWidth: min(
                        (size.width * MediaQuery.devicePixelRatioOf(context))
                            .ceil(),
                        image.width,
                      ),
                    ),
                  ),
                  for (final box in image.boxes)
                    Positioned.fromRect(
                      key: ValueKey(('listed box', box.id)),
                      rect: box.rectIn(size),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.hiddenBox,
                          borderRadius: BorderRadius.circular(AppSpace.s4),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
    if (answers.isEmpty) return photo;
    final text = Text(
      answers.join(', '),
      maxLines: listedLines,
      overflow: TextOverflow.ellipsis,
      style: _addedStyle(context),
    );
    return LayoutBuilder(
      builder: (context, constraints) =>
          cardLayoutOf(
            context,
            constraints.maxWidth + 2 * AppSpace.s16,
          ).sideBySide
          ? SideBySide(front: photo, back: text, line: colors.line)
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpace.s8,
              children: [photo, text],
            ),
    );
  }

  /// Whether [style] is smaller than a card's, as a list row's is.
  bool get _inRow => (style.fontSize ?? 0) < (AppType.headline.fontSize ?? 0);

  /// Whether an empty blank is drawn as a box [blankEms] wide.
  bool get _boxed => _look == _Look.studied && !revealed;

  Widget _cloze(BuildContext context, ClozeContent cloze) {
    InlineSpan? firstBlank;
    final span = markupSpan(
      markupEngine.parse(cloze.text),
      wrap: keepWords,
      // A box keeps to the word or punctuation it touches (#635).
      joined: _boxed,
      cloze: (run) {
        final blank = _blank(context, answerText(run), style, hint: run.hint);
        firstBlank ??= blank;
        return blank;
      },
    );
    final width = this.width;
    final minFontSize = this.minFontSize;
    if (listed) {
      return LayoutBuilder(
        builder: (context, constraints) => Text.rich(
          nearBlank(
            span,
            firstBlank,
            style: DefaultTextStyle.of(context).style.merge(style),
            width: constraints.maxWidth,
            textScaler: MediaQuery.textScalerOf(context),
            textDirection: Directionality.of(context),
          ),
          style: style,
          textAlign: textAlign,
          maxLines: listedLines,
          overflow: TextOverflow.ellipsis,
        ),
      );
    }
    if (width == null || minFontSize == null) {
      return Text.rich(span, style: style, textAlign: textAlign);
    }
    return CardText(
      _boxed ? boxedText(cloze) : cloze.filled,
      span: span,
      style: style,
      minFontSize: minFontSize,
      width: width,
      textAlign: textAlign,
    );
  }

  Widget _table(BuildContext context, TableContent table) {
    final colors = AppColors.of(context);
    final cell = AppType.body.copyWith(color: style.color);
    final header = cell.copyWith(fontWeight: FontWeight.w700);
    // A card list's first column starts where the rows' text does.
    Widget padded(Widget child, {required int column}) => Padding(
      padding: EdgeInsets.fromLTRB(
        listed && column == 0 ? 0 : AppSpace.s8,
        AppSpace.s4,
        AppSpace.s8,
        AppSpace.s4,
      ),
      child: child,
    );
    // A card list's cells start at their left, as a grid reads; a card's
    // stay centred.
    final cellAlign = listed ? TextAlign.start : TextAlign.center;
    // A card list's row shows a table's first rows and how many it leaves.
    final shown = listed ? table.rows.take(_listedRows).length : null;
    // A card list's table is split by lines between its rows alone.
    final grid = Table(
      border: listed
          ? TableBorder(horizontalInside: BorderSide(color: colors.hairline))
          : TableBorder.all(color: colors.outline),
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        TableRow(
          decoration: listed ? null : BoxDecoration(color: colors.ground),
          children: [
            for (final (column, text) in table.columns.indexed)
              padded(
                column: column,
                Text(text, style: header, textAlign: cellAlign),
              ),
          ],
        ),
        for (final (row, cells)
            in table.rows.take(shown ?? table.rows.length).indexed)
          TableRow(
            children: [
              for (final (column, _) in cells.indexed)
                padded(
                  column: column,
                  Text.rich(
                    TextSpan(
                      children: [
                        for (final run in table.cellRuns(row, column))
                          run.blank
                              ? _blank(
                                  context,
                                  run.text,
                                  column == 0 && !listed ? header : cell,
                                  strong: false,
                                )
                              : TextSpan(text: run.text),
                      ],
                    ),
                    // Each row starts with its header; a card list's row is
                    // plain under its head.
                    style: column == 0 && !listed ? header : cell,
                    textAlign: cellAlign,
                  ),
                ),
            ],
          ),
      ],
    );
    final left = table.rows.length - (shown ?? table.rows.length);
    if (left == 0) return grid;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpace.s4,
      children: [
        grid,
        Text(
          AppLocalizations.of(context).moreRows(left),
          style: AppType.caption.copyWith(color: colors.ink2),
        ),
      ],
    );
  }

  /// A blank of [answer] in [style]: an empty gap of the answer's width over
  /// a muted underline, so hidden content shows as nothing (#454), or filled
  /// on the brand tint; in a card list's row, filled on
  /// [AppColors.hidden], in bold where [strong]; on study's cards, a box of [AppColors.hiddenBox]
  /// [blankEms] wide at the line's height, larger where its hint, never under
  /// the caption size, needs it, or filled on [AppColors.hidden].
  InlineSpan _blank(
    BuildContext context,
    String answer,
    TextStyle style, {
    String? hint,
    bool strong = true,
  }) {
    final colors = AppColors.of(context);
    if (_boxed) {
      // A widget in a text is scaled with the text around it, so its sizes
      // are given unscaled.
      final em = style.fontSize ?? AppType.body.fontSize!;
      return WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: MediaQuery.withNoTextScaling(
          child: ConstrainedBox(
            key: const Key('emptyBlank'),
            constraints: BoxConstraints(
              minWidth: em * blankEms,
              minHeight: em * (style.height ?? 1) - AppSpace.s4,
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.hiddenBox,
                borderRadius: BorderRadius.circular(AppSpace.s8),
              ),
              child: hint == null
                  ? null
                  : Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpace.s4,
                      ),
                      child: Center(
                        widthFactor: 1,
                        heightFactor: 1,
                        child: Text(
                          keepWords(hint),
                          textAlign: TextAlign.center,
                          style: AppType.caption.copyWith(color: colors.ink),
                        ),
                      ),
                    ),
            ),
          ),
        ),
      );
    }
    if (hint != null && !revealed && _look == _Look.card) {
      return TextSpan(
        text: ' ${keepWords(hint)} ',
        style: TextStyle(
          color: colors.muted,
          decoration: TextDecoration.underline,
          decorationColor: colors.muted,
        ),
      );
    }
    return TextSpan(
      text: ' ${keepWords(answer)} ',
      style: _look != _Look.card
          ? TextStyle(
              backgroundColor: markOf(colors.hidden),
              fontWeight: listed && strong ? FontWeight.w700 : null,
            )
          : revealed
          ? TextStyle(backgroundColor: colors.brandTint)
          : TextStyle(
              color: colors.muted.withValues(alpha: 0),
              decoration: TextDecoration.underline,
              decorationColor: colors.muted,
            ),
    );
  }

  /// A photo on study's cards: drawn whole as [ImageBlockView] draws it,
  /// each box filled over what it hides, and once [revealed] its answer on
  /// [AppColors.hidden].
  Widget _studiedImage(BuildContext context, ImageContent image) {
    final colors = AppColors.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = imageFrame(
          image,
          Size(
            width ??
                (constraints.hasBoundedWidth
                    ? constraints.maxWidth
                    : image.width.toDouble()),
            height ?? constraints.maxHeight,
          ),
        );
        return Center(
          child: SizedBox.fromSize(
            size: size,
            child: Stack(
              children: [
                Positioned.fill(child: ImagePhoto(image)),
                for (final box in image.boxes)
                  Positioned.fromRect(
                    key: ValueKey(('studied box', box.id)),
                    rect: box.rectIn(size),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color:
                            revealed && (box.answer?.trim().isNotEmpty ?? false)
                            ? colors.hidden
                            : colors.hiddenBox,
                        borderRadius: BorderRadius.circular(AppSpace.s4),
                      ),
                      child: switch (box.answer) {
                        final answer?
                            when revealed && answer.trim().isNotEmpty =>
                          Padding(
                            padding: const EdgeInsets.all(AppSpace.s4),
                            child: Center(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  answer,
                                  style: AppType.caption.copyWith(
                                    color: colors.ink,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        _ => null,
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// How a whole card is drawn: as the card editor draws a card,
/// [WholeCardView.cells]; as study's cards, [WholeCardView.studied]; or as a
/// card list's row, [WholeCardView.listed].
enum _Look { card, studied, listed }

/// How wide an empty blank's box is on study's cards, in ems of its text,
/// whatever its answer's length (#635).
const blankEms = 2;

/// An empty blank's box as measured: ideographic spaces, each an em wide,
/// joined so no line breaks inside it, [blankEms] of them, or as many as hold
/// its [hint] at the smallest size a card's text takes.
String _boxMeasure(String? hint) =>
    List.filled(max(blankEms, _hintEms(hint)), '\u3000').join('\u2060');

int _hintEms(String? hint) {
  if (hint == null) return 0;
  final painter = TextPainter(
    text: TextSpan(text: hint, style: AppType.caption),
    textDirection: TextDirection.ltr,
  )..layout();
  final width = painter.width + AppSpace.s4 * 2;
  painter.dispose();
  return (width / AppType.cardBody.fontSize!).ceil();
}

/// How long a card of [cells] reads before the reveal, in characters: what
/// each 칸 shows, each empty blank counted as [blankEms], its box's width
/// (#635).
int faceLength(List<Cell> cells) => [
  for (final (:block, added: _) in partsOf(cells, revealed: false))
    switch (block) {
      TextContent(:final plain) => plain.length,
      SensesContent(:final lines) => lines.length,
      ClozeContent(:final text) => markupPlain(
        markupEngine.parse(text),
        cloze: (_) => List.filled(blankEms, 'x').join(),
      ).length,
      TableContent() => [
        for (final (row, cells) in block.rows.indexed)
          for (final (column, _) in cells.indexed)
            for (final run in block.cellRuns(row, column))
              run.blank ? blankEms : run.text.length,
        for (final column in block.columns) column.length,
      ].fold(0, (sum, length) => sum + length),
      ImageContent() || AudioContent() || UnsupportedContent() => 0,
    },
].fold(0, (sum, length) => sum + length);

/// [cloze]'s text with each blank a box, as study's cards measure it.
String boxedText(ClozeContent cloze) => markupPlain(
  markupEngine.parse(cloze.text),
  joined: true,
  cloze: (run) => _boxMeasure(run.hint),
);

/// A whole card's 칸 as the current card and the card preview draw them: in
/// the largest of [cardSteps] from [style] at which its text fits a box
/// [width] wide and [height] high, past the last of which the face scrolls
/// ([CardScroll], ADR 0123), centred up to [centredLines] (ADR 0339).
class SteppedWholeCardView extends StatelessWidget {
  const SteppedWholeCardView(
    this.cells, {
    super.key,
    required this.revealed,
    required this.style,
    required this.width,
    required this.height,
  });

  final List<Cell> cells;
  final bool revealed;
  final TextStyle style;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    // The face's text, each empty blank as wide as its box and each filled
    // one as its answer.
    final l10n = AppLocalizations.of(context);
    final plain = [
      for (final (:block, added: _) in partsOf(cells, revealed: revealed))
        switch (block) {
          ClozeContent() when !revealed => boxedText(block),
          _ => describeContent(l10n, [block]),
        },
    ].join(' ');
    final (style: stepped, :align) = steppedStyle(
      TextSpan(text: keepWords(plain)),
      plain,
      steps: cardSteps(style),
      width: width,
      height: height,
      textScaler: MediaQuery.textScalerOf(context),
      textDirection: Directionality.of(context),
    );
    return WholeCardView.studied(
      cells,
      revealed: revealed,
      style: stepped,
      minFontSize: stepped.fontSize,
      width: width,
      textAlign: align,
    );
  }
}
