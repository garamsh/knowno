import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/deck/deck.dart' show CardId, DatedCard;
import 'package:knowno/study/src/model.dart';
import 'package:knowno/study/src/queue.dart';
import 'package:knowno/study/src/rust/api/engine.dart' show Answer;
import 'package:knowno/study/src/scheduler.dart';
import 'package:knowno/study/src/study_order.dart';

// The order a session takes its cards in, on the shared fixture
// supabase/fixtures/study-day/order.json, which
// web/src/features/study/__tests__/study-order.test.ts reads too, so the phone
// and the web take the same cards. `early` is over all of a case's cards.

/// [value] read as a value of the type asked for.
T _as<T>(Object? value) => switch (value) {
  final T typed => typed,
  _ => throw FormatException('expected $T, found $value'),
};

typedef _Json = Map<String, Object?>;

DateTime _time(Object? value) => DateTime.parse(_as<String>(value));

void main() {
  // Today's list is the engine's.
  setUpAll(Scheduler.load);

  final fixture = _as<_Json>(
    jsonDecode(
      File('../supabase/fixtures/study-day/order.json').readAsStringSync(),
    ),
  );
  final day = StudyDay(
    start: _time(fixture['start']),
    end: _time(fixture['end']),
    newCardsLeft: 0,
    extra: const {},
  );

  for (final spec in _as<List<Object?>>(fixture['cases']).map(_as<_Json>)) {
    test(_as<String>(spec['name']), () {
      final given = _as<List<Object?>>(spec['cards']).map(_as<_Json>).toList();
      CardId idOf(_Json card) => CardId(_as<String>(card['id']));
      final cards = [
        for (final card in given)
          DatedCard(id: idOf(card), createdAt: _time(card['createdAt'])),
      ];
      final states = {
        for (final card in given)
          if (card['due'] != null)
            idOf(card): CardState(
              stability: 3,
              difficulty: 5,
              lastReview: _time(card['lastReview']),
              due: _time(card['due']),
            ),
      };
      final answers = [
        for (final card in given)
          for (final [at, known] in _as<List<Object?>>(
            card['answers'] ?? const <Object?>[],
          ).map(_as<List<Object?>>))
            (
              card: idOf(card),
              answer: _as<bool>(known) ? Answer.know : Answer.dontKnow,
              at: _time(at),
            ),
      ];
      final answered = {
        for (final answer in answers)
          if (!answer.at.isBefore(day.start)) answer.card,
      };
      List<String> names(List<DatedCard> cards) => [
        for (final card in cards) card.id.value,
      ];

      final order = studyOrder(cards, states, answered: answered, end: day.end);
      expect(names(order.cards), spec['first']);
      expect((order.fresh, order.backlog), (spec['fresh'], spec['backlog']));
      expect(
        names(
          earlyOrder(cards, {
            for (final card in given)
              if (card['recall'] case final double recall) idOf(card): recall,
          }, answered: answered),
        ),
        spec['early'],
      );
      expect(
        dueCount([for (final card in cards) card.id], states, answers, day),
        spec['due'],
      );
    });
  }

  for (final spec in _as<List<Object?>>(
    fixture['goalOrders'],
  ).map(_as<_Json>)) {
    test("the order the day's goal takes them in: ${spec['name']}", () {
      final head = _as<_Json>(spec['head']);
      expect(
        goalOrder(
          _as<List<Object?>>(spec['ordered']),
          fresh: _as<int>(spec['fresh']),
          head: (
            reviews: _as<int>(head['reviews']),
            fresh: _as<int>(head['fresh']),
          ),
        ),
        spec['expect'],
      );
    });
  }
}
