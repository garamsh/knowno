import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/deck/deck.dart' show CardId;
import 'package:knowno/study/src/exam_cards.dart';
import 'package:knowno/study/src/exam_goal.dart';
import 'package:knowno/study/src/model.dart';
import 'package:knowno/study/src/queue.dart' show studyDayStart;
import 'package:knowno/study/src/rust/api/engine.dart' show Model;
import 'package:knowno/study/src/study_time.dart';

// What an exam asks of the days until it, on the shared fixture
// supabase/fixtures/study-day/exam.json, which
// web/src/features/study/__tests__/exam-goal.test.ts reads too, so the phone
// and the web count it alike.

/// [value] read as a value of the type asked for.
T _as<T>(Object? value) => switch (value) {
  final T typed => typed,
  _ => throw FormatException('expected $T, found $value'),
};

typedef _Json = Map<String, Object?>;

StudyDayTotal _day(_Json day) => (
  reviewMs: _as<int>(day['reviewMs']),
  reviews: _as<int>(day['reviews']),
  firstMs: _as<int>(day['firstMs']),
  firstAnswers: _as<int>(day['firstAnswers']),
  reviewCards: _as<int>(day['reviewCards']),
  firstMisses: _as<int>(day['firstMisses']),
  reviewMisses: _as<int>(day['reviewMisses']),
);

void main() {
  final fixture = _as<_Json>(
    jsonDecode(
      File('../supabase/fixtures/study-day/exam.json').readAsStringSync(),
    ),
  );

  group('an exam:', () {
    for (final spec in _as<List<Object?>>(fixture['cases']).map(_as<_Json>)) {
      test(_as<String>(spec['name']), () {
        List<StudyDayTotal> daysOf(Object? runs) => [
          for (final [count, day] in _as<List<Object?>>(
            runs,
          ).map(_as<List<Object?>>))
            for (var i = 0; i < _as<int>(count); i++) _day(_as<_Json>(day)),
        ];
        final days = daysOf(spec['days']);
        final ExamCards cards = (
          unstarted: _as<int>(spec['unstarted']),
          started: [
            for (final group in _as<List<Object?>>(
              spec['started'],
            ).map(_as<_Json>))
              for (var i = 0; i < _as<int>(group['count']); i++)
                (
                  dueIn: _as<int>(group['dueIn']),
                  interval: _as<int>(group['interval']),
                ),
          ],
        );
        final daysLeft = _as<int>(spec['daysLeft']);
        final model = Model.values.byName(_as<String>(spec['model']));

        final plan = examPlanOf(
          days,
          daysLeft: daysLeft,
          cards: cards,
          model: model,
        );
        expect({
          'daysLeft': plan.daysLeft,
          'perDay': plan.perDay,
          'minutes': plan.minutes,
          'covers': plan.covers,
          'total': plan.total,
          'perDayForAll': plan.perDayForAll,
          'shortOfTime': plan.shortOfTime,
        }, spec['plan']);

        final day = examGoalOf(
          days,
          daysLeft: daysLeft,
          savedDaysLeft: _as<int>(spec['savedDaysLeft']),
          savedDays: daysOf(spec['savedDays'] ?? spec['days']),
          cards: cards,
          model: model,
        );
        expect({'reviews': day.reviews, 'fresh': day.fresh}, spec['day']);
      });
    }
  });

  group('the cards an exam counts:', () {
    for (final spec in _as<List<Object?>>(fixture['counts']).map(_as<_Json>)) {
      test(_as<String>(spec['name']), () {
        // The fixture's one zone keeps the same offset all year.
        expect(spec['timeZone'], 'Asia/Seoul');
        Duration seoul(DateTime _) => const Duration(hours: 9);
        DateTime at(Object? text) => DateTime.parse(_as<String>(text));
        final start = studyDayStart(at(spec['start']), seoul);
        final states = <CardId, CardState>{};
        for (final [id, last, due] in _as<List<Object?>>(
          spec['states'],
        ).map(_as<List<Object?>>)) {
          states[CardId(_as<String>(id))] = CardState(
            lastReview: at(last),
            due: at(due),
            stability: 1,
            difficulty: 1,
          );
        }
        final history = {
          for (final MapEntry(:key, :value) in _as<_Json>(
            spec['history'],
          ).entries)
            CardId(key): _as<List<Object?>>(value).map(at).toList(),
        };
        final before = {
          for (final MapEntry(:key, :value) in history.entries)
            if (value.where((time) => time.isBefore(start)).toList()
                case final earlier when earlier.isNotEmpty)
              key: earlier.reduce((a, b) => a.isAfter(b) ? a : b),
        };

        final cards = examCardsOf(
          [for (final id in _as<List<Object?>>(spec['cards'])) CardId('$id')],
          states: states,
          answeredToday: {
            for (final MapEntry(:key, :value) in history.entries)
              if (value.any((time) => !time.isBefore(start))) key,
          },
          answeredBefore: before,
          start: start,
          offsetAt: seoul,
        );
        final expected = _as<_Json>(spec['expect']);
        expect(cards.unstarted, expected['unstarted']);
        expect([
          for (final card in cards.started)
            {'dueIn': card.dueIn, 'interval': card.interval},
        ], expected['started']);
      });
    }
  });
}
