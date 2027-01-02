import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:knowno/design/mascot.dart';
import 'package:knowno/design/mascot_play.dart';
import 'package:knowno/design/theme.dart';

import 'harness.dart';

const _ms = Duration(milliseconds: 1);

/// The asset the still mascot draws, or null where it is painted instead.
String? _asset(WidgetTester tester) {
  final images = find.descendant(
    of: find.byType(Mascot),
    matching: find.byType(Image),
  );
  if (images.evaluate().isEmpty) return null;
  return (tester.widget<Image>(images).image as AssetImage).assetName;
}

/// What the repaint boundary [key] holds, as [tester] painted it.
Future<img.Image> _painted(WidgetTester tester, Key key) async {
  final boundary =
      tester.renderObject(find.byKey(key)) as RenderRepaintBoundary;
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage();
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    return data!;
  });
  return img.Image.fromBytes(
    width: boundary.size.width.round(),
    height: boundary.size.height.round(),
    bytes: bytes!.buffer,
    numChannels: 4,
    order: img.ChannelOrder.rgba,
  );
}

/// The mean difference per channel, out of 255, between [a] and [b] over
/// white.
double _difference(img.Image a, img.Image b) {
  final white = img.ColorRgb8(255, 255, 255);
  img.Image flat(img.Image image) => img.compositeImage(
    img.Image(
      width: image.width,
      height: image.height,
      numChannels: 3,
      backgroundColor: white,
    ),
    image,
  );
  final (left, right) = (flat(a), flat(b));
  var total = 0.0;
  for (final pixel in left) {
    final other = right.getPixel(pixel.x, pixel.y);
    total +=
        (pixel.r - other.r).abs() +
        (pixel.g - other.g).abs() +
        (pixel.b - other.b).abs();
  }
  return total / (left.width * left.height * 3);
}

