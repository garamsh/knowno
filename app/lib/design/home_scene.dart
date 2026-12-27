import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

import 'home_grass.dart';
import 'theme.dart';

part 'home_scene_drawings.dart';

/// Whether 홈's scene moves. A seam: the tests set it false, so 홈 settles,
/// and the scene's own tests set it back to true.
@visibleForTesting
bool homeSceneMoves = true;

/// How high the ground's crest rises above the sky's foot at its sides.
const homeHill = 32.0;

/// How far over the sky's foot the mascot's box ends, its feet a little below
/// the hill's crest.
const homeMascotFoot = homeHill - AppSpace.s8;

/// How far below the ridge a tree stands.
const _sink = 2.0;

/// How far a cloud drifts to either side, and a tree leans, in radians.
const _drift = 10.0;
const _lean = 1.5 * pi / 180;

/// Where a part of the scene is drawn: a point p of the frame at
/// [origin] + p * [scale].
typedef PlacedPart = ({ScenePart part, Offset origin, double scale});

/// How far the ground rises above the sky's foot at [x] of a sky [width]
/// wide: a quadratic curve, as [_ridge] draws it.
double ridgeAt(double x, double width) =>
    4 * homeHill * (x / width) * (1 - x / width);

/// The scene's parts on a [sky], back to front (ADR 0327).
///
/// Each keeps to its own place instead of the frame stretching: the mountains
/// at either foot, with more far ones between them where the sky is wide, the
/// trees on the ridge, the clouds at the sides at their share of the height.
/// All grow with a sky wider than a phone's, up to half as large again. A
/// cloud or a tree that would reach under one of [clear], the words and
/// controls on the sky, is left out.
///
/// `home-scene-layout.ts` places the web's the same way, and both are held to
/// supabase/fixtures/home-scene/layout.json.
List<PlacedPart> placeScene(Size sky, Iterable<Rect> clear) {
  final Size(:width, :height) = sky;
  final scale = (width / 600).clamp(1.0, 1.5);
  final right = width - 400 * scale;
  final spare = max(0.0, right);
  final foot = height - _foot * scale;

  PlacedPart cloud(ScenePart part, double x) => (
    part: part,
    origin: Offset(x, part.pivot!.dy * (height / _foot - scale)),
    scale: scale,
  );
  PlacedPart tree(ScenePart part, double x) {
    final stand = part.pivot! * scale;
    return (
      part: part,
      origin: Offset(
        x,
        height - ridgeAt(x + stand.dx, width) + _sink * scale - stand.dy,
      ),
      scale: scale,
    );
  }

  final first = ScenePart.far1.box.center.dx * scale;
  final last = right + ScenePart.far2.box.center.dx * scale;
  final apart =
      (ScenePart.far2.box.center.dx - ScenePart.far1.box.center.dx) * scale;
  final gaps = max(1, ((last - first) / apart).round());

  bool hidden(PlacedPart placed) {
    final (:part, :origin, :scale) = placed;
    final box = Rect.fromLTRB(
      part.box.left * scale,
      part.box.top * scale,
      part.box.right * scale,
      part.box.bottom * scale,
    ).shift(origin);
    final reach = part._drifts
        ? Rect.fromLTRB(
            box.left - _drift,
            box.top,
            box.right + _drift,
            box.bottom,
          )
        : box;
    return clear.any(reach.overlaps);
  }

  return [
    ...[
      cloud(ScenePart.cloud1, 0),
      cloud(ScenePart.cloud2, right - 0.16 * spare),
      cloud(ScenePart.cloud3, 0.2 * spare),
    ].whereNot(hidden),
    for (var i = 0; i <= gaps; i++)
      _farAt(
        first + (last - first) * i / gaps,
        i == gaps || i.isOdd ? ScenePart.far2 : ScenePart.far1,
        foot,
        scale,
      ),
    (part: ScenePart.mid, origin: Offset(right, foot), scale: scale),
    (part: ScenePart.near, origin: Offset(0, foot), scale: scale),
    ...[
      tree(ScenePart.tree1, 0),
      tree(ScenePart.tree2, 0),
      tree(ScenePart.tree3, right),
      tree(ScenePart.tree4, right),
    ].whereNot(hidden),
  ];
}

