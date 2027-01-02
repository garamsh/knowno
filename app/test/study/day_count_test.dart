import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/deck/deck.dart' show CardId;
import 'package:knowno/study/src/day_count.dart';
import 'package:knowno/study/src/rust/api/engine.dart' show Answer;

void main() {
  final cases =
      (jsonDecode(
            File('../supabase/fixtures/study-day/count.json')
                .readAsStringSync(),
          ) as Map<String, dynamic>)['cases']
          as List<dynamic>;

  for (final given in cases.cast<Map<String, dynamic>>()) {
    test(given['name'] as String, () {
      final count = dayCountOf([
        for (final [String card, String answer]
            in (given['answers'] as List<dynamic>).cast<List<dynamic>>())
          (card: CardId(card), answer: Answer.values.byName(answer)),
      ]);

      expect(
        {for (final card in count.drawn) card.value},
        {...(given['drawn'] as List<dynamic>)},
      );
      expect(
        {for (final card in count.finished) card.value},
        {...(given['finished'] as List<dynamic>)},
      );
      expect(
        holdsMissed(
          drawn: count.drawn.length,
          finished: count.finished.length,
          goal: given['goal'] as int,
          filled: given['filled'] as bool,
        ),
        given['holds'],
      );
    });
  }
}
