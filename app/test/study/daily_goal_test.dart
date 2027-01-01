import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/deck/deck.dart' show CardId;
import 'package:knowno/study/src/daily_goal.dart';
import 'package:knowno/study/src/rust/api/engine.dart' show Model;
import 'package:knowno/study/src/study_time.dart';

import 'fixtures.dart';

// The goal the app sets for a study day, on the shared fixture
// supabase/fixtures/study-day/goal.json, which
// web/src/features/study/__tests__/daily-goal.test.ts reads too, so the phone
// and the web set one goal. A run of equal days is written once, after its
// length.

/// [value] read as a value of the type asked for.
T _as<T>(Object? value) => switch (value) {
  final T typed => typed,
  _ => throw FormatException('expected $T, found $value'),
};

typedef _Json = Map<String, Object?>;

List<_Json> _cases(Object? value) =>
    _as<List<Object?>>(value).map(_as<_Json>).toList();

StudyDayTotal _day(_Json day) => (
  reviewMs: _as<int>(day['reviewMs']),
  reviews: _as<int>(day['reviews']),
  firstMs: _as<int>(day['firstMs']),
  firstAnswers: _as<int>(day['firstAnswers']),
  reviewCards: _as<int>(day['reviewCards']),
  firstMisses: _as<int>(day['firstMisses']),
  reviewMisses: _as<int>(day['reviewMisses']),
);

DueCounts _due(Object? value) {
  final due = _as<_Json>(value);
  return (
    today: _as<int>(due['today']),
    overdue: _as<int>(due['overdue']),
    week: _as<int>(due['week']),
  );
}

void main() {
  final fixture = _as<_Json>(
    jsonDecode(
      File('../supabase/fixtures/study-day/goal.json').readAsStringSync(),
    ),
  );

  group("the day's goal:", () {
    for (final spec in _cases(fixture['goals'])) {
      test(_as<String>(spec['name']), () {
        final goal = _as<_Json>(spec['goal']);
        expect(
          dailyGoalOf(
            [
              for (final [count, day] in _as<List<Object?>>(
                spec['days'],
              ).map(_as<List<Object?>>))
                for (var i = 0; i < _as<int>(count); i++) _day(_as<_Json>(day)),
            ],
            due: _due(spec['due']),
            unstarted: _as<int>(spec['unstarted']),
            reachedAll: _as<bool>(spec['reachedAll']),
            model: Model.values.byName(_as<String>(spec['model'])),
            kept: _as<int?>(spec['kept']),
          ),
          (
            cards: _as<int>(goal['cards']),
            minutes: _as<int?>(goal['minutes']),
            reviews: _as<int>(goal['reviews']),
            reviewsDue: _as<bool>(goal['reviewsDue']),
          ),
        );
      });
    }
  });

  group('the reviews a goal is counted from:', () {
    for (final spec in _cases(fixture['counts'])) {
      test(_as<String>(spec['name']), () {
        final offsets = _as<List<Object?>>(spec['offsets'])
            .map(_as<List<Object?>>)
            .toList();
        Duration offsetAt(DateTime instant) => Duration(
          hours: _as<int>(
            offsets
                .lastWhere(
                  (offset) => !instant.isBefore(
                    DateTime.parse(_as<String>(offset.first)),
                  ),
                )
                .last,
          ),
        );
        expect(
          dueCountsOf(
            {
              for (final [name, due] in _as<List<Object?>>(
                spec['cards'],
              ).map(_as<List<Object?>>))
                CardId(_as<String>(name)): dueAt(
                  DateTime.parse(_as<String>(due)),
                ),
            },
            start: DateTime.parse(_as<String>(spec['start'])),
            answered: {
              for (final name in _as<List<Object?>>(spec['answered']))
                CardId(_as<String>(name)),
            },
            before: {
              for (final [name, due] in _as<List<Object?>>(
                spec['before'],
              ).map(_as<List<Object?>>))
                CardId(_as<String>(name)): dueAt(
                  DateTime.parse(_as<String>(due)),
                ),
            },
            offsetAt: offsetAt,
          ),
          _due(spec['due']),
        );
      });
    }
  });
}
