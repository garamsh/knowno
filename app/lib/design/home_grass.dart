import 'dart:math';
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'theme.dart';

part 'home_grass_drawings.dart';

/// How high the ground's crest rises above the sky's foot at its sides.
const homeHill = 32.0;

/// How far the ground rises above the sky's foot at [x] of a sky [width]
/// wide: the quadratic curve 홈's scene draws.
double ridgeAt(double x, double width) =>
    4 * homeHill * (x / width) * (1 - x / width);

/// What the scene keeps clear of: the boxes of the [KeepClear]s over it.
/// Notifies when one comes, goes or changes its size.
class SceneClearance extends ChangeNotifier {
  final _boxes = <RenderBox>{};

  void _add(RenderBox box) {
    _boxes.add(box);
    notifyListeners();
  }

  void _remove(RenderBox box) {
    _boxes.remove(box);
    notifyListeners();
  }

  void _resized() => notifyListeners();

  /// The boxes as they stand on [scene].
  List<Rect> on(RenderBox scene) => [
    for (final box in _boxes)
      if (box.hasSize)
        MatrixUtils.transformRect(
          box.getTransformTo(scene),
          Offset.zero & box.size,
        ),
  ];
}

/// Words or a control on the sky, which no cloud or tree of the scene given
/// the same [clearance] is drawn under.
class KeepClear extends SingleChildRenderObjectWidget {
  const KeepClear({super.key, required this.clearance, required super.child});

  final SceneClearance clearance;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderKeepClear(clearance);

  @override
  void updateRenderObject(BuildContext context, RenderKeepClear renderObject) =>
      renderObject.clearance = clearance;
}

/// The box of a [KeepClear], which its [SceneClearance] reads.
class RenderKeepClear extends RenderProxyBox {
  RenderKeepClear(this._clearance);

  SceneClearance _clearance;
  set clearance(SceneClearance value) {
    if (value == _clearance) return;
    if (attached) {
      _clearance._remove(this);
      value._add(this);
    }
    _clearance = value;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _clearance._add(this);
  }

  @override
  void detach() {
    _clearance._remove(this);
    super.detach();
  }

  @override
  void performLayout() {
    super.performLayout();
    _clearance._resized();
  }
}

/// How many days a full grass has grown by.
const fullGrass = 60;

/// How far a grass of [days], 0 to [fullGrass], has grown, from 0 to 1.
double grownBy(int days) => sqrt((days / fullGrass).clamp(0.0, 1.0));

/// How large each plant is drawn in a grass of [days], in the order of
/// [PlacedPlant]'s item: 0 before it is there, to 1.
@visibleForTesting
List<double> plantSizes(int days) => [
  for (final item in _items) item.sizeAt(grownBy(days)),
];

/// Where a plant is drawn: a point p of its drawing at [root] + p * [scale],
/// [flip] mirroring it, [item] its place among the drawings. [root] is down
/// from where the sky meets the ground at its sides.
typedef PlacedPlant = ({int item, Offset root, double scale, bool flip});

/// What a plant is placed by.
enum _Group { ridge, crest, days, under, edge }

/// A plant as it was drawn on the 400-wide frame, there from a grass grown to
/// [at] and at its size 0.2 later.
final class _Item {
  const _Item(
    this.group,
    this.plant,
    this.x,
    this.y,
    this.scaleX,
    this.scaleY,
    this.at,
    this.ink, [
    this.flower,
  ]);

  final _Group group;
  final GrassPlant plant;
  final double x;
  final double y;
  final double scaleX;
  final double scaleY;
  final double at;
  final GrassInk ink;
  final GrassInk? flower;

  /// How large the plant is drawn in a grass [grown] so far, 0 while it is not
  /// there yet: from the first at least [_least] high, or whole where it is
  /// lower than that.
  double sizeAt(double grown) {
    final share = ((grown - at) / 0.2).clamp(0.0, 1.0);
    if (share == 0) return 0;
    final least = min(1.0, _least / (plant.box.height * scaleY));
    return max(least, share * (2 - share));
  }
}

/// What a shape of a plant is, which gives it its colour.
enum _Role { leaf, line, petal, eye }

/// A shape of a plant, a line [width] wide or else filled.
class _Shape {
  const _Shape(this.path, this.role, {this.width});

  final Path path;
  final _Role role;
  final double? width;
}

final _shapes = {
  for (final plant in GrassPlant.values) plant: _shapesOf(plant),
};

