import 'dart:math';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The sky over the ground in a [viewport] high: the sky [sky] high where the
/// ground's content leaves it room, shorter down to its own content where
/// not, and the ground the rest; both grow past the viewport, which then
/// scrolls, rather than cut their content.
class SkyOverGround extends MultiChildRenderObjectWidget {
  const SkyOverGround({
    super.key,
    required this.viewport,
    required this.sky,
    required super.children,
  });

  /// How much of the screen the sky takes where the ground leaves it room.
  static const skyShare = 0.58;

  final double viewport;
  final double sky;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderSkyOverGround(viewport, sky);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderSkyOverGround renderObject,
  ) => renderObject
    ..viewport = viewport
    ..sky = sky;
}

class _SkyOverGroundData extends ContainerBoxParentData<RenderBox> {}

/// Lays out a [SkyOverGround].
class RenderSkyOverGround extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _SkyOverGroundData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _SkyOverGroundData> {
  RenderSkyOverGround(this._viewport, this._sky);

  double _viewport;
  set viewport(double value) {
    if (value == _viewport) return;
    _viewport = value;
    markNeedsLayout();
  }

  double _sky;
  set sky(double value) {
    if (value == _sky) return;
    _sky = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _SkyOverGroundData) {
      child.parentData = _SkyOverGroundData();
    }
  }

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    final sky = firstChild!;
    final ground = childAfter(sky)!;
    final groundNeeds = ground.getMinIntrinsicHeight(width);
    // Whole pixels, so no line of the sky shows where the ground meets it.
    final skyHeight = max(
      sky.getMinIntrinsicHeight(width).ceilToDouble(),
      min(_sky, _viewport - groundNeeds).floorToDouble(),
    );
    final groundHeight = max(groundNeeds, _viewport - skyHeight);
    sky.layout(BoxConstraints.tightFor(width: width, height: skyHeight));
    ground.layout(BoxConstraints.tightFor(width: width, height: groundHeight));
    (ground.parentData! as _SkyOverGroundData).offset = Offset(0, skyHeight);
    size = constraints.constrain(Size(width, skyHeight + groundHeight));
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
