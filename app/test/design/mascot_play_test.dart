import 'dart:convert';
import 'dart:io';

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
      final play = MascotPlay();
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
}