/// The frame's width, and how far apart its days stand.
const _frame = 400.0;
const _framePitch = 52.7;

/// The width of a day's circle, how far apart two columns of days are, and how
/// much a plant keeps clear of a circle.
const _circle = AppSpace.s28;
const _gap = AppSpace.s8;
const _around = 2.0;

/// How far past a side of the ground a plant still stands.
const _past = 6.0;

/// The height under which a plant reads as a dot.
const _least = 10.0;

/// The grass grows with a ground wider than 600, by half at most, as the scene
/// over it does.
double _scaleOf(double width) => (width / 600).clamp(1.0, 1.5);

/// Every plant of [group], in frames side by side over [width], one in the
/// middle and every other mirrored, the outer ones cut at the sides where an
/// even number fits.
List<PlacedPlant> _tiled(
  double width,
  _Group group,
  double Function(_Item item, double x) place,
) {
  final scale = _scaleOf(width);
  final count = max(1, (width / (_frame * scale)).round());
  final tile = width / count;
  final beside = count ~/ 2;
  return [
    for (final (index, item) in _items.indexed)
      if (item.group == group)
        for (var i = -beside; i <= beside; i++)
          if (width / 2 +
                  tile * (i - 0.5) +
                  tile * (i.isOdd ? _frame - item.x : item.x) / _frame
              case final x when x > -_past && x < width + _past)
            (
              item: index,
              root: Offset(x, place(item, x)),
              scale: scale,
              flip: i.isOdd,
            ),
  ];
}

/// The plants on the ridge, which stand behind the mascot, on a sky [width]
/// wide (ADR 0342).
List<PlacedPlant> placeRidge(double width) => _tiled(
  width,
  _Group.ridge,
  (item, x) => item.y * _scaleOf(width) - ridgeAt(x, width),
);

/// The plants on [ground], back to front (ADR 0342). Each group keeps to what
/// it was drawn by: those below the crest to the ridge, those between and
/// under the week's days to [days], the box of its row, and those at the sides
/// to the ground's foot. One that would touch a day, or one of [clear], the
/// words on the ground, is left out; without [days] so are those drawn by
/// them.
///
/// `home-grass-layout.ts` places the web's the same way, and both are held to
/// supabase/fixtures/home-scene/grass.json.
List<PlacedPlant> placeGrass(Size ground, Rect? days, Iterable<Rect> clear) {
  final Size(:width, :height) = ground;
  final scale = _scaleOf(width);
  final kept = [...clear, if (days != null) ..._dayBoxes(days)];
  return [
    ..._tiled(
      width,
      _Group.crest,
      (item, x) => item.y * scale - ridgeAt(x, width),
    ),
    if (days != null) ...[
      for (final (index, item) in _items.indexed)
        if (item.group == _Group.days)
          (
            item: index,
            root: Offset(
              days.center.dx +
                  (item.x - _frame / 2) * (days.width + _gap) / 7 / _framePitch,
              days.bottom + item.y,
            ),
            scale: 1.0,
            flip: false,
          ),
      ..._tiled(width, _Group.under, (item, _) => days.bottom + item.y * scale),
    ],
    for (final (index, item) in _items.indexed)
      if (item.group == _Group.edge)
        (
          item: index,
          root: Offset(
            item.x < _frame / 2
                ? item.x * scale
                : width - (_frame - item.x) * scale,
            height + item.y * scale,
          ),
          scale: scale,
          flip: false,
        ),
  ].where((plant) => !kept.any(_boxOf(plant).overlaps)).toList();
}

/// What each day of the row [days] fills: its circle, and its weekday, "오늘"
/// the widest, under it.
Iterable<Rect> _dayBoxes(Rect days) sync* {
  final column = (days.width - 6 * _gap) / 7;
  final round = min(_circle, column);
  final name = days.height - round;
  for (var i = 0; i < 7; i++) {
    final middle = days.left + column / 2 + i * (column + _gap);
    final half = min(column / 2, name * (i == 6 ? 0.9 : 0.6));
    yield Rect.fromLTRB(
      middle - round / 2 - _around,
      days.top - _around,
      middle + round / 2 + _around,
      days.top + round + _around,
    );
    yield Rect.fromLTRB(
      middle - half,
      days.top + round,
      middle + half,
      days.bottom,
    );
  }
}

