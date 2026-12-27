import 'package:flutter/painting.dart';

/// The most lines a shown part takes in a card list's row.
const listedLines = 2;

/// How many words before its first blank a listed cloze keeps where that
/// blank would not show, most first, as the web's `leads`.
const listedLeads = [8, 4, 2, 0];

/// [span], a cloze in a card list's row [width] wide, as it is where its
/// first [blank] ends within [listedLines]; else after "…" from the most
/// words of [listedLeads] before that blank, on its own line, at which the
/// blank shows, and from the blank itself when none does.
InlineSpan nearBlank(
  InlineSpan span,
  InlineSpan? blank, {
  required TextStyle style,
  required double width,
  required TextScaler textScaler,
  required TextDirection textDirection,
}) {
  final (:before, :after) = _splitAt(span, blank);
  if (after.isEmpty) return span;
  final answer = after.first.toPlainText().trimRight().length;
  bool shows(InlineSpan drawn, int start) {
    final painter = TextPainter(
      text: TextSpan(style: style, children: [drawn]),
      textScaler: textScaler,
      textDirection: textDirection,
    )..layout(maxWidth: width);
    final lines = painter.computeLineMetrics();
    final end = painter
        .getBoxesForSelection(
          TextSelection(baseOffset: start, extentOffset: start + answer),
        )
        .last;
    painter.dispose();
    if (lines.length <= listedLines) return true;
    final last = lines[listedLines - 1];
    final foot = last.baseline + last.descent;
    if (end.bottom > foot + 1) return false;
    // The last line shown ends in "…", which covers what is under it.
    final ellipsis = textScaler.scale(style.fontSize ?? 0);
    return end.bottom <= foot - last.height / 2 ||
        end.right + ellipsis <= width;
  }

  final text = [for (final leaf in before) leaf.text ?? ''].join();
  if (shows(span, text.length)) return span;
  final line = text.lastIndexOf('\n') + 1;
  final words = RegExp(r'\S+').allMatches(text.substring(line)).toList();
  late InlineSpan drawn;
  for (final lead in listedLeads) {
    final from = lead == 0 || words.isEmpty
        ? text.length
        : line + words[words.length < lead ? 0 : words.length - lead].start;
    drawn = TextSpan(
      children: [
        const TextSpan(text: '…'),
        ..._from(before, from),
        ...after,
      ],
    );
    if (shows(drawn, 1 + text.length - from)) break;
  }
  return drawn;
}

/// The text leaves of [span] in order, each in its own style over those
/// around it, parted before [blank]: none after where it is not found.
({List<TextSpan> before, List<TextSpan> after}) _splitAt(
  InlineSpan span,
  InlineSpan? blank,
) {
  final before = <TextSpan>[];
  final after = <TextSpan>[];
  var found = false;
  void collect(InlineSpan at, TextStyle? around) {
    if (at is! TextSpan) return;
    found |= identical(at, blank);
    final style = around?.merge(at.style) ?? at.style;
    if (at.text case final text?) {
      (found ? after : before).add(TextSpan(text: text, style: style));
    }
    for (final child in at.children ?? const <InlineSpan>[]) {
      collect(child, style);
    }
  }

  collect(span, null);
  return (before: before, after: after);
}

/// [leaves] with their first [count] characters left out.
List<TextSpan> _from(List<TextSpan> leaves, int count) {
  final kept = <TextSpan>[];
  var left = count;
  for (final leaf in leaves) {
    final text = leaf.text ?? '';
    if (text.length > left) {
      kept.add(TextSpan(text: text.substring(left), style: leaf.style));
      left = 0;
    } else {
      left -= text.length;
    }
  }
  return kept;
}