PlacedPart _farAt(double centre, ScenePart part, double foot, double scale) => (
  part: part,
  origin: Offset(centre - part.box.center.dx * scale, foot),
  scale: scale,
);

extension on Iterable<PlacedPart> {
  Iterable<PlacedPart> whereNot(bool Function(PlacedPart) test) =>
      where((placed) => !test(placed));
}

extension on ScenePart {
  bool get _drifts => switch (this) {
    ScenePart.cloud1 || ScenePart.cloud2 || ScenePart.cloud3 => true,
    _ => false,
  };

  /// How long the part takes to go out and back, in seconds, each its own so
  /// that no two move together.
  double get _period => switch (this) {
    ScenePart.cloud1 => 46,
    ScenePart.cloud2 => 38,
    ScenePart.cloud3 => 54,
    ScenePart.tree1 => 5.2,
    ScenePart.tree2 => 6.4,
    ScenePart.tree3 => 4.6,
    _ => 5.8,
  };
}

/// A shape of a drawing, a line [width] wide or else filled, in [ink].
class _Shape {
  const _Shape(this.path, this.ink, {this.width});

  final Path path;
  final _Ink ink;
  final double? width;
}

/// Each part's picture, drawn at its first use and kept: the scene draws the
/// same ones every frame.
final _pictures = <(ScenePart, Brightness), ui.Picture>{};

ui.Picture _picture(ScenePart part, Brightness brightness) =>
    _pictures[(part, brightness)] ??= _record(part, brightness);

ui.Picture _record(ScenePart part, Brightness brightness) {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  for (final shape in _shapesOf(part)) {
    final paint = Paint()
      ..color = switch (brightness) {
        Brightness.light => shape.ink.light,
        Brightness.dark => shape.ink.dark,
      };
    if (shape.width case final width?) {
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round;
    }
    canvas.drawPath(shape.path, paint);
  }
  return recorder.endRecording();
}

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

/// 홈's scene, filling the sky it is given: clouds, mountains and trees, and
/// the ground's hill at its foot, on whatever colour is behind it (ADR 0327).
/// Decorative and hidden from screen readers. The hill takes the meadow's
/// colour, with its plants, as far as [grass] days have grown it (ADR 0342).
///
/// The clouds drift and the trees lean, repainting this layer alone. They
/// stand still under reduce motion, where a [TickerMode] above is off, as on a
/// tab or a route not shown, and while the app is not in the foreground.
class HomeScene extends StatefulWidget {
  const HomeScene({
    super.key,
    required this.clearance,
    this.grass = 0,
    this.growing,
  });

  final SceneClearance clearance;

  /// How many days have grown the hill's grass ([HomeGrass]), and how far
  /// the last of them has, from 0 to 1; whole without it.
  final int grass;
  final ValueListenable<double>? growing;

  @override
  State<HomeScene> createState() => _HomeSceneState();
}

class _HomeSceneState extends State<HomeScene>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker((elapsed) {
    _seconds.value =
        _before + elapsed.inMicroseconds / Duration.microsecondsPerSecond;
  });
  late final AppLifecycleListener _lifecycle;

  /// How long the scene has moved, over every time it was stopped.
  final _seconds = ValueNotifier(0.0);
  var _before = 0.0;
  var _foreground = true;

  @override
  void initState() {
    super.initState();
    final state = SchedulerBinding.instance.lifecycleState;
    _foreground = state == null || state == AppLifecycleState.resumed;
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        _foreground = state == AppLifecycleState.resumed;
        _run();
      },
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _run();
  }

  void _run() {
    final still = MediaQuery.disableAnimationsOf(context);
    if (still) _seconds.value = 0;
    final moves = homeSceneMoves && _foreground && !still;
    if (moves == _ticker.isActive) return;
    if (moves) {
      _before = _seconds.value;
      _ticker.start();
    } else {
      _ticker.stop();
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _ticker.dispose();
    _seconds.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return _SceneBox(
      seconds: _seconds,
      clearance: widget.clearance,
      grass: widget.grass,
      growing: widget.growing,
      brightness: Theme.of(context).brightness,
      ground: colors.ground,
    );
  }
}

