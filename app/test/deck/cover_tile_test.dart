import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/deck/deck.dart';

import '../design/harness.dart';

const _side = 240.0;

/// The cover's pixels as [tester] painted it, one number each.
Future<List<int>> _pixels(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.descendant(
      of: find.byType(CoverTile),
      matching: find.byType(RepaintBoundary),
    ),
  );
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage();
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    return data!;
  });
  return bytes!.buffer.asUint32List();
}

Future<void> _pump(
  WidgetTester tester,
  Cover cover,
  double painted, {
  double? from,
  ThemeMode themeMode = ThemeMode.light,
  bool disableAnimations = false,
  bool settle = true,
}) => pumpComponent(
  tester,
  CoverTile(cover: cover, painted: painted, size: _side, from: from),
  themeMode: themeMode,
  disableAnimations: disableAnimations,
  settle: settle,
);

/// How much of the drawing is painted in [pixels]: of those that differ
/// between [none] and [all], the share that are as in [all].
double _share(List<int> pixels, List<int> none, List<int> all) {
  var (drawing, painted) = (0, 0);
  for (var i = 0; i < pixels.length; i++) {
    if (none[i] == all[i]) continue;
    drawing++;
    if (pixels[i] == all[i]) painted++;
  }
  return painted / drawing;
}

void main() {
  for (final themeMode in themeModes.keys) {
    testWidgets(
      'every cover is painted over the share of its area it is given, in ${themeMode.name}',
      (tester) async {
        for (final cover in Cover.values) {
          await _pump(tester, cover, 0, themeMode: themeMode);
          final none = await _pixels(tester);
          await _pump(tester, cover, 1, themeMode: themeMode);
          final all = await _pixels(tester);
          // The drawing is a part of the square worth measuring.
          expect([
            for (final (i, pixel) in all.indexed)
              if (pixel != none[i]) i,
          ], hasLength(greaterThan(_side * _side ~/ 8)));
          for (final share in [0.08, 0.24, 0.5, 0.92]) {
            await _pump(tester, cover, share, themeMode: themeMode);
            expect(
              _share(await _pixels(tester), none, all),
              // The cut's place is stored at each twentieth, and read off a
              // straight line between two.
              closeTo(share, 0.03),
              reason: '${cover.key} at $share',
            );
          }
        }
      },
    );
  }

  testWidgets('a cover is not read by a screen reader', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, Cover.teapot, 0.5);
    expect(
      find.descendant(
        of: find.byType(CoverTile),
        matching: find.byType(ExcludeSemantics),
      ),
      findsOneWidget,
    );
    semantics.dispose();
  });

  group('the paint', () {
    late List<int> none;
    late List<int> all;

    Future<double> shown(WidgetTester tester) async =>
        _share(await _pixels(tester), none, all);

    Future<void> prepare(WidgetTester tester) async {
      await _pump(tester, Cover.teapot, 0);
      none = await _pixels(tester);
      await _pump(tester, Cover.teapot, 1);
      all = await _pixels(tester);
      await tester.pumpWidget(const SizedBox());
    }

    testWidgets('spreads once from an earlier smaller share, within 0.6 s', (
      tester,
    ) async {
      await prepare(tester);
      await _pump(tester, Cover.teapot, 0.8, from: 0.2, settle: false);
      expect(await shown(tester), closeTo(0.2, 0.02));
      await tester.pump(const Duration(milliseconds: 200));
      expect(await shown(tester), inExclusiveRange(0.25, 0.78));
      await tester.pump(const Duration(milliseconds: 400));
      expect(await shown(tester), closeTo(0.8, 0.02));
      expect(tester.hasRunningAnimations, isFalse);
      // The same share built again does not spread again; a later one does.
      await _pump(tester, Cover.teapot, 0.8, from: 0.2, settle: false);
      expect(tester.hasRunningAnimations, isFalse);
      await _pump(tester, Cover.teapot, 0.9, from: 0.8, settle: false);
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pumpAndSettle();
      expect(await shown(tester), closeTo(0.9, 0.02));
    });

    testWidgets(
      'changes at once from a larger share, under reduce motion, and without an earlier share',
      (tester) async {
        await prepare(tester);
        for (final (from, still) in [
          (0.9, false),
          (0.1, true),
          (null, false),
        ]) {
          await tester.pumpWidget(const SizedBox());
          await _pump(
            tester,
            Cover.teapot,
            0.4,
            from: from,
            disableAnimations: still,
            settle: false,
          );
          expect(tester.hasRunningAnimations, isFalse, reason: '$from');
          expect(await shown(tester), closeTo(0.4, 0.02), reason: '$from');
        }
        await _pump(tester, Cover.teapot, 0.6, settle: false);
        expect(await shown(tester), closeTo(0.6, 0.02));
      },
    );
  });
}
