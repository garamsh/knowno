import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/design/app_icon.dart';

void main() {
  const red = Color(0xFFFF0000);

  /// The colours [icon] is drawn in at eight pixels a unit, each with how many
  /// pixels it fills; a pixel an edge covers in part is left out unless
  /// [edges].
  Future<Map<Color, int>> colours(
    WidgetTester tester,
    Widget icon, {
    bool edges = false,
  }) async {
    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: RepaintBoundary(key: key, child: icon),
        ),
      ),
    );
    final counts = <Color, int>{};
    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 8);
      final data = (await image.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      ))!;
      image.dispose();
      for (var i = 0; i < data.lengthInBytes; i += 4) {
        final alpha = data.getUint8(i + 3);
        if (alpha == 0 || alpha < 255 && !edges) continue;
        final colour = Color.fromARGB(
          alpha,
          data.getUint8(i),
          data.getUint8(i + 1),
          data.getUint8(i + 2),
        );
        counts[colour] = (counts[colour] ?? 0) + 1;
      }
    });
    // Where two shapes meet, their blend fills few pixels.
    return {
      for (final MapEntry(:key, :value) in counts.entries)
        if (value > 100) key: value,
    };
  }

  testWidgets('a picture icon is drawn in its own colours and a tool icon in '
      "the icon theme's", (tester) async {
    Widget themed(AppGlyph glyph) => IconTheme(
      data: const IconThemeData(color: red, size: 24),
      child: AppIcon(glyph),
    );
    expect((await colours(tester, themed(AppGlyph.cardKnown))).keys, {
      const Color(0xFFF2B84B),
      const Color(0xFF3F9A6B),
    });
    expect((await colours(tester, themed(AppGlyph.plus))).keys, {red});
  });

  testWidgets('every icon given a colour is drawn in it alone', (tester) async {
    for (final glyph in AppGlyph.values) {
      final drawn = await colours(tester, AppIcon(glyph, size: 24, color: red));
      expect(drawn.keys, {red}, reason: glyph.name);
    }
  });

  testWidgets("the whites of home's eyes stay open in one colour", (
    tester,
  ) async {
    final drawn = await colours(
      tester,
      const AppIcon(AppGlyph.home, size: 24, color: red),
    );
    final own = await colours(tester, const AppIcon(AppGlyph.home, size: 24));
    expect(own.keys, contains(const Color(0xFFFFFFFF)));
    final whites = own[const Color(0xFFFFFFFF)]!;
    final all = own.values.reduce((a, b) => a + b);
    expect(drawn[red], closeTo(all - whites, all * 0.03));
  });

  testWidgets('a see-through colour is one tone where shapes overlap', (
    tester,
  ) async {
    final drawn = await colours(
      tester,
      AppIcon(AppGlyph.camera, size: 24, color: red.withValues(alpha: 0.5)),
      edges: true,
    );
    // Overlapping shapes would add up to 192.
    expect(
      drawn.keys.map((colour) => (colour.a * 255).round()).reduce(math.max),
      128,
    );
  });

  testWidgets('it takes the size asked for, or the icon theme\'s, and keeps it '
      'in a larger box', (tester) async {
    final painted = find.descendant(
      of: find.byType(AppIcon),
      matching: find.byType(CustomPaint),
    );
    Future<Size> sizeOf(Widget icon) async {
      await tester.pumpWidget(MaterialApp(home: Center(child: icon)));
      return tester.getSize(painted);
    }

    expect(
      await sizeOf(const AppIcon(AppGlyph.plus, size: 14)),
      const Size.square(14),
    );
    expect(
      await sizeOf(
        const IconTheme(
          data: IconThemeData(size: 18),
          child: AppIcon(AppGlyph.plus),
        ),
      ),
      const Size.square(18),
    );
    expect(
      await sizeOf(
        const SizedBox.square(
          dimension: 48,
          child: AppIcon(AppGlyph.plus, size: 20),
        ),
      ),
      const Size.square(20),
    );
  });

  testWidgets('reading alone turns, and not under reduce motion', (
    tester,
  ) async {
    iconsTurn = true;
    addTearDown(() => iconsTurn = false);
    Future<bool> turns(AppGlyph glyph, {bool still = false}) async {
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(disableAnimations: still),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: AppIcon(glyph, size: 24, color: red),
          ),
        ),
      );
      return tester.hasRunningAnimations;
    }

    expect(await turns(AppGlyph.reading), isTrue);
    expect(await turns(AppGlyph.reading, still: true), isFalse);
    expect(await turns(AppGlyph.rotate), isFalse);
  });

  testWidgets('it carries no name of its own', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: IconButton(
          onPressed: () {},
          tooltip: 'Add',
          icon: const AppIcon(AppGlyph.plus),
        ),
      ),
    );
    expect(
      tester.getSemantics(find.byType(IconButton)),
      isSemantics(isButton: true, tooltip: 'Add', label: ''),
    );
  });
}