void main() {
  // The mascot's own tests let it move; every other test holds it still.
  setUp(() => mascotsMove = true);
  tearDown(() => mascotsMove = false);

  for (final expression in MascotExpression.values) {
    test('${expression.name} is bundled at every density', () {
      for (final density in ['', '2.0x/', '3.0x/']) {
        final file = File(
          'assets/brand/${density}knowno-${expression.name}.png',
        );
        expect(file.existsSync(), isTrue, reason: file.path);
      }
    });

    testWidgets('${expression.name} at 40 is its own still file, unread by a '
        'screen reader', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpComponent(
        tester,
        Mascot(expression: expression, size: 40),
        settle: false,
      );

      expect(_asset(tester), 'assets/brand/knowno-${expression.name}.png');
      expect(
        find.descendant(
          of: find.byType(Mascot),
          matching: find.byType(ExcludeSemantics),
        ),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 10));
      expect(tester.hasRunningAnimations, isFalse);
      semantics.dispose();
    });

    testWidgets('${expression.name} at 200 under reduce motion is its still '
        'file, and nothing moves or waits to', (tester) async {
      await pumpComponent(
        tester,
        Mascot(expression: expression, size: 200),
        disableAnimations: true,
        settle: false,
      );
      expect(_asset(tester), 'assets/brand/knowno-${expression.name}.png');
      expect(tester.hasRunningAnimations, isFalse);

      // Past the longest wait for a blink, no blink has started.
      await tester.pump(const Duration(seconds: 8));
      expect(tester.hasRunningAnimations, isFalse);
      expect(tester.binding.hasScheduledFrame, isFalse);

      // Control: with reduce motion off, the same mascot moves.
      await pumpComponent(
        tester,
        Mascot(expression: expression, size: 200),
        settle: false,
      );
      expect(_asset(tester), isNull);
      expect(tester.hasRunningAnimations, isTrue);
    });

    testWidgets('${expression.name} at rest paints its still file', (
      tester,
    ) async {
      const key = Key('mascot');
      // A muted ticker holds the moving mascot at rest.
      await pumpComponent(
        tester,
        TickerMode(
          enabled: false,
          child: RepaintBoundary(
            key: key,
            child: Mascot(expression: expression, size: 200),
          ),
        ),
        settle: false,
      );
      expect(_asset(tester), isNull);
      final painted = await _painted(tester, key);
      img.Image file(MascotExpression expression) => img.copyResize(
        img.decodePng(
          File('assets/brand/3.0x/knowno-${expression.name}.png')
              .readAsBytesSync(),
        )!,
        width: painted.width,
        height: painted.height,
        interpolation: img.Interpolation.average,
      );

      expect(_difference(painted, file(expression)), lessThan(2));
      // Control: the comparison tells one expression from another.
      final other = MascotExpression.values[(expression.index + 1) % 4];
      expect(_difference(painted, file(other)), greaterThan(2));
    });
  }

  testWidgets('from 41 to 127 a mascot with open eyes blinks, ticking only '
      'through a blink', (tester) async {
    await pumpComponent(
      tester,
      const Mascot(expression: MascotExpression.thinking, size: 96),
      settle: false,
    );
    expect(_asset(tester), isNull);
    expect(tester.hasRunningAnimations, isFalse);

    // A gesture starts within 7 s and is over within 1.7 s.
    await tester.pump(const Duration(seconds: 7));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pump(const Duration(milliseconds: 1700));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('below 128 the sleepy one, with no open eyes, is still', (
    tester,
  ) async {
    await pumpComponent(
      tester,
      const Mascot(expression: MascotExpression.sleepy, size: 127),
      settle: false,
    );
    expect(_asset(tester), 'assets/brand/knowno-sleepy.png');
    // Control: at 128 it moves, and the happy one, its eyes open, blinks.
    for (final (expression, size) in [
      (MascotExpression.sleepy, 128.0),
      (MascotExpression.happy, 127.0),
    ]) {
      await pumpComponent(
        tester,
        Mascot(expression: expression, size: size),
        settle: false,
      );
      expect(_asset(tester), isNull, reason: '$expression at $size');
    }
  });

  for (final expression in [
    MascotExpression.thinking,
    MascotExpression.sleepy,
  ]) {
    testWidgets('${expression.name} at 홈\'s mascotHero breathes from the '
        'first frame, where at 127 it does not', (tester) async {
      await pumpComponent(
        tester,
        Mascot(expression: expression, size: AppSize.mascotHero),
        settle: false,
      );
      expect(_asset(tester), isNull);
      expect(tester.hasRunningAnimations, isTrue);
      // Control: below 128 nothing ticks before a blink.
      await pumpComponent(
        tester,
        Mascot(expression: expression, size: 127),
        settle: false,
      );
      expect(tester.hasRunningAnimations, isFalse);
    });
  }

  testWidgets('a moving mascot repaints its own layer alone', (tester) async {
    await pumpComponent(
      tester,
      const Mascot(expression: MascotExpression.thinking, size: 200),
      settle: false,
    );
    expect(
      find.descendant(
        of: find.byType(Mascot),
        matching: find.byType(RepaintBoundary),
      ),
      findsOneWidget,
    );
  });

  testWidgets('the ticker and the next gesture go when the mascot does', (
    tester,
  ) async {
    await pumpComponent(
      tester,
      const Mascot(expression: MascotExpression.thinking, size: 200),
      settle: false,
    );
    expect(tester.hasRunningAnimations, isTrue);

    await pumpComponent(tester, const SizedBox(), settle: false);
    expect(tester.hasRunningAnimations, isFalse);
    // A blink left scheduled would fire here, and the test would also fail
    // on a timer pending after the tree is disposed.
    await tester.pump(const Duration(seconds: 8));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('a mascot stops where its ticker mode is off, and moves again '
      'where it is on', (tester) async {
    Widget mascot(bool enabled) => TickerMode(
      enabled: enabled,
      child: const Mascot(expression: MascotExpression.thinking, size: 200),
    );
    await pumpComponent(tester, mascot(false), settle: false);
    expect(tester.hasRunningAnimations, isFalse);
    await tester.pump(const Duration(seconds: 8));
    expect(tester.binding.hasScheduledFrame, isFalse);

    await pumpComponent(tester, mascot(true), settle: false);
    expect(tester.hasRunningAnimations, isTrue);
  });

  testWidgets('a mascot starts no blink while its ticker mode is off', (
    tester,
  ) async {
    Widget mascot(bool enabled) => TickerMode(
      enabled: enabled,
      child: const Mascot(expression: MascotExpression.thinking, size: 96),
    );
    await pumpComponent(tester, mascot(false), settle: false);
    // Past the longest wait for a blink.
    await tester.pump(const Duration(seconds: 8));

    // Back on, a blink left from the wait would tick at once.
    await pumpComponent(tester, mascot(true), settle: false);
    expect(tester.hasRunningAnimations, isFalse);
    // Control: on, it blinks within its wait.
    await tester.pump(const Duration(seconds: 7));
    expect(tester.hasRunningAnimations, isTrue);
  });

  testWidgets('a mascot stops while the app is in the background', (
    tester,
  ) async {
    await pumpComponent(
      tester,
      const Mascot(expression: MascotExpression.thinking, size: 200),
      settle: false,
    );
    expect(tester.hasRunningAnimations, isTrue);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
    await tester.pump(const Duration(seconds: 8));
    expect(tester.binding.hasScheduledFrame, isFalse);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(tester.hasRunningAnimations, isTrue);
  });

  group('a mascot that plays', () {
    /// One [size] across under a button, over which [over] is pushed, if any.
    Future<int Function()> open(
      WidgetTester tester, {
      MascotExpression expression = MascotExpression.thinking,
      double size = AppSize.mascotHero,
      bool disableAnimations = false,
      GlobalKey<NavigatorState>? navigator,
    }) async {
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(disableAnimations: disableAnimations),
            child: child!,
          ),
          home: Center(
            child: GestureDetector(
              onTap: () => taps++,
              child: RepaintBoundary(
                key: const ValueKey('mascot'),
                child: Mascot(expression: expression, size: size, plays: true),
              ),
            ),
          ),
        ),
      );
      return () => taps;
    }

    MascotPlayPose pose(WidgetTester tester) => mascotPoseOf(
      tester
          .widget<CustomPaint>(
            find.descendant(
              of: find.byType(Mascot),
              matching: find.byType(CustomPaint),
            ),
          )
          .painter!,
    ).play;

    Future<void> frames(WidgetTester tester, int count) async {
      for (var i = 0; i < count; i++) {
        await tester.pump(_ms * 16);
      }
    }

    testWidgets('looks at a finger anywhere on the screen, and back once it '
        'has stood a while', (tester) async {
      await open(tester);
      await tester.pump();
      final finger = await tester.startGesture(const Offset(20, 20));
      await frames(tester, 20);
      expect(pose(tester).left.dx, lessThan(-20));
      expect(pose(tester).mood, MascotMood.still);
      await finger.up();
      await frames(tester, 240);
      expect(pose(tester).left.distance, lessThan(0.1));
    });

    testWidgets('gives under a press, smiling, and hops once it lifts, and '
        'the tap goes through', (tester) async {
      final taps = await open(tester);
      await tester.pump();
      final finger = await tester.startGesture(
        tester.getCenter(find.byType(Mascot)),
      );
      await frames(tester, 20);
      expect(pose(tester).mood, MascotMood.smiling);
      expect(pose(tester).height, lessThan(0.9));
      await finger.up();
      await frames(tester, 6);
      expect(pose(tester).rise, lessThan(-50));
      expect(taps(), 1);
    });

    testWidgets('does not hop where the press is taken away', (tester) async {
      await open(tester);
      await tester.pump();
      final finger = await tester.startGesture(
        tester.getCenter(find.byType(Mascot)),
      );
      await frames(tester, 6);
      await finger.cancel();
      await frames(tester, 6);
      expect(pose(tester).rise, 0);
      expect(pose(tester).mood, MascotMood.smiling);
    });

    testWidgets('does not look at a finger on a screen over it', (
      tester,
    ) async {
      final navigator = GlobalKey<NavigatorState>();
      await open(tester, navigator: navigator);
      await tester.pump();
      unawaited(
        navigator.currentState!.push(
          DialogRoute<void>(
            context: navigator.currentContext!,
            builder: (_) => const SizedBox(),
          ),
        ),
      );
      await frames(tester, 30);
      await tester.startGesture(const Offset(20, 20));
      await frames(tester, 20);
      expect(pose(tester).left, Offset.zero);
    });

    testWidgets('is not played with where it is the sad one, is 40 or less '
        'across, or motion is reduced', (tester) async {
      for (final (expression, size, reduced) in [
        (MascotExpression.sad, AppSize.mascotHero, false),
        (MascotExpression.thinking, 40.0, false),
        (MascotExpression.thinking, AppSize.mascotHero, true),
        (MascotExpression.happy, AppSize.mascotHero, true),
        (MascotExpression.sleepy, AppSize.mascotSmall, true),
      ]) {
        await open(
          tester,
          expression: expression,
          size: size,
          disableAnimations: reduced,
        );
        await tester.pump();
        expect(
          find.descendant(
            of: find.byType(Mascot),
            matching: find.byWidgetPredicate(
              (widget) => widget is Listener && widget.onPointerDown != null,
            ),
          ),
          findsNothing,
          reason: '$expression at $size, reduced $reduced',
        );
      }
    });

    for (final expression in [
      MascotExpression.thinking,
      MascotExpression.happy,
      MascotExpression.sleepy,
    ]) {
      for (final size in [AppSize.mascotHero, AppSize.mascotSmall]) {
        testWidgets('the $expression one $size across gives under a press '
            'and answers the lift', (tester) async {
          final taps = await open(tester, expression: expression, size: size);
          await tester.pump();
          final finger = await tester.startGesture(
            tester.getCenter(find.byType(Mascot)),
          );
          await frames(tester, 12);
          expect(pose(tester).mood, MascotMood.smiling);
          expect(pose(tester).height, lessThan(0.9));
          await finger.up();
          await frames(tester, 6);
          expect(pose(tester).rise, lessThan(-50));
          expect(taps(), 1);
          await frames(tester, 240);
          expect(pose(tester).mood, MascotMood.still);
          expect(pose(tester).height, closeTo(1, 0.001));
        });
      }
    }

    testWidgets('a small one stops drawing frames once it has settled', (
      tester,
    ) async {
      // A sleepy one this small has nothing else to move.
      await open(
        tester,
        expression: MascotExpression.sleepy,
        size: AppSize.mascotSmall,
      );
      await tester.pump();
      expect(tester.binding.hasScheduledFrame, isFalse);
      await tester.tap(find.byType(Mascot));
      await tester.pump();
      expect(tester.binding.hasScheduledFrame, isTrue);
      await tester.pumpAndSettle(_ms * 16);
      expect(pose(tester).mood, MascotMood.still);
      // A finger that does not press it leaves it be.
      await tester.dragFrom(const Offset(20, 20), const Offset(0, 100));
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('lets a page scroll by a drag begun on it, and does not hop', (
      tester,
    ) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: SingleChildScrollView(
            controller: scroll,
            child: const Column(
              children: [
                SizedBox(height: 200),
                Mascot(
                  expression: MascotExpression.happy,
                  size: AppSize.mascotHero,
                  plays: true,
                ),
                SizedBox(height: 1000),
              ],
            ),
          ),
        ),
      );
      final finger = await tester.startGesture(
        tester.getCenter(find.byType(Mascot)),
      );
      for (var i = 0; i < 8; i++) {
        await finger.moveBy(const Offset(0, -20));
        await tester.pump(_ms * 16);
      }
      expect(scroll.offset, greaterThan(100));
      await finger.up();
      await frames(tester, 6);
      expect(pose(tester).rise, 0);
    });

    for (final expression in [
      MascotExpression.thinking,
      MascotExpression.happy,
      MascotExpression.sleepy,
    ]) {
      testWidgets('at rest paints the $expression one as it stands', (
        tester,
      ) async {
        Future<img.Image> painted({required bool plays}) async {
          final key = Key('plays $plays');
          // A muted ticker holds the moving mascot at rest.
          await pumpComponent(
            tester,
            TickerMode(
              enabled: false,
              child: RepaintBoundary(
                key: key,
                child: Mascot(expression: expression, size: 200, plays: plays),
              ),
            ),
            settle: false,
          );
          return _painted(tester, key);
        }

        expect(
          _difference(await painted(plays: true), await painted(plays: false)),
          lessThan(0.5),
        );
      });
    }
  });

  group('a blink', () {
    MascotPose blink(Duration since, {int hold = 110, bool twice = false}) =>
        MascotPose.at(
          MascotExpression.thinking,
          full: false,
          time: Duration.zero,
          gesture: MascotBlink(
            hold: Duration(milliseconds: hold),
            twice: twice,
          ),
          since: since,
        );

    test('shuts the eyes within 70 ms behind the lids, and opens them '
        'again 60 ms after its hold', () {
      expect(blink(Duration.zero).eyeHeight, 1);
      expect(blink(Duration.zero).lid, 0);
      final shut = blink(_ms * 70);
      expect(shut.eyeHeight, closeTo(0.05, 1e-9));
      expect(shut.eyesOpen, isFalse);
      expect(shut.lid, 1);
      expect(blink(_ms * 100).eyesOpen, isFalse);
      final open = blink(_ms * 170);
      expect(open.eyeHeight, 1);
      expect(open.eyesOpen, isTrue);
      expect(open.lid, 0);
      expect(MascotBlink(hold: _ms * 110, twice: false).length, _ms * 170);
    });

    test('twice shuts the eyes again after a beat', () {
      expect(blink(_ms * 250, twice: true).eyesOpen, isTrue);
      expect(blink(_ms * 350, twice: true).eyesOpen, isFalse);
      expect(blink(_ms * 450, twice: true).eyeHeight, 1);
      expect(MascotBlink(hold: _ms * 110, twice: true).length, _ms * 450);
    });

    test('of a sad mascot holds 160 ms', () {
      final random = Random(1);
      for (var i = 0; i < 200; i++) {
        final gesture = MascotGesture.next(MascotExpression.sad, random);
        if (gesture is MascotBlink) expect(gesture.hold, _ms * 160);
        expect(gesture, isNot(isA<MascotGlance>()));
      }
      expect(blink(_ms * 150, hold: 160).eyesOpen, isFalse);
    });
  });

  test('about one gesture in five is a double blink, and a thinking '
      'mascot glances at most 22 across and 14 up or down', () {
    final random = Random(7);
    const draws = 10000;
    var twice = 0;
    var glances = 0;
    for (var i = 0; i < draws; i++) {
      switch (MascotGesture.next(MascotExpression.thinking, random)) {
        case MascotBlink(twice: true):
          twice++;
        case MascotGlance(:final to):
          glances++;
          expect(to.dx.abs(), lessThanOrEqualTo(22));
          expect(to.dy.abs(), lessThanOrEqualTo(14));
        case _:
      }
    }
    expect(twice / draws, closeTo(0.2, 0.02));
    expect(glances / draws, closeTo(0.12, 0.02));
  });

  test('a glance moves the pupils out in 260 ms and back from 1.4 s', () {
    MascotPose at(int ms) => MascotPose.at(
      MascotExpression.thinking,
      full: false,
      time: Duration.zero,
      gesture: const MascotGlance(Offset(20, -10)),
      since: _ms * ms,
    );
    expect(at(0).glance, Offset.zero);
    expect(at(260).glance, const Offset(20, -10));
    expect(at(1400).glance, const Offset(20, -10));
    expect(at(1660).glance, Offset.zero);
  });

  test('each loop breathes about the feet within its spec, and comes round '
      'to the drawing', () {
    MascotPose at(MascotExpression expression, double seconds) => MascotPose.at(
      expression,
      full: true,
      time: Duration(microseconds: (seconds * 1e6).round()),
    );
    for (final (expression, period, width, height) in [
      (MascotExpression.thinking, 3.0, 1.012, 0.982),
      (MascotExpression.happy, 3.0, 1.012, 0.982),
      (MascotExpression.sad, 3.0, 1.012, 0.982),
      (MascotExpression.sleepy, 4.2, 1.02, 0.97),
    ]) {
      expect(at(expression, 0).height, 1, reason: '$expression');
      final deepest = at(expression, period / 2);
      expect(deepest.width, closeTo(width, 1e-9), reason: '$expression');
      expect(deepest.height, closeTo(height, 1e-9), reason: '$expression');
      expect(at(expression, period).height, closeTo(1, 1e-9));
    }
    final sleepy = at(MascotExpression.sleepy, 0);
    expect(sleepy.zzOpacity, 0);
    expect(at(MascotExpression.sleepy, 2.1).zzOpacity, 1);
  });
}
