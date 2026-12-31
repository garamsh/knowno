import 'dart:math';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../design/theme.dart';

/// The text style of a span [MarkedText] draws a mark behind: a fill of
/// [color] that paints nothing itself.
Color markOf(Color color) => color.withValues(alpha: 0);

/// [child], with a rounded fill of [color] behind each span under it whose
/// background is [markOf] that colour, one on each line it takes. The fill is
/// as wide as the span without the spaces around it and the same [AppSpace.s4]
/// more at either side, and it moves no text.
class MarkedText extends SingleChildRenderObjectWidget {
  const MarkedText({
    super.key,
    required this.color,
    required Widget super.child,
  });

  final Color color;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMarkedText(color);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderObject renderObject,
  ) => (renderObject as _RenderMarkedText).color = color;
}

class _RenderMarkedText extends RenderProxyBox {
  _RenderMarkedText(this._color);

  /// The corners of a fill, and how far it stands above and below its glyphs.
  static const _radius = Radius.circular(6);
  static const _overhang = 2.0;
  static final _word = RegExp(r'\S+');

  Color _color;
  set color(Color value) {
    if (value == _color) return;
    _color = value;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final paint = Paint()..color = _color;
    void visit(RenderObject object) {
      if (object is RenderParagraph) {
        final transform = object.getTransformTo(this);
        for (final line in _marks(object)) {
          final rect = MatrixUtils.transformRect(transform, line).shift(offset);
          context.canvas.drawRRect(
            RRect.fromRectAndRadius(rect, _radius),
            paint,
          );
        }
      }
      object.visitChildren(visit);
    }

    if (child case final child?) visit(child);
    super.paint(context, offset);
  }

  /// The fills of [paragraph], in its own coordinates.
  Iterable<Rect> _marks(RenderParagraph paragraph) sync* {
    final mark = markOf(_color);
    var at = 0;
    // The words of each marked span, so a space a line breaks at is left out.
    final spans = <List<TextSelection>>[];
    paragraph.text.visitChildren((span) {
      if (span is! TextSpan) {
        at += 1;
        return true;
      }
      final text = span.text ?? '';
      if (span.style?.backgroundColor == mark) {
        spans.add([
          for (final word in _word.allMatches(text))
            TextSelection(
              baseOffset: at + word.start,
              extentOffset: at + word.end,
            ),
        ]);
      }
      at += text.length;
      return true;
    });
    for (final words in spans) {
      // A line comes as a box for each of its runs of glyphs.
      final lines = <Rect>[];
      for (final word in words) {
        for (final box in paragraph.getBoxesForSelection(word)) {
          final rect = box.toRect();
          if (lines.isNotEmpty && rect.center.dy < lines.last.bottom) {
            lines.last = lines.last.expandToInclude(rect);
          } else {
            lines.add(rect);
          }
        }
      }
      for (final line in lines) {
        if (line.width <= 0) continue;
        yield Rect.fromLTRB(
          line.left - AppSpace.s4,
          max(0, line.top - _overhang),
          line.right + AppSpace.s4,
          line.bottom + _overhang,
        );
      }
    }
  }
}
