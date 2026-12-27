import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/database/database.dart';
import 'package:knowno/study/src/model.dart';
import 'package:knowno/study/src/queue.dart';
import 'package:knowno/study/src/scheduler.dart';

import 'fixtures.dart';

/// UTC as the device's time zone.
Duration _utc(DateTime _) => Duration.zero;

/// Five hours into the study day of 14 October.
final _morning = DateTime.utc(2026, 10, 14, 9);

/// The last second of the same study day.
final _night = DateTime.utc(2026, 10, 15, 3, 59, 59);

final _six = [ScheduleModelRow(since: DateTime.utc(1970), model: 6)];

ReviewRow _review(String id, String rating, DateTime at) => ReviewRow(
  id: id,
  cardId: 'card',
  rating: rating,
  reviewedAt: at,
  durationMs: 1,
  fuzzFactor: 0,
  updatedAt: at,
  dirty: false,
);

void main() {
  late Scheduler scheduler;
  setUpAll(() async => scheduler = await Scheduler.load());

  for (final (name, models) in [
    ('FSRS-7', const <ScheduleModelRow>[]),
    ('FSRS-6', _six),
  ]) {
    test(
      'a card known today is not selected again today under $name',
      () async {
        final card = textCard('card', createdAt: DateTime.utc(2026, 9, 1));
        final day = StudyDay(
          start: studyDayStart(_morning, _utc),
          end: studyDayEnd(studyDayStart(_morning, _utc), _utc),
          newCardsLeft: 20,
          extra: const {},
        );
        List<Object?> selected(CardState state) =>
            selectQueue([card], {card.id: state}, day).cards;

        final weeksAgo = _morning.subtract(const Duration(days: 20));
        for (final before in [
          <ReviewRow>[],
          [_review('a', 'again', _morning)],
          [
            for (final (index, rating) in [
              'good',
              'again',
              'again',
              'again',
            ].indexed)
              _review('$index', rating, weeksAgo.add(Duration(days: index))),
            _review('a', 'again', _morning),
          ],
        ]) {
          final state = await scheduler.fold([
            ...before,
            _review('known', 'good', _night),
          ], models);
          expect(selected(state!), isEmpty, reason: '${before.length} before');
        }
        // Control: a card due within the day is selected.
        expect(selected(dueAt(_night.subtract(const Duration(hours: 2)))), [
          card,
        ]);
      },
    );
  }

  test('answers of one moment fold alike in whatever order they are '
      'given', () async {
    final a = _review('a', 'good', _morning);
    final b = _review('b', 'again', _morning);

    expect(
      await scheduler.fold([a, b], const []),
      await scheduler.fold([b, a], const []),
    );
    // Control: which comes first counts, so it is the ids that settle it.
    expect(
      await scheduler.fold([a, b], const []),
      isNot(
        await scheduler.fold([_review('c', 'good', _morning), b], const []),
      ),
    );
  });

  test("a card's history is the fold after each of its answers, under the "
      'model each was scheduled with', () async {
    final reviews = [
      for (final (index, rating) in ['good', 'good', 'again', 'good'].indexed)
        _review('$index', rating, _morning.add(Duration(days: 4 * index))),
    ];
    final models = [
      ..._six,
      ScheduleModelRow(since: _morning.add(const Duration(days: 6)), model: 7),
    ];

    final history = await scheduler.history(reviews.reversed.toList(), models);

    expect(history, [
      for (var count = 1; count <= reviews.length; count++)
        await scheduler.fold(reviews.sublist(0, count), models),
    ]);
    final onSix = await scheduler.history(reviews, _six);
    final onSeven = await scheduler.history(reviews, const []);
    expect(
      [for (final state in history) state.due],
      [
        for (final state in [...onSix.take(2), ...onSeven.skip(2)]) state.due,
      ],
    );
    expect(history.last.stability, onSeven.last.stability);
  });
}
