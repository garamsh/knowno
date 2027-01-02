import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/design/mascot_play.dart';

Offset _at(Object? point) {
  final [x, y] = (point! as List).cast<num>();
  return Offset(x.toDouble(), y.toDouble());
}

void main() {
  // supabase/fixtures/mascot-play/play.json, which the web's
  // mascot-play.test.ts reads too.
  for (final row in (jsonDecode(
    File('../supabase/fixtures/mascot-play/play.json').readAsStringSync(),
  ) as List).cast<Map<String, Object?>>()) {
    test('${row['name']}', () {
      final play = MascotPlay(
        MascotPlayer.values.byName(row['player'] as String? ?? 'thinking'),
      );
      for (final step in (row['steps']! as List).cast<Map<String, Object?>>()) {
        if (step['follow'] case final at?) {
          play.follow(_at(at));
        } else if (step['press'] case final at?) {
          play.press(_at(at));
        } else if (step['release'] case final how?) {
          play.release(tap: how == 'lifted');
        } else {
          for (var i = 0; i < (step['frames']! as int); i++) {
            play.step(1 / 60);
          }
          final pose = play.pose;
          final expected = step['pose']! as Map<String, Object?>;
          expect(pose.mood.name, expected['mood']);
          for (final (name, value) in [
            ('width', pose.width),
            ('height', pose.height),
            ('lean', pose.lean),
            ('rise', pose.rise),
          ]) {
            expect(value, closeTo(expected[name]! as num, 0.002), reason: name);
          }
          for (final (name, value) in [
            ('left', pose.left),
            ('right', pose.right),
            ('face', pose.face),
          ]) {
            expect(
              value,
              within(distance: 0.002, from: _at(expected[name])),
              reason: name,
            );
          }
        }
      }
    });
  }

  test('quick taps neither throw it ever higher nor tip it over', () {
    for (final player in MascotPlayer.values) {
      final play = MascotPlay(player);
      var highest = 0.0;
      var farthest = 0.0;
      for (var tap = 0; tap < 60; tap++) {
        play
          ..press(const Offset(512, 500))
          ..step(1 / 60)
          ..release();
        for (var frame = 0; frame < 2 + tap % 7; frame++) {
          play.step(1 / 60);
          highest = math.min(highest, play.pose.rise);
          farthest = math.max(farthest, play.pose.lean.abs());
        }
      }
      expect(highest, greaterThan(-200), reason: player.name);
      expect(farthest, lessThan(35), reason: player.name);
      expect(play.settled, isFalse, reason: player.name);
      for (var frame = 0; frame < 60 * 6; frame++) {
        play.step(1 / 60);
      }
      expect(play.settled, isTrue, reason: player.name);
    }
  });
}
