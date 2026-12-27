import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../design/theme.dart';
import 'cover.dart';

part 'cover_drawings.dart';

/// The side of the square the covers are drawn on.
const _box = 240.0;

/// How long the paint takes to spread.
const _spread = Duration(milliseconds: 500);

/// A shape of a drawing, a line [width] wide or else filled, in its colour
/// [unpainted] and [painted].
class _Shape {
  const _Shape(this.path, this.unpainted, this.painted, {this.width});

  final Path path;
  final _Ink unpainted;
  final _Ink painted;
  final double? width;
}

/// A cover's [shapes], back to front on its [ground], and its [lines]: how far
/// the cut moves to leave each twentieth of their area painted, from none to
/// all.
class _CoverDrawing {
  const _CoverDrawing({
    required this.ground,
    required this.lines,
    required this.shapes,
  });

  final _Ink ground;
  final List<double> lines;
  final List<_Shape> shapes;

  /// How far the cut moves to leave [share] of the area painted.
  double lineAt(double share) {
    final at = share.clamp(0.0, 1.0) * (lines.length - 1);
    final step = at.floor();
    if (step == lines.length - 1) return lines.last;
    return lines[step] + (lines[step + 1] - lines[step]) * (at - step);
  }

  /// Every shape on the ground, [painted] or not, as [brightness] colours it.
  ui.Picture record(Brightness brightness, {required bool painted}) {
    Color colour(_Ink ink) => switch (brightness) {
      Brightness.light => ink.light,
      Brightness.dark => ink.dark,
    };
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..drawRect(
        const Rect.fromLTWH(0, 0, _box, _box),
        Paint()..color = colour(ground),
      );
    for (final shape in shapes) {
      final paint = Paint()
        ..color = colour(painted ? shape.painted : shape.unpainted);
      if (shape.width case final width?) {
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round;
      }
      canvas.drawPath(shape.path, paint);
    }
    return recorder.endRecording();
  }
}

/// Each cover's drawing and pictures, built at its first use and kept: every
/// row draws the same ones.
final _drawings = <Cover, _CoverDrawing>{};
final _pictures = <(Cover, Brightness, bool), ui.Picture>{};

_CoverDrawing _drawing(Cover cover) => _drawings[cover] ??= _drawingOf(cover);

ui.Picture _picture(
  Cover cover,
  Brightness brightness, {
  required bool painted,
}) =>
    _pictures[(cover, brightness, painted)] ??= _drawing(cover)
        .record(brightness, painted: painted);

/// A note's cover, [size] across, with [painted] of its drawing's area painted
/// from the left, 0 to 1 (ADR 0325). Decorative: the words beside it say how
/// far the note has come.
///
/// Given [from], less than [painted], the paint spreads once from there to
/// [painted], at once under reduce motion; every other change is at once.
class CoverTile extends StatefulWidget {
  const CoverTile({
    super.key,
    required this.cover,
    required this.painted,
    required this.size,
    this.from,
  });

  final Cover cover;
  final double painted;
  final double size;
  final double? from;

  @override
  State<CoverTile> createState() => _CoverTileState();
}

class _CoverTileState extends State<CoverTile>
    with SingleTickerProviderStateMixin {
  /// Made for a cover that spreads: the others hold still.
  AnimationController? _spreading;
  var _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _start();
  }

  @override
  void didUpdateWidget(CoverTile old) {
    super.didUpdateWidget(old);
    if (widget.from != old.from) {
      _start();
    } else if (widget.painted != old.painted) {
      _spreading?.value = 1;
    }
  }

  void _start() {
    final from = widget.from;
    if (from == null ||
        from >= widget.painted ||
        MediaQuery.disableAnimationsOf(context)) {
      _spreading?.value = 1;
      return;
    }
    (_spreading ??= AnimationController(
      vsync: this,
      duration: _spread,
    )).forward(from: 0);
  }

  @override
  void dispose() {
    _spreading?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.cover),
        child: CustomPaint(
          size: Size.square(widget.size),
          painter: _CoverPainter(
            cover: widget.cover,
            brightness: Theme.of(context).brightness,
            painted: widget.painted,
            from: widget.from ?? widget.painted,
            spreading: _spreading,
          ),
        ),
      ),
    ),
  );
}

class _CoverPainter extends CustomPainter {
  _CoverPainter({
    required this.cover,
    required this.brightness,
    required this.painted,
    required this.from,
    required this.spreading,
  }) : super(repaint: spreading);

  final Cover cover;
  final Brightness brightness;
  final double painted;
  final double from;
  final Animation<double>? spreading;

  @override
  void paint(Canvas canvas, Size size) {
    final t = Curves.easeOut.transform(spreading?.value ?? 1);
    final share = from + (painted - from) * t;
    canvas.scale(size.width / _box);
    if (share < 1) {
      canvas.drawPicture(_picture(cover, brightness, painted: false));
    }
    if (share <= 0) return;
    if (share < 1) canvas.clipPath(_leftOf(_drawing(cover).lineAt(share)));
    canvas.drawPicture(_picture(cover, brightness, painted: true));
  }

  /// What lies left of the cut moved [by] sideways.
  Path _leftOf(double by) {
    final path = Path()..moveTo(-_box, 0);
    for (final (step, x) in _cut.indexed) {
      path.lineTo(x + by, _box * step / (_cut.length - 1));
    }
    return path
      ..lineTo(-_box, _box)
      ..close();
  }

  @override
  bool shouldRepaint(_CoverPainter old) =>
      cover != old.cover ||
      brightness != old.brightness ||
      painted != old.painted ||
      from != old.from ||
      spreading != old.spreading;
}
