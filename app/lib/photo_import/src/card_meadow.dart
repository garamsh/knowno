import 'package:flutter/material.dart';

import '../../design/home_grass.dart';
import '../../design/mascot.dart';
import '../../design/theme.dart';

/// A plant of [CardMeadow]: where its root stands and how large it is drawn.
typedef _Planted = ({
  GrassPlant plant,
  double x,
  double y,
  double scaleX,
  double scaleY,
  GrassInk ink,
  GrassInk? flower,
});

/// The width the meadow was drawn at, which a narrower card cuts at its sides,
/// and how far its crest is under its top.
const _meadowWidth = 334.0;
const _meadowCrest = 22.0;

const List<_Planted> _onRidge = [
  (
    plant: GrassPlant.grassLow,
    x: 12,
    y: 43,
    scaleX: 1,
    scaleY: 0.96,
    ink: GrassInk.grass1,
    flower: null,
  ),
  (
    plant: GrassPlant.mound,
    x: 30,
    y: 38.8,
    scaleX: 1.2,
    scaleY: 1.05,
    ink: GrassInk.grass3,
    flower: null,
  ),
  (
    plant: GrassPlant.grassTall,
    x: 50,
    y: 34.8,
    scaleX: 0.85,
    scaleY: 0.9,
    ink: GrassInk.grass2,
    flower: null,
  ),
  (
    plant: GrassPlant.grassLow,
    x: 70,
    y: 31.4,
    scaleX: -0.8,
    scaleY: 0.7,
    ink: GrassInk.grass1,
    flower: null,
  ),
  (
    plant: GrassPlant.grassLow,
    x: 96,
    y: 28,
    scaleX: 0.7,
    scaleY: 0.6,
    ink: GrassInk.grass3,
    flower: null,
  ),
  (
    plant: GrassPlant.grassLow,
    x: 236,
    y: 27.8,
    scaleX: 0.75,
    scaleY: 0.65,
    ink: GrassInk.grass2,
    flower: null,
  ),
  (
    plant: GrassPlant.grassTall,
    x: 262,
    y: 31.1,
    scaleX: -0.8,
    scaleY: 0.95,
    ink: GrassInk.grass3,
    flower: null,
  ),
  (
    plant: GrassPlant.grassTall,
    x: 282,
    y: 34.4,
    scaleX: 1.1,
    scaleY: 1.15,
    ink: GrassInk.grass1,
    flower: null,
  ),
  (
    plant: GrassPlant.grassLow,
    x: 300,
    y: 38,
    scaleX: -0.7,
    scaleY: 0.7,
    ink: GrassInk.grass2,
    flower: null,
  ),
  (
    plant: GrassPlant.mound,
    x: 322,
    y: 43,
    scaleX: 1.1,
    scaleY: 0.95,
    ink: GrassInk.grass3,
    flower: null,
  ),
];

const List<_Planted> _onSlope = [
  (
    plant: GrassPlant.flowerTulip,
    x: 46,
    y: 64,
    scaleX: 1.05,
    scaleY: 1.05,
    ink: GrassInk.grass2,
    flower: GrassInk.flowerY,
  ),
  (
    plant: GrassPlant.grassLow,
    x: 60,
    y: 66,
    scaleX: 1,
    scaleY: 0.95,
    ink: GrassInk.grass1,
    flower: null,
  ),
  (
    plant: GrassPlant.grassLow,
    x: 98,
    y: 54,
    scaleX: 0.7,
    scaleY: 0.6,
    ink: GrassInk.grass2,
    flower: null,
  ),
  (
    plant: GrassPlant.grassLow,
    x: 244,
    y: 55,
    scaleX: -0.75,
    scaleY: 0.6,
    ink: GrassInk.grass2,
    flower: null,
  ),
  (
    plant: GrassPlant.flowerDaisy,
    x: 284,
    y: 64,
    scaleX: 1.05,
    scaleY: 1.05,
    ink: GrassInk.grass2,
    flower: GrassInk.flowerW,
  ),
  (
    plant: GrassPlant.grassLow,
    x: 270,
    y: 67,
    scaleX: 0.95,
    scaleY: 0.9,
    ink: GrassInk.grass1,
    flower: null,
  ),
];

