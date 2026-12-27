import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/design/theme.dart';
import 'package:knowno/home/src/home_scene.dart';

/// A part's name in tools/brand/home-scene/scene.svg: cloud1 as cloud-1.
String _name(ScenePart part) =>
    part.name.replaceFirstMapped(RegExp(r'\d'), (digit) => '-${digit[0]}');

void main() {
  // supabase/fixtures/home-scene/layout.json, which the web's
  // home-scene-layout.test.ts reads too.
  for (final row in (jsonDecode(
    File('../supabase/fixtures/home-scene/layout.json').readAsStringSync(),
  ) as List).cast<Map<String, Object?>>()) {
    test('places the scene on ${row['name']}', () {
      final [width, height] = (row['sky'] as List).cast<num>();
      final placed = placeScene(Size(width.toDouble(), height.toDouble()), [
        for (final box in (row['clear'] as List).cast<List<Object?>>())
          Rect.fromLTRB(
            (box[0]! as num).toDouble(),
            (box[1]! as num).toDouble(),
            (box[2]! as num).toDouble(),
            (box[3]! as num).toDouble(),
          ),
      ]);
      final expected = (row['parts'] as List).cast<Map<String, Object?>>();
      expect(
        [for (final (:part, origin: _, scale: _) in placed) _name(part)],
        [for (final part in expected) part['part']],
      );
      for (final (i, (part: _, :origin, :scale)) in placed.indexed) {
        expect(origin.dx, closeTo(expected[i]['x'] as num, 0.01));
        expect(origin.dy, closeTo(expected[i]['y'] as num, 0.01));
        expect(scale, closeTo(expected[i]['scale'] as num, 0.01));
      }
    });
  }

  group('the scene', () {
    setUp(() => homeSceneMoves = true);
    tearDown(() => homeSceneMoves = false);

    Future<void> pump(
      WidgetTester tester, {
      bool still = false,
      bool shown = true,
      Widget? over,
      SceneClearance? clearance,
    }) => tester.pumpWidget(
      MaterialApp(
        theme: lightTheme,
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: still),
          child: TickerMode(
            enabled: shown,
            child: Center(
              child: SizedBox(
                width: 400,
                height: 413,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: HomeScene(
                        clearance: clearance ?? SceneClearance(),
                      ),
                    ),
                    ?over,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    testWidgets('moves, and stands still under reduce motion, while its tab or '
        'route is not shown, and while the app is not in the foreground', (
      tester,
    ) async {
      await pump(tester);
      await tester.pump(const Duration(seconds: 1));
      expect(tester.hasRunningAnimations, isTrue);

      await pump(tester, still: true);
      await tester.pump();
      expect(tester.hasRunningAnimations, isFalse);

      await pump(tester);
      await tester.pump();
      expect(tester.hasRunningAnimations, isTrue);
      await pump(tester, shown: false);
      await tester.pump();
      expect(tester.hasRunningAnimations, isFalse);

      await pump(tester);
      await tester.pump();
      expect(tester.hasRunningAnimations, isTrue);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect(tester.hasRunningAnimations, isFalse);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(tester.hasRunningAnimations, isTrue);
    });

    testWidgets('is drawn at most ten times a second as it moves', (
      tester,
    ) async {
      await pump(tester);
      final scene = tester.renderObject(
        find.descendant(
          of: find.byType(HomeScene),
          matching: find.byWidgetPredicate(
            (widget) => widget is LeafRenderObjectWidget,
          ),
        ),
      );
      final drawn = <Object?>{};
      for (var frame = 0; frame < 60; frame++) {
        await tester.pump(const Duration(microseconds: 16667));
        final layer = scene.debugLayer!.firstChild! as PictureLayer;
        drawn.add(layer.picture);
      }
      expect(drawn.length, inInclusiveRange(9, 11));
    });

    testWidgets('leaves out a cloud words grow over, and draws it again once '
        'they are gone', (tester) async {
      homeSceneMoves = false;
      final clearance = SceneClearance();
      addTearDown(clearance.dispose);
      Widget words(double width) => Positioned(
        left: 0,
        top: 96,
        child: KeepClear(
          clearance: clearance,
          child: SizedBox(width: width, height: 40),
        ),
      );
      final scene = find.byType(HomeScene);
      // Cloud 1's middle, clear where no cloud is drawn.
      Future<Color> atCloud() =>
          _colourAt(tester, scene, const Offset(30, 115));

      const cloud = Color(0xFF6F8CF0);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pump(tester, clearance: clearance);
      expect(await atCloud(), cloud);
      await pump(tester, clearance: clearance, over: words(200));
      expect(await atCloud(), const Color(0x00000000));
      await pump(tester, clearance: clearance);
      expect(await atCloud(), cloud);
    });

    testWidgets('is not read by a screen reader', (tester) async {
      final semantics = tester.ensureSemantics();
      await pump(tester);
      expect(
        find.semantics.descendant(
          of: find.semantics.byPredicate((_) => true),
          matching: find.semantics.byPredicate(
            (node) => node.label.isNotEmpty || node.value.isNotEmpty,
          ),
        ),
        findsNothing,
      );
      semantics.dispose();
    });
  });
}

/// The colour [layer], a repaint boundary, is painted at [at], in its own
/// logical pixels.
Future<Color> _colourAt(WidgetTester tester, Finder layer, Offset at) async {
  final colour = await tester.runAsync(() async {
    final image = await captureImage(tester.element(layer));
    final bytes = (await image.toByteData())!;
    final byte = (at.dy.toInt() * image.width + at.dx.toInt()) * 4;
    image.dispose();
    return Color.fromARGB(
      bytes.getUint8(byte + 3),
      bytes.getUint8(byte),
      bytes.getUint8(byte + 1),
      bytes.getUint8(byte + 2),
    );
  });
  return colour!;
}
