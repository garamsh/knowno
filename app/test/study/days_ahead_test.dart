import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/deck/deck.dart' show CardId;
import 'package:knowno/study/src/days_ahead.dart';
import 'package:knowno/study/src/model.dart';
import 'package:knowno/study/src/queue.dart' show studyDayStart;
import 'package:knowno/study/src/rust/api/engine.dart' show Model;
import 'package:knowno/study/src/scheduler.dart';

typedef _Json = Map<String, Object?>;

List<_Json> _list(Object? value) => (value! as List<Object?>).cast<_Json>();

/// The case's time zone: the hours from UTC its 'offsets' give from each
/// instant on, or Seoul's where it names none.
Duration Function(DateTime) _zoneOf(_Json spec) {
  if (spec['offsets'] == null) return (_) => const Duration(hours: 9);
  final from = [
    for (final [at as String, hours as int]
        in (spec['offsets']! as List<Object?>).cast<List<Object?>>())
      (DateTime.parse(at), Duration(hours: hours)),
  ];
  return (instant) => from.lastWhere((step) => !instant.isBefore(step.$1)).$2;
}

void main() {
  late Scheduler scheduler;
  setUpAll(() async => scheduler = await Scheduler.load());

  // web/src/features/study/__tests__/days-ahead.test.ts reads the same cases.
  final fixture = jsonDecode(
    File('../supabase/fixtures/study-day/ahead.json').readAsStringSync(),
  ) as _Json;
  for (final spec in _list(fixture['cases'])) {
    test('${spec['name']}: the shared fixture', () async {
      final states = <CardId, CardState>{};
      final left = <CardId>{};
      final theirs = <CardId>{};
      for (final (index, group) in _list(spec['cards']).indexed) {
        final [slow, fast, difficulty] = (group['memory']! as List<Object?>)
            .cast<num?>();
        for (var n = 0; n < (group['count']! as int); n++) {
          final id = CardId('$index-${'$n'.padLeft(3, '0')}');
          states[id] = CardState(
            stability: slow!.toDouble(),
            stabilityFast: fast?.toDouble(),
            difficulty: difficulty!.toDouble(),
            lastReview: DateTime.parse('${group['last']}'),
            due: DateTime.parse('${group['due']}'),
          );
          if (group['left'] == true) left.add(id);
          if (group['exam'] == true) theirs.add(id);
        }
      }

      // Of the cards answered today, the `reviewed` first were due as it
      // started, and the rest were started in it.
      final now = DateTime.parse('${spec['now']}');
      final start = studyDayStart(now, _zoneOf(spec));
      final answered = [
        for (final MapEntry(key: id, value: state) in states.entries)
          if (!state.lastReview.isBefore(start)) id,
      ];
      final reviewed = spec['reviewed']! as int;
      final exam = spec['exam'] as _Json?;
      final head = exam?['head'] as _Json?;

      final ahead = await daysAhead(
        scheduler,
        states: states,
        left: left,
        before: {
          for (final id in answered.take(reviewed))
            id: CardState(
              stability: states[id]!.stability,
              stabilityFast: states[id]!.stabilityFast,
              difficulty: states[id]!.difficulty,
              lastReview: start,
              due: start,
            ),
        },
        startedToday: answered.length - reviewed,
        unstarted: spec['unstarted'] as int? ?? 0,
        days: [
          for (final day in _list(spec['days']))
            for (var n = 0; n < (day['count']! as int); n++)
              (
                reviewMs: day['reviewMs']! as int,
                reviews: day['reviews']! as int,
                firstMs: day['firstMs']! as int,
                firstAnswers: day['firstAnswers']! as int,
                reviewCards: day['reviewCards']! as int,
                firstMisses: day['firstMisses']! as int,
                reviewMisses: day['reviewMisses']! as int,
              ),
        ],
        model: spec['model'] == 'fsrs6' ? Model.fsrs6 : Model.fsrs7,
        now: now,
        offsetAt: _zoneOf(spec),
        studyMinutes: spec['studyMinutes'] as int?,
        exam: exam == null
            ? null
            : (
                on: (
                  deckIds: const {},
                  daysLeft: exam['daysLeft']! as int,
                  savedDaysLeft: exam['savedDaysLeft']! as int,
                  savedDays: const [],
                ),
                cards: theirs,
                unstarted: exam['unstarted']! as int,
                head: (
                  reviews: head!['reviews']! as int,
                  fresh: head['fresh']! as int,
                ),
              ),
      );

      expect(ahead, spec['expect']);
    });
  }
}
