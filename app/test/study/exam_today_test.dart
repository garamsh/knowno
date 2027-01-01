import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/deck/deck.dart' show CardId, DeckId;
import 'package:knowno/study/src/exam_today.dart';
import 'package:knowno/study/src/model.dart';
import 'package:knowno/study/src/rust/api/engine.dart' show Model;
import 'package:knowno/study/src/scheduler.dart';
import 'package:knowno/study/src/study_order.dart';

typedef _Json = Map<String, Object?>;

List<_Json> _list(Object? value) => (value! as List<Object?>).cast<_Json>();

List<String> _strings(Object? value) =>
    (value! as List<Object?>).cast<String>();

({int reviews, int fresh}) _head(Object? value) {
  final head = value! as _Json;
  return (reviews: head['reviews']! as int, fresh: head['fresh']! as int);
}

void main() {
  // The day's goal asks the engine what an answer takes.
  setUpAll(Scheduler.load);

  // web/src/features/study/__tests__/exam-today.test.ts reads the same cases.
  final fixture = jsonDecode(
    File('../supabase/fixtures/study-day/exam-today.json').readAsStringSync(),
  ) as _Json;
  final start = DateTime.parse('${fixture['start']}').toUtc();
  Duration zone(DateTime _) => Duration(hours: fixture['offsetHours']! as int);

  for (final spec in _list(fixture['cases'])) {
    test('${spec['name']}', () {
      final chosen = <CardId>[];
      final states = <CardId, CardState>{};
      final answered = <CardId>{};
      final before = <CardId, DateTime>{};
      for (final card in _list(spec['cards'])) {
        final id = CardId('${card['id']}');
        chosen.add(id);
        if (card['due'] != null) {
          states[id] = CardState(
            stability: 5,
            difficulty: 5,
            lastReview: DateTime.parse('${card['lastReview']}').toUtc(),
            due: DateTime.parse('${card['due']}').toUtc(),
          );
        }
        if (card['answers'] == null) continue;
        for (final at in _strings(card['answers'])) {
          final time = DateTime.parse(at).toUtc();
          if (time.isBefore(start)) {
            before[id] = time;
          } else {
            answered.add(id);
          }
        }
      }
      final daysLeft = spec['daysLeft']! as int;

      final day = examDayOf(
        (
          deckIds: {const DeckId('d')},
          daysLeft: daysLeft,
          savedDaysLeft: daysLeft,
          savedDays: const [],
        ),
        chosen: chosen,
        states: states,
        answered: answered,
        answeredBefore: before,
        start: start,
        days: const [],
        model: Model.fsrs7,
        kept: spec['kept'] as int?,
        most: spec['most']! as int,
        offsetAt: zone,
      );

      final want = spec['expect']! as _Json;
      expect(
        (day.goal.cards, day.goal.reviews, day.due, day.head),
        (want['cards'], want['reviews'], want['due'], _head(want['head'])),
      );
    });
  }

  for (final spec in _list(fixture['orders'])) {
    test('${spec['name']}', () {
      final chosen = _strings(spec['chosen']);
      expect(
        examOrder(
          _strings(spec['ordered']),
          fresh: spec['fresh']! as int,
          head: _head(spec['head']),
          chosen: chosen.contains,
        ),
        _strings(spec['expect']),
      );
    });
  }
}
