import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/study/src/rust/api/engine.dart';

/// The engine's own reference values, written by `engine/tests/fixtures/generate.py`.
const _fixtures = '../engine/tests/fixtures/reference.json';

/// FSRS-7's reference values, written by `engine/tests/fixtures/fsrs7/`.
const _fsrs7Fixtures = '../engine/tests/fixtures/reference-fsrs7.json';

/// The relative tolerance `engine/tests/reference_fsrs7.rs` holds FSRS-7 to.
const _fsrs7RelativeTolerance = 2e-3;

/// The relative tolerance `engine/tests/reference.rs` holds the engine to.
const _relativeTolerance = 1e-9;

Matcher _closeTo(num expected) =>
    closeTo(expected, (expected * _relativeTolerance).abs());

void main() {
  // flutter_test_config.dart loads the library before every test file.

  /// The history of [reviews] as the app sends it, and the changes of an
  /// account held on FSRS-6.
  List<FuzzedReviewRecord> historyOf(List<dynamic> reviews) => [
    for (final review in reviews.cast<Map<String, dynamic>>())
      FuzzedReviewRecord(
        // Rating 3 is the "Know" button.
        answer: review['rating'] == 3 ? Answer.know : Answer.dontKnow,
        at: review['at'] as int,
        fuzzFactor: review['fuzz_factor'] as double?,
      ),
  ];
  const held = [ModelChange(since: 0, model: Model.fsrs6)];

  test("scheduling under FSRS-6 returns the last step of py-fsrs's reference, "
      'and the probability of recall from its memory', () async {
    final fixtures =
        jsonDecode(File(_fixtures).readAsStringSync()) as Map<String, dynamic>;
    expect(fixtures['generator'], 'py-fsrs 6.3.2');
    final reviews =
        ((fixtures['sequences'] as List<dynamic>).singleWhere(
              (sequence) =>
                  (sequence as Map<String, dynamic>)['name'] ==
                  'two-button-session',
            ) as Map<String, dynamic>)['reviews']
            as List<dynamic>;
    final step = reviews[3] as Map<String, dynamic>;
    expect(step['rating'], 3);
    final history = historyOf(reviews.take(4).toList());

    final scheduled = await schedule(history: history, changes: held);

    final memory = scheduled!.memory as MemoryParts_Fsrs6;
    expect(scheduled.due, step['due']);
    expect(memory.lastReview, step['at']);
    expect(memory.stability, _closeTo(step['stability'] as double));
    expect(memory.difficulty, _closeTo(step['difficulty'] as double));
    final before = await schedule(
      history: history.sublist(0, 3),
      changes: held,
    );
    expect(
      await retrievability(memory: before!.memory, at: step['at'] as int),
      _closeTo(step['retrievability'] as double),
    );
  });

  test('scheduling with fuzz factors returns the fuzzed reference step of the engine', () async {
    final fixtures =
        jsonDecode(File(_fixtures).readAsStringSync()) as Map<String, dynamic>;
    final reviews =
        ((fixtures['fuzzed_sequences'] as List<dynamic>).singleWhere((
              sequence,
            ) {
              final fields = sequence as Map<String, dynamic>;
              return fields['name'] == 'good-on-due' && fields['seed'] == 1;
            }) as Map<String, dynamic>)['reviews']
            as List<dynamic>;
    final step = reviews[4] as Map<String, dynamic>;
    expect(step['fuzz_factor'], isNotNull);
    final history = historyOf(reviews.take(5).toList());

    final fuzzed = await schedule(history: history, changes: held);

    expect(fuzzed!.due, step['due']);
    expect(
      (fuzzed.memory as MemoryParts_Fsrs6).stability,
      _closeTo(step['stability'] as double),
    );
    // Control: without the factor, the same review falls due on another day.
    final plain = await schedule(
      history: [
        ...history.take(4),
        FuzzedReviewRecord(answer: history.last.answer, at: history.last.at),
      ],
      changes: held,
    );
    expect(plain!.due, isNot(step['due']));
  });

  test(
    "scheduling a history returns the last step of fsrs-rs's reference, by the "
    'model in force',
    () async {
      final fixtures = jsonDecode(
        File(_fsrs7Fixtures).readAsStringSync(),
      ) as Map<String, dynamic>;
      expect(fixtures['generator'], 'fsrs-rs 7.0.0');
      final reviews =
          ((fixtures['sequences'] as List<dynamic>).singleWhere(
                (sequence) =>
                    (sequence as Map<String, dynamic>)['name'] ==
                    'lapse-and-recover',
              ) as Map<String, dynamic>)['reviews']
              as List<dynamic>;
      final history = [
        for (final review in reviews.cast<Map<String, dynamic>>())
          FuzzedReviewRecord(
            answer: review['rating'] == 1 ? Answer.dontKnow : Answer.know,
            at: review['at'] as int,
          ),
      ];
      final step = reviews.last as Map<String, dynamic>;
      // Rating 3 is the "Know" button.
      expect(step['rating'], 3);
      final at = step['at'] as int;

      final scheduled = await schedule(history: history, changes: []);

      final memory = scheduled!.memory as MemoryParts_Fsrs7;
      Matcher near(String part) {
        final value = step[part] as num;
        return closeTo(value, value * _fsrs7RelativeTolerance);
      }

      expect(memory.stability, near('stability'));
      expect(memory.stabilityFast, near('stability_fast'));
      expect(memory.difficulty, near('difficulty'));
      expect(memory.lastReview, at);
      const day = 86400;
      expect(scheduled.due, at + (step['interval'] as num).round() * day);
      expect(
        await retrievability(memory: memory, at: scheduled.due),
        closeTo(0.9, 0.02),
      );

      // Control: moved to FSRS-6 after its last review, the card keeps its due time.
      final changes = [ModelChange(since: at + 1, model: Model.fsrs6)];
      final moved = await schedule(history: history, changes: changes);
      expect(moved!.memory, isA<MemoryParts_Fsrs6>());
      expect(moved.due, scheduled.due);
      expect(await schedule(history: [], changes: changes), isNull);
    },
  );

  test(
    'a review dated before the last one arrives as a typed engine error',
    () async {
      const lastReview = 1767225600;
      Future<Schedule?> reviewedAgain(int at) => schedule(
        history: [
          const FuzzedReviewRecord(answer: Answer.know, at: lastReview),
          FuzzedReviewRecord(answer: Answer.know, at: at),
        ],
        changes: const [],
      );

      await expectLater(
        reviewedAgain(lastReview - 1),
        throwsA(
          const EngineError.reviewBeforeLastReview(
            lastReview: lastReview,
            review: lastReview - 1,
          ),
        ),
      );
      // Control: a review at the same instant has zero elapsed time and is
      // accepted.
      expect((await reviewedAgain(lastReview))!.memory.lastReview, lastReview);
    },
  );

  test("today's list marks each card where it stands in the study day, in the order given", () async {
    const start = 1792296000; // 2026-10-18 04:00 UTC
    const end = start + 86400;
    const hour = 3600;
    // A synchronous call.
    final list = todaysList(
      cards: [
        // Due today, not answered: left.
        const TodayCard(due: start + 5 * hour, reviews: []),
        // Failed today, due tomorrow by its state: left.
        TodayCard(
          due: end + 5 * hour,
          reviews: [ReviewRecord(answer: Answer.dontKnow, at: start + hour)],
        ),
        // Failed, then passed, today: done.
        TodayCard(
          due: end + 5 * hour,
          reviews: [
            ReviewRecord(answer: Answer.dontKnow, at: start + hour),
            ReviewRecord(answer: Answer.know, at: start + 2 * hour),
          ],
        ),
        // Due tomorrow, passed yesterday: not in today's list.
        TodayCard(
          due: end + 5 * hour,
          reviews: [ReviewRecord(answer: Answer.know, at: start - hour)],
        ),
      ],
      dayStart: start,
      dayEnd: end,
    );
    expect(list, [Today.left, Today.left, Today.done, Today.absent]);
  });
}
