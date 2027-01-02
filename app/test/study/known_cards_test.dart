import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/deck/deck.dart' show CardId;
import 'package:knowno/study/src/day_count.dart';
import 'package:knowno/study/src/rust/api/engine.dart' show Answer;

// supabase/fixtures/study-day/known.json, which the web's known-cards.test.ts
// reads too.

void main() {
  final cases =
      (jsonDecode(
            File('../supabase/fixtures/study-day/known.json')
                .readAsStringSync(),
          ) as Map<String, dynamic>)['cases']
          as List<dynamic>;
  final start = DateTime.utc(2026, 10, 14, 4);
  final end = start.add(const Duration(days: 1));
  const hour = Duration(hours: 1);
  final answered = {'before': start.subtract(hour), 'today': start.add(hour)};
  // "tomorrow" is the first instant after the day.
  final dueAt = {
    'overdue': start.subtract(hour),
    'today': end.subtract(const Duration(seconds: 1)),
    'tomorrow': end,
    'later': end.add(const Duration(days: 3)),
  };

  for (final given in cases.cast<Map<String, dynamic>>()) {
    test(given['name'] as String, () {
      final known = knownCardsOf(
        [for (final card in given['cards'] as List) CardId(card as String)],
        latest: {
          for (final MapEntry(:key, :value)
              in (given['latest'] as Map<String, dynamic>).entries)
            CardId(key): (
              answer: Answer.values.byName((value as List)[0] as String),
              at: answered[value[1]]!,
            ),
        },
        due: {
          for (final MapEntry(:key, :value)
              in (given['due'] as Map<String, dynamic>).entries)
            CardId(key): dueAt[value]!,
        },
        start: start,
        end: end,
      );

      expect(
        {for (final card in known) card.value},
        {...given['known'] as List},
      );
    });
  }
}
