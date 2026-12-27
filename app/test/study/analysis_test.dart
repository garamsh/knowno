import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/deck/deck.dart';
import 'package:knowno/study/src/analysis.dart';
import 'package:knowno/study/src/model.dart';
import 'package:knowno/study/src/overview.dart';
import 'package:knowno/study/src/rust/api/engine.dart' show Answer;

/// Asia/Seoul, which the fixture's times and dates are in.
Duration _seoul(DateTime _) => const Duration(hours: 9);

/// The case's time zone: the hours from UTC its 'offsets' give from each
/// instant on, or Seoul's where it names none.
Duration Function(DateTime) _zoneOf(_Json spec) {
  if (spec['offsets'] == null) return _seoul;
  final from = [
    for (final [at as String, hours as int]
        in (spec['offsets']! as List<Object?>).cast<List<Object?>>())
      (DateTime.parse(at), Duration(hours: hours)),
  ];
  return (instant) => from.lastWhere((step) => !instant.isBefore(step.$1)).$2;
}

typedef _Json = Map<String, Object?>;

List<_Json> _list(Object? value) => (value! as List<Object?>).cast<_Json>();

String _date(DateTime date) => date.toIso8601String().substring(0, 10);

List<AnalysisCard> _cards(_Json spec) => [
  for (final card in _list(spec['cards']))
    for (var n = 1; n <= (card['count'] as int? ?? 1); n++)
      (
        id: CardId(
          card['count'] == null ? '${card['id']}' : '${card['id']}-$n',
        ),
        deck: DeckId('${card['deck']}'),
        progress: CardProgress.values.byName(
          card['progress'] == 'fresh' ? 'fresh' : '${card['progress']}',
        ),
        recall: (card['recall'] as num?)?.toDouble(),
        due: card['due'] == null ? null : DateTime.parse('${card['due']}'),
      ),
];

List<StoredAnswer> _answers(_Json spec) => [
  for (final series in _list(spec['series']))
    for (final (day, letter) in '${series['answers']}'.split('').indexed)
      if (letter != '.')
        (
          card: CardId('${series['card']}'),
          answer: letter == 'k' ? Answer.know : Answer.dontKnow,
          at: DateTime.parse('${series['from']}T12:00:00+09:00')
              .add(Duration(days: day)),
          duration: const Duration(seconds: 5),
        ),
  for (final answer in _list(spec['answers']))
    (
      card: CardId('${answer['card']}'),
      answer: answer['know']! as bool ? Answer.know : Answer.dontKnow,
      at: DateTime.parse('${answer['at']}'),
      duration: Duration(seconds: answer['seconds']! as int),
    ),
];

void main() {
  final fixture = jsonDecode(
    File('../supabase/fixtures/study-day/analysis.json').readAsStringSync(),
  ) as _Json;

  for (final spec in _list(fixture['cases'])) {
    test('${spec['name']}: the shared fixture', () {
      final analysis = Analysis.of(
        _cards(spec),
        _answers(spec),
        DateTime.parse('${spec['now']}'),
        offsetAt: _zoneOf(spec),
      );
      final expected = spec['expect']! as _Json;
      final suggestion = analysis.suggestion;

      expect({
        'stuck': [
          for (final note in analysis.stuck)
            {
              'deck': note.deck.value,
              'reviews': note.reviews,
              'known': note.known,
            },
        ],
        'judged': analysis.judged,
        'wrong': [
          for (final card in analysis.wrong)
            {
              'card': card.card.value,
              'days': card.days,
              'last': _date(card.last.toUtc().add(const Duration(hours: 9))),
            },
        ],
        'remembered': analysis.remembered,
        'reviewed': analysis.reviewed,
        'mastered': analysis.mastered,
        'learning': analysis.learning,
        'fresh': analysis.fresh,
        'fading': analysis.fading,
        'upcoming': [for (final day in analysis.upcoming) day.cards],
        'studied': {
          for (final date in (expected['studied']! as _Json).keys)
            if (analysis.studied[DateTime.parse('${date}T00:00:00Z')]
                case final day?)
              date: {'cards': day.cards, 'seconds': day.time.inSeconds},
        },
        'weekSeconds': analysis.weekTime.inSeconds,
        'lastWeekSeconds': analysis.lastWeekTime?.inSeconds,
        'firstAnswer': analysis.firstAnswer == null
            ? null
            : _date(analysis.firstAnswer!),
        'firstWeek': analysis.firstWeek,
        'suggestion': suggestion == null
            ? null
            : {
                'stuck': suggestion.stuck?.value,
                'busy': suggestion.busy == null
                    ? null
                    : _date(suggestion.busy!),
              },
      }, expected);
    });
  }
}
