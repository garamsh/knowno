import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/design/home_grass.dart';
import 'package:knowno/home/src/home_scene.dart';
import 'package:knowno/design/theme.dart';

Rect _rect(List<Object?> sides) {
  final [left, top, right, bottom] = sides.cast<num>();
  return Rect.fromLTRB(
    left.toDouble(),
    top.toDouble(),
    right.toDouble(),
    bottom.toDouble(),
  );
}

void _match(List<PlacedPlant> placed, Object? expected) {
  final rows = (expected! as List).cast<List<Object?>>();
  expect(
    [for (final (:item, :flip, root: _, scale: _) in placed) (item, flip)],
    [for (final [item, _, _, flip] in rows) (item, flip == 1)],
  );
  for (final (i, plant) in placed.indexed) {
    expect(plant.root.dx, closeTo(rows[i][1]! as num, 0.06));
    expect(plant.root.dy, closeTo(rows[i][2]! as num, 0.06));
  }
}

void main() {
  // supabase/fixtures/home-scene/grass.json, which the web's
  // home-grass-layout.test.ts reads too.
  for (final row in (jsonDecode(
    File('../supabase/fixtures/home-scene/grass.json').readAsStringSync(),
  ) as List).cast<Map<String, Object?>>()) {
    test('places the grass on ${row['name']}', () {
      final [width, height] = (row['ground']! as List).cast<num>();
      _match(placeRidge(width.toDouble()), row['ridge']);
      _match(
        placeGrass(
          Size(width.toDouble(), height.toDouble()),
          switch (row['days']) {
            final List<Object?> sides => _rect(sides),
            _ => null,
          },
          (row['clear']! as List).cast<List<Object?>>().map(_rect),
        ),
        row['plants'],
      );
    });
  }

  test('grows by the square root of its days, full at 60', () {
    expect([0, 15, 60, 90].map(grownBy), [0, 0.5, 1, 1]);
  });

  // supabase/fixtures/home-scene/grass-sizes.json, which the web's test reads
  // too. A young plant is 10 high, or whole where it is lower.
  for (final row in (jsonDecode(
    File('../supabase/fixtures/home-scene/grass-sizes.json').readAsStringSync(),
  ) as List).cast<Map<String, Object?>>()) {
    test('draws each plant at its size after ${row['days']} days', () {
      expect(plantSizes(row['days']! as int), [
        for (final size in (row['sizes']! as List).cast<num>())
          closeTo(size, 0.001),
      ]);
    });
  }

  group('the ground', () {
    const ground = Size(400, 299);
    final edge = GlobalKey();

    /// The ground as it is drawn, with a word 20 from its top.
    Future<ui.Image> draw(
      WidgetTester tester, {
      required int days,
      ValueListenable<double>? growing,
      Widget word = const SizedBox(),
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Align(
            alignment: Alignment.topLeft,
            child: RepaintBoundary(
              key: edge,
              child: ColoredBox(
                color: lightTheme.scaffoldBackgroundColor,
                child: SizedBox(
                  width: ground.width,
                  height: 64 + ground.height,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 64),
                    child: HomeGrass(
                      days: days,
                      growing: growing,
                      child: Align(alignment: Alignment.topLeft, child: word),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final boundary =
          edge.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      return (await tester.runAsync(boundary.toImage))!;
    }

    /// The colours drawn in [area].
    Future<Set<int>> colours(
      WidgetTester tester,
      ui.Image image,
      Rect area,
    ) async {
      final bytes = (await tester.runAsync(image.toByteData))!;
      return {
        for (var y = area.top.toInt(); y < area.bottom; y++)
          for (var x = area.left.toInt(); x < area.right; x++)
            bytes.getUint32((y * image.width + x) * 4),
      };
    }

    testWidgets('is as it was before any day, and the meadow later', (
      tester,
    ) async {
      final whole = Offset.zero & const Size(400, 363);
      final none = await draw(tester, days: 0);
      expect(await colours(tester, none, whole), hasLength(1));
      final some = await draw(tester, days: 60);
      expect((await colours(tester, some, whole)).length, greaterThan(8));
    });

    testWidgets('grows its last day from the grass of the day before', (
      tester,
    ) async {
      Future<List<int>> drawn(
        int days, [
        ValueListenable<double>? growing,
      ]) async {
        final image = await draw(tester, days: days, growing: growing);
        final bytes = (await tester.runAsync(image.toByteData))!;
        return bytes.buffer.asUint8List();
      }

      final before = await drawn(4);
      final after = await drawn(5);
      final growing = ValueNotifier(0.0);
      addTearDown(growing.dispose);
      expect(listEquals(await drawn(5, growing), before), isTrue);
      growing.value = 0.5;
      final between = await drawn(5, growing);
      expect(listEquals(between, before), isFalse);
      expect(listEquals(between, after), isFalse);
      growing.value = 1;
      expect(listEquals(await drawn(5, growing), after), isTrue);
    });

    testWidgets('draws no plant under the words marked with OffGrass', (
      tester,
    ) async {
      // Over plants below the crest, in the middle shade's reach alone.
      const word = Rect.fromLTRB(305, 84 + 10, 385, 84 + 25);
      Widget at(Widget Function(Widget) mark) => Padding(
        padding: EdgeInsets.only(left: word.left, top: word.top - 64),
        child: mark(SizedBox(width: word.width, height: word.height)),
      );
      final bare = await draw(tester, days: 60, word: at((child) => child));
      expect((await colours(tester, bare, word)).length, greaterThan(1));
      final off = await draw(
        tester,
        days: 60,
        word: at((child) => OffGrass(child: child)),
      );
      expect(await colours(tester, off, word), hasLength(1));
    });
  });

  testWidgets('the hill under the sky takes the plants on the ridge', (
    tester,
  ) async {
    homeSceneMoves = false;
    Future<void> pump(int grass, [ValueListenable<double>? growing]) =>
        tester.pumpWidget(
          MaterialApp(
            theme: lightTheme,
            home: HomeScene(
              clearance: SceneClearance(),
              grass: grass,
              growing: growing,
            ),
          ),
        );
    final scene = find.byWidgetPredicate(
      (widget) => widget.runtimeType.toString() == '_SceneBox',
    );
    final hill = lightTheme.extension<AppColors>()!.ground;
    await pump(0);
    expect(scene, paints..path(color: hill));
    await pump(60);
    expect(scene, isNot(paints..path(color: hill)));
    expect(
      scene,
      paints..path(color: hillColor(60, 1, Brightness.light, hill)),
    );
    // The last day grows on it, painted again as it does.
    final growing = ValueNotifier(0.0);
    addTearDown(growing.dispose);
    await pump(1, growing);
    expect(scene, paints..path(color: hill));
    growing.value = 1;
    await tester.pump();
    expect(scene, isNot(paints..path(color: hill)));
  });
}