/// The box a full-grown [plant] fills.
Rect _boxOf(PlacedPlant plant) {
  final (:item, :root, :scale, :flip) = plant;
  final _Item(plant: GrassPlant(:box), :scaleX, :scaleY) = _items[item];
  final across = scaleX * scale * (flip ? -1 : 1);
  return Rect.fromLTRB(
    min(box.left * across, box.right * across),
    box.top * scaleY * scale,
    max(box.left * across, box.right * across),
    box.bottom * scaleY * scale,
  ).shift(root);
}

/// What [of] gives for a grass of [days], [last] of the way from what it gives
/// for one a day younger.
double _growing(int days, double last, double Function(double grown) of) =>
    last == 1
    ? of(grownBy(days))
    : lerpDouble(of(grownBy(days - 1)), of(grownBy(days)), last)!;

/// The colour of [meadow]'s shade in a grass of [days]: from the [ground]'s
/// own to the meadow's.
Color _shade(
  GrassInk meadow,
  int days,
  double last,
  Brightness brightness,
  Color ground,
) => Color.lerp(
  ground,
  meadow.of(brightness),
  _growing(days, last, (grown) => min(1, grown * 1.25)),
)!;

/// The colour of the hill under the sky in a grass of [days], [last] of the
/// last of them grown.
Color hillColor(int days, double last, Brightness brightness, Color ground) =>
    _shade(GrassInk.meadow1, days, last, brightness, ground);

extension GrassInkIn on GrassInk {
  Color of(Brightness brightness) => switch (brightness) {
    Brightness.light => light,
    Brightness.dark => dark,
  };
}

/// Draws [plants] in a grass of [days], [last] of the last of them grown, [at]
/// being where the sky meets the ground at its left.
void paintPlants(
  Canvas canvas,
  Offset at,
  Iterable<PlacedPlant> plants, {
  required int days,
  required double last,
  required Brightness brightness,
}) {
  for (final (:item, :root, :scale, :flip) in plants) {
    final _Item(:plant, :scaleX, :scaleY, :ink, :flower) = _items[item];
    final size = _growing(days, last, _items[item].sizeAt) * scale;
    if (size == 0) continue;
    canvas
      ..save()
      ..translate(at.dx + root.dx, at.dy + root.dy)
      ..scale(scaleX * size * (flip ? -1 : 1), scaleY * size);
    paintPlant(canvas, plant, ink, flower, brightness);
    canvas.restore();
  }
}

/// Draws [plant] about its root at the origin, its leaves in [ink] and its
/// petals in [flower].
void paintPlant(
  Canvas canvas,
  GrassPlant plant,
  GrassInk ink,
  GrassInk? flower,
  Brightness brightness,
) {
  for (final _Shape(:path, :role, :width) in _shapes[plant]!) {
    // The pale grass between the days has no crease.
    if (role == _Role.line && ink == GrassInk.grassSoft) continue;
    final paint = Paint()
      ..color = switch (role) {
        _Role.leaf => ink,
        _Role.line => GrassInk.grassLine,
        _Role.petal => flower!,
        _Role.eye => GrassInk.flowerY,
      }.of(brightness);
    if (width != null) {
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round;
    }
    canvas.drawPath(path, paint);
  }
}

/// 홈's ground, [days] of grass grown on it, under [child], its words and
/// actions: the meadow's shades and the plants on them, some of which stand
/// over the foot of the sky above (ADR 0342). Decorative. The plants keep off
/// what is wrapped in an [OffGrass] in [child].
class HomeGrass extends StatefulWidget {
  const HomeGrass({
    super.key,
    required this.days,
    this.growing,
    this.below = 0,
    required this.child,
  });

  final int days;

  /// How far the last of [days] has grown, from 0 to 1; whole without it.
  final ValueListenable<double>? growing;

  /// How far the ground goes on under [child], behind a bar at the foot of the
  /// screen.
  final double below;
  final Widget child;

  @override
  State<HomeGrass> createState() => _HomeGrassState();
}

class _HomeGrassState extends State<HomeGrass> {
  final _words = SceneClearance();
  final _week = SceneClearance();

  @override
  void dispose() {
    _words.dispose();
    _week.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.passthrough,
    clipBehavior: Clip.none,
    children: [
      Positioned.fill(
        bottom: -widget.below,
        child: _GrassBox(
          days: widget.days,
          growing: widget.growing,
          words: _words,
          week: _week,
          brightness: Theme.of(context).brightness,
          ground: AppColors.of(context).ground,
        ),
      ),
      _Ground(words: _words, week: _week, child: widget.child),
    ],
  );
}

