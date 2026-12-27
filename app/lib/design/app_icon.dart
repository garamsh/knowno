import 'package:flutter/material.dart';

part 'app_icon_drawings.dart';

/// Whether [AppGlyph.reading] turns. A seam: the tests set it false, so a
/// screen that waits settles.
@visibleForTesting
bool iconsTurn = true;

/// The side of the square the icons are drawn on.
const _box = 24.0;

/// How long [AppGlyph.reading] takes to turn once.
const _turn = Duration(seconds: 1);

/// A shape of an icon, a line [width] wide or else filled, in [ink] or else
/// the colour of the text around it.
class _IconShape {
  _IconShape(this.path, {this.ink, this.width}) {
    path.fillType = PathFillType.evenOdd;
  }

  final Path path;
  final _IconInk? ink;
  final double? width;
}

/// Each icon's shapes, built at its first use and kept.
final _shapes = <(AppGlyph, bool), List<_IconShape>>{};

List<_IconShape> _shapesIn(AppGlyph glyph, {required bool oneColour}) =>
    _shapes[(glyph, oneColour)] ??=
        (oneColour ? _oneColourShapesOf(glyph) : null) ?? _shapesOf(glyph);

/// The icon [glyph], in its own colours, or in [color] alone. A tool icon,
/// which has no colours of its own, takes the [IconTheme]'s without one, and
/// every icon its size without [size].
///
/// Hidden from screen readers: the control it sits in carries the name.
/// [AppGlyph.reading] turns about its centre, and holds still under reduce
/// motion.
class AppIcon extends StatelessWidget {
  const AppIcon(this.glyph, {super.key, this.size, this.color});

  final AppGlyph glyph;
  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final side = size ?? theme.size ?? _box;
    final icon = CustomPaint(
      size: Size.square(side),
      painter: _IconPainter(
        glyph: glyph,
        brightness: Theme.of(context).brightness,
        text: color ?? theme.color ?? DefaultTextStyle.of(context).style.color!,
        oneColour: color != null,
        opacity: theme.opacity ?? 1,
      ),
    );
    return SizedBox.square(
      dimension: side,
      child: Center(
        child:
            glyph == AppGlyph.reading &&
                iconsTurn &&
                !MediaQuery.disableAnimationsOf(context)
            ? _Turning(child: icon)
            : icon,
      ),
    );
  }
}

class _Turning extends StatefulWidget {
  const _Turning({required this.child});

  final Widget child;

  @override
  State<_Turning> createState() => _TurningState();
}

class _TurningState extends State<_Turning>
    with SingleTickerProviderStateMixin {
  late final _turns = AnimationController(vsync: this, duration: _turn)
    ..repeat();

  @override
  void dispose() {
    _turns.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: RotationTransition(turns: _turns, child: widget.child),
  );
}

class _IconPainter extends CustomPainter {
  const _IconPainter({
    required this.glyph,
    required this.brightness,
    required this.text,
    required this.oneColour,
    required this.opacity,
  });

  final AppGlyph glyph;
  final Brightness brightness;
  final Color text;
  final bool oneColour;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    final shapes = _shapesIn(glyph, oneColour: oneColour);
    final own = !oneColour && shapes.any((shape) => shape.ink != null);
    // Shapes overlap, so what is see-through is the whole drawing.
    final alpha = opacity * (own ? 1 : text.a);
    final layered = alpha < 1 && shapes.length > 1;
    if (layered) {
      canvas.saveLayer(
        Offset.zero & size,
        Paint()..color = text.withValues(alpha: alpha),
      );
    }
    canvas.scale(size.width / _box);
    for (final shape in shapes) {
      final ink = switch ((oneColour ? null : shape.ink, brightness)) {
        (null, _) => text,
        (final ink?, Brightness.light) => ink.light,
        (final ink?, Brightness.dark) => ink.dark,
      };
      final paint = Paint()..color = ink.withValues(alpha: layered ? 1 : alpha);
      if (shape.width case final width?) {
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round;
      }
      canvas.drawPath(shape.path, paint);
    }
    if (layered) canvas.restore();
  }

  @override
  bool shouldRepaint(_IconPainter old) =>
      glyph != old.glyph ||
      brightness != old.brightness ||
      text != old.text ||
      oneColour != old.oneColour ||
      opacity != old.opacity;
}