const List<_Planted> _atFeet = [
  (
    plant: GrassPlant.grassLow,
    x: 129,
    y: 27,
    scaleX: 0.8,
    scaleY: 0.65,
    ink: GrassInk.grass2,
    flower: null,
  ),
  (
    plant: GrassPlant.grassLow,
    x: 206,
    y: 28,
    scaleX: -0.8,
    scaleY: 0.6,
    ink: GrassInk.grass3,
    flower: null,
  ),
];

/// 홈's meadow at the foot of a card, which never moves, under [child], its
/// buttons: its crest is at the child's top, whatever the child's height, and
/// its plants stand over that. [mascot] stands on the crest, its feet
/// [_feet] in the grass (ADR 0362). The meadow is decorative.
class CardMeadow extends StatelessWidget {
  const CardMeadow({
    super.key,
    required this.flowers,
    required this.mascot,
    required this.child,
  });

  /// How far the mascot's box ends under the crest.
  static const _feet = AppSpace.s4;

  /// How high the plants stand over the crest at its sides, without a mascot.
  static const _bare = AppSpace.s20;

  /// Whether flowers stand on the slope, for which [child] leaves room.
  final bool flowers;

  /// Null where there is no room for it.
  final Mascot? mascot;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final mascot = this.mascot;
    final above = mascot == null ? _bare : mascot.size - _feet;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        Padding(
          padding: EdgeInsets.only(top: above),
          child: CustomPaint(
            painter: _MeadowPainter(brightness, [
              if (flowers) ..._onSlope,
            ], ground: true),
            child: child,
          ),
        ),
        if (mascot != null) ...[
          Positioned(top: 0, left: 0, right: 0, child: Center(child: mascot)),
          Positioned(
            top: above,
            left: 0,
            right: 0,
            child: CustomPaint(
              painter: _MeadowPainter(brightness, _atFeet, ground: false),
            ),
          ),
        ],
      ],
    );
  }
}

/// Draws [plants], over the hill and the plants on its ridge where [ground],
/// the crest at its top.
class _MeadowPainter extends CustomPainter {
  const _MeadowPainter(this.brightness, this.plants, {required this.ground});

  final Brightness brightness;
  final List<_Planted> plants;
  final bool ground;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..translate((size.width - _meadowWidth) / 2, -_meadowCrest);
    if (ground) {
      final foot = size.height + _meadowCrest;
      _plant(canvas, _onRidge);
      void hill(Path top, GrassInk meadow) => canvas.drawPath(
        top
          ..lineTo(_meadowWidth + 2, foot)
          ..lineTo(-2, foot)
          ..close(),
        Paint()..color = meadow.of(brightness),
      );
      hill(
        Path()
          ..moveTo(-2, 44)
          ..quadraticBezierTo(167, 0, 336, 44),
        GrassInk.meadow1,
      );
      hill(
        Path()
          ..moveTo(-2, 66)
          ..cubicTo(40, 52, 84, 50, 130, 55)
          ..cubicTo(190, 61, 236, 46, 284, 51)
          ..cubicTo(306, 53, 322, 58, 336, 64),
        GrassInk.meadow2,
      );
      hill(
        Path()
          ..moveTo(-2, 116)
          ..cubicTo(50, 102, 96, 118, 150, 112)
          ..cubicTo(214, 106, 262, 98, 336, 112),
        GrassInk.meadow3,
      );
    }
    _plant(canvas, plants);
    canvas.restore();
  }

  void _plant(Canvas canvas, List<_Planted> plants) {
    for (final (:plant, :x, :y, :scaleX, :scaleY, :ink, :flower) in plants) {
      canvas
        ..save()
        ..translate(x, y)
        ..scale(scaleX, scaleY);
      paintPlant(canvas, plant, ink, flower, brightness);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_MeadowPainter old) =>
      brightness != old.brightness || plants.length != old.plants.length;
}