class _Ground extends InheritedWidget {
  const _Ground({
    required this.words,
    required this.week,
    required super.child,
  });

  final SceneClearance words;
  final SceneClearance week;

  @override
  bool updateShouldNotify(_Ground old) =>
      words != old.words || week != old.week;
}

/// Words on the ground of a [HomeGrass], which no plant of it is drawn under;
/// with [OffGrass.week], the row of the week's days, which the plants around
/// it are placed by. Anywhere else, its child alone.
class OffGrass extends StatelessWidget {
  const OffGrass({super.key, required this.child}) : _isWeek = false;

  const OffGrass.week({super.key, required this.child}) : _isWeek = true;

  final Widget child;
  final bool _isWeek;

  @override
  Widget build(BuildContext context) =>
      switch (context.dependOnInheritedWidgetOfExactType<_Ground>()) {
        null => child,
        _Ground(:final words, :final week) => KeepClear(
          clearance: _isWeek ? week : words,
          child: child,
        ),
      };
}

class _GrassBox extends LeafRenderObjectWidget {
  const _GrassBox({
    required this.days,
    required this.growing,
    required this.words,
    required this.week,
    required this.brightness,
    required this.ground,
  });

  final int days;
  final ValueListenable<double>? growing;
  final SceneClearance words;
  final SceneClearance week;
  final Brightness brightness;
  final Color ground;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderGrass(this);

  @override
  void updateRenderObject(BuildContext context, _RenderGrass renderObject) =>
      renderObject._grass = this;
}

/// Draws a [HomeGrass], in a layer of its own that the moving scene does not
/// draw again.
class _RenderGrass extends RenderBox {
  _RenderGrass(this._now);

  /// How far above the ground the plants below the crest reach.
  static const _above = 64.0;

  _GrassBox _now;
  set _grass(_GrassBox value) {
    if (attached) _forget();
    _now = value;
    if (attached) _listen();
    _placeAgain();
  }

  /// The plants and the week's row, until the ground or its words change.
  ({List<PlacedPlant> plants, Rect? week})? _placed;

  /// The plants as they are placed, for the tests.
  @visibleForTesting
  List<PlacedPlant> get plants => _place().plants;

  ({List<PlacedPlant> plants, Rect? week}) _place() => _placed ??= () {
    final week = _now.week.on(this).firstOrNull;
    return (plants: placeGrass(size, week, _now.words.on(this)), week: week);
  }();

  /// How far the last day had grown when the grass was drawn.
  var _last = 1.0;

  double get _lastNow => _now.growing?.value ?? 1;

  void _grow() {
    if (_lastNow != _last) markNeedsPaint();
  }

  void _listen() {
    _now.growing?.addListener(_grow);
    _now.words.addListener(_placeAgain);
    _now.week.addListener(_placeAgain);
  }

  void _forget() {
    _now.growing?.removeListener(_grow);
    _now.words.removeListener(_placeAgain);
    _now.week.removeListener(_placeAgain);
  }

  void _placeAgain() {
    _placed = null;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _listen();
  }

  @override
  void detach() {
    _forget();
    super.detach();
  }

  @override
  bool get isRepaintBoundary => true;

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performResize() {
    super.performResize();
    _placed = null;
  }

  @override
  Rect get paintBounds => Rect.fromLTRB(0, -_above, size.width, size.height);

  @override
  void paint(PaintingContext context, Offset offset) {
    final _GrassBox(:days, :brightness, :ground) = _now;
    if (days == 0) return;
    final last = _last = _lastNow;
    final (:plants, :week) = _place();
    final canvas = context.canvas
      ..save()
      ..clipRect(paintBounds.shift(offset));
    Color shade(GrassInk meadow) =>
        _shade(meadow, days, last, brightness, ground);
    void curve(Path path, GrassInk meadow, double y) => canvas
      ..save()
      ..translate(offset.dx, offset.dy + y)
      ..scale(size.width / _frame, 1)
      ..drawPath(path, Paint()..color = shade(meadow))
      ..restore();
    canvas.drawRect(offset & size, Paint()..color = shade(GrassInk.meadow1));
    curve(_meadow2(), GrassInk.meadow2, -413);
    if (week != null) curve(_meadow3(), GrassInk.meadow3, week.bottom - 508);
    paintPlants(
      canvas,
      offset,
      plants,
      days: days,
      last: last,
      brightness: brightness,
    );
    canvas.restore();
  }
}