class _SceneBox extends LeafRenderObjectWidget {
  const _SceneBox({
    required this.seconds,
    required this.clearance,
    required this.grass,
    required this.growing,
    required this.brightness,
    required this.ground,
  });

  final ValueListenable<double> seconds;
  final SceneClearance clearance;
  final int grass;
  final ValueListenable<double>? growing;
  final Brightness brightness;
  final Color ground;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderScene(this);

  @override
  void updateRenderObject(BuildContext context, _RenderScene renderObject) =>
      renderObject.scene = this;
}

class _RenderScene extends RenderBox {
  _RenderScene(this._scene);

  /// The placed parts, until the sky, the words on it or the scene changes.
  List<PlacedPart>? _placed;

  /// The ridge's plants, drawn once until the sky or the grass changes.
  ui.Picture? _ridgePlants;

  /// How far the last day of the grass had grown when they were drawn.
  var _last = 1.0;

  double get _lastNow => _scene.growing?.value ?? 1;

  void _grow() {
    if (_lastNow == _last) return;
    _ridgePlants = null;
    markNeedsPaint();
  }

  ui.Picture _drawRidgePlants() {
    final recorder = ui.PictureRecorder();
    paintPlants(
      Canvas(recorder),
      Offset(0, size.height),
      placeRidge(size.width),
      days: _scene.grass,
      last: _last,
      brightness: _scene.brightness,
    );
    return recorder.endRecording();
  }

  _SceneBox _scene;
  set scene(_SceneBox value) {
    if (attached) _forget();
    _scene = value;
    if (attached) _listen();
    // 홈 was built again, so the words may have moved without a new size.
    _placeAgain();
  }

  void _listen() {
    _scene.seconds.addListener(markNeedsPaint);
    _scene.growing?.addListener(_grow);
    _scene.clearance.addListener(_placeAgain);
  }

  void _forget() {
    _scene.seconds.removeListener(markNeedsPaint);
    _scene.growing?.removeListener(_grow);
    _scene.clearance.removeListener(_placeAgain);
  }

  void _placeAgain() {
    _placed = null;
    _ridgePlants = null;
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
    _ridgePlants = null;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final placed = _placed ??= placeScene(size, _scene.clearance.on(this));
    final canvas = context.canvas
      ..save()
      ..clipRect(offset & size)
      ..translate(offset.dx, offset.dy);
    for (final (:part, :origin, :scale) in placed) {
      canvas
        ..save()
        ..translate(origin.dx, origin.dy)
        ..scale(scale);
      if (part.pivot case final pivot?) {
        final swing = sin(_scene.seconds.value * 2 * pi / part._period);
        if (part._drifts) {
          canvas.translate(_drift / scale * swing, 0);
        } else {
          canvas
            ..translate(pivot.dx, pivot.dy)
            ..rotate(_lean * swing)
            ..translate(-pivot.dx, -pivot.dy);
        }
      }
      canvas
        ..drawPicture(_picture(part, _scene.brightness))
        ..restore();
    }
    final _SceneBox(:grass, :brightness, :ground) = _scene;
    final last = _last = _lastNow;
    canvas.drawPath(
      _ridge(size),
      Paint()..color = hillColor(grass, last, brightness, ground),
    );
    if (grass > 0) {
      canvas.drawPicture(_ridgePlants ??= _drawRidgePlants());
    }
    canvas.restore();
  }
}

/// The ground in the foot of a [sky]: a quadratic curve from either side,
/// [homeHill] high at its centre.
Path _ridge(Size sky) => Path()
  ..moveTo(0, sky.height)
  // A quadratic's peak is half its control point's height.
  ..quadraticBezierTo(
    sky.width / 2,
    sky.height - 2 * homeHill,
    sky.width,
    sky.height,
  )
  ..close();
