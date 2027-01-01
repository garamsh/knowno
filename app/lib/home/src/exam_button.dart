import 'package:flutter/material.dart';

import '../../design/home_grass.dart';
import '../../design/theme.dart';
import '../../design/word_break.dart';

/// The button that opens exam mode, on the sheet of the daily study time:
/// [title] over [line], beside a calendar on 홈's meadow that shows [day], the
/// exam's, or a marked day while none is set. [badge] stands beside the title
/// for an account without 플러스.
class ExamButton extends StatelessWidget {
  const ExamButton({
    super.key,
    required this.title,
    required this.line,
    required this.onTap,
    this.badge,
    this.day,
    this.compact = false,
  });

  final String title;
  final String line;
  final VoidCallback onTap;
  final String? badge;
  final int? day;
  final bool compact;

  static const edge = 5.0;
  static const _art = 112.0;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final radius = BorderRadius.circular(AppRadius.row);
    // At a large text size the words take the drawing's room.
    final drawn = MediaQuery.textScalerOf(context).scale(1) < 1.6;
    final name = AppType.headline.copyWith(color: colors.ink, height: 26 / 20);
    final small = AppType.caption.copyWith(color: colors.ink2);
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Theme.of(context).brightness == Brightness.dark
                ? colors.edge
                : colors.lineOnTint,
            borderRadius: radius,
          ),
          child: Padding(
            padding: const EdgeInsets.only(bottom: edge),
            child: Material(
              color: colors.brandTint,
              borderRadius: radius,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                child: CustomPaint(
                  painter: drawn
                      ? _ExamScene(Theme.of(context).brightness, colors, day)
                      : null,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: compact ? 62 : 74),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        AppSpace.s16,
                        compact ? AppSpace.s8 : AppSpace.s12,
                        drawn ? _art : AppSpace.s16,
                        compact ? AppSpace.s8 : AppSpace.s12,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: AppSpace.s8,
                            runSpacing: AppSpace.s4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                keepWords(title),
                                semanticsLabel: title,
                                style: name,
                              ),
                              if (badge case final badge?)
                                DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: colors.surface,
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.badge,
                                    ),
                                  ),
                                  child: Padding(
                                    padding: AppSize.examBadge,
                                    child: Text(
                                      badge,
                                      style: AppType.caption.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: colors.accent,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          Text(
                            keepWords(line),
                            semanticsLabel: line,
                            style: small,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 홈's hill at the right with its plants, and the calendar that stands on it.
class _ExamScene extends CustomPainter {
  const _ExamScene(this.brightness, this.colors, this.day);

  final Brightness brightness;
  final AppColors colors;
  final int? day;

  @override
  void paint(Canvas canvas, Size size) {
    // Drawn from its right foot, smaller where the button is low or narrow.
    final scale = size.height < 72 || size.width < 300 ? .84 : 1.0;
    canvas
      ..save()
      ..translate(size.width, size.height)
      ..scale(scale);
    const w = 0.0, h = 0.0;
    void hill(Path path, GrassInk ink) =>
        canvas.drawPath(path, Paint()..color = ink.of(brightness));
    void plant(
      GrassPlant plant,
      double x,
      double y,
      double scale,
      GrassInk ink, [
      GrassInk? flower,
    ]) {
      canvas
        ..save()
        ..translate(w - x, h - y)
        ..scale(scale, scale.abs());
      paintPlant(canvas, plant, ink, flower, brightness);
      canvas.restore();
    }

    plant(GrassPlant.grassTall, 9, 19, .8, GrassInk.grass2);
    plant(GrassPlant.grassLow, 100, 14, .7, GrassInk.grass3);
    hill(
      Path()
        ..moveTo(w - 150, h)
        ..cubicTo(w - 112, h - 20, w - 66, h - 27, w, h - 20)
        ..lineTo(w, h)
        ..close(),
      GrassInk.meadow1,
    );
    _calendar(canvas, const Offset(w - 62, h - 12));
    hill(
      Path()
        ..moveTo(w - 128, h)
        ..cubicTo(w - 92, h - 13, w - 46, h - 14, w, h - 8)
        ..lineTo(w, h)
        ..close(),
      GrassInk.meadow2,
    );
    plant(GrassPlant.grassLow, 84, 10, .8, GrassInk.grass1);
    plant(GrassPlant.grassLow, 42, 11, -.7, GrassInk.grass2);
    plant(GrassPlant.flowerTulip, 25, 9, 1, GrassInk.grass1, GrassInk.flowerY);
    if (brightness == Brightness.dark) {
      // The crease's shade is the meadow's own here, so the stem is a leaf's.
      canvas.drawLine(
        const Offset(w - 25, h - 9),
        const Offset(w - 25, h - 20),
        Paint()
          ..color = GrassInk.grass2.of(brightness)
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.restore();
  }

  /// The calendar, [foot] the middle of its foot.
  void _calendar(Canvas canvas, Offset foot) {
    final art = AppExamArt.of(brightness);
    canvas
      ..save()
      ..translate(foot.dx, foot.dy)
      ..rotate(-.09);
    const box = Rect.fromLTRB(-24, -46, 24, 0);
    RRect round(Rect rect) =>
        RRect.fromRectAndRadius(rect, const Radius.circular(10));
    canvas
      ..drawRRect(
        round(box.shift(const Offset(0, 3.5))),
        Paint()..color = art.under,
      )
      ..drawRRect(round(box), Paint()..color = art.page)
      ..save()
      ..clipRRect(round(box))
      ..drawRect(
        const Rect.fromLTRB(-24, -46, 24, -32.5),
        Paint()..color = AppExamArt.cover,
      )
      ..restore();
    final ring = Paint()
      ..color = AppExamArt.ring
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    for (final x in [-11.0, 11.0]) {
      canvas.drawLine(Offset(x, -49), Offset(x, -42), ring);
    }
    final day = this.day;
    if (day != null) {
      final text = TextPainter(
        text: TextSpan(
          text: '$day',
          style: AppType.headline
              .apply(fontSizeFactor: 1.2)
              .copyWith(height: 1, color: AppExamArt.ink),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(canvas, Offset(-text.width / 2, -16.5 - text.height / 2));
    } else {
      final dot = Paint()..color = AppExamArt.blank;
      for (var row = 0; row < 2; row++) {
        for (var column = 0; column < 3; column++) {
          final at = Offset(-13 + column * 13.0, -23.5 + row * 13.0);
          if (row == 1 && column == 2) {
            canvas.drawCircle(at, 6.6, Paint()..color = AppExamArt.mark);
            canvas.drawPath(
              Path()
                ..moveTo(at.dx - 2.8, at.dy + .2)
                ..lineTo(at.dx - .7, at.dy + 2.3)
                ..lineTo(at.dx + 3, at.dy - 2),
              Paint()
                ..color = AppExamArt.tick
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1.9
                ..strokeCap = StrokeCap.round
                ..strokeJoin = StrokeJoin.round,
            );
          } else {
            canvas.drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromCenter(center: at, width: 8, height: 7),
                const Radius.circular(2.6),
              ),
              dot,
            );
          }
        }
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ExamScene old) =>
      brightness != old.brightness || day != old.day || colors != old.colors;
}
