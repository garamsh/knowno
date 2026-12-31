import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/database/database.dart';
import 'package:knowno/deck/deck.dart' show CardId, DeckRepository;
import 'package:knowno/study/src/model.dart';
import 'package:knowno/study/src/queue.dart';
import 'package:knowno/study/src/scheduler.dart' show latestModel;
import 'package:knowno/study/src/study_repository.dart';
import 'package:knowno/study/src/study_time.dart';
import 'package:knowno/study/src/today.dart';
import 'package:knowno/study/src/tomorrow.dart';

import 'fixtures.dart';
import 'study_storage.dart';

// The day's cards on the shared fixture, supabase/fixtures/study-day/plan.json,
// which web/src/features/study/__tests__/study-plan-fixture.test.ts and
// supabase/tests/study_days_fixture_test.sql read too, so the phone, the web
// and the server count the same day from the same answers.

/// [value] read as a JSON object, list or value of the type asked for.
T _as<T>(Object? value) => switch (value) {
  final T typed => typed,
  _ => throw FormatException('expected $T, found $value'),
};

typedef _Json = Map<String, Object?>;

/// Stores [answers], each a card's name, its time, its milliseconds and, for
/// the day's own, whether it was "Know".
Future<void> _store(AppDatabase db, List<Object?> answers) => db.batch((batch) {
  for (final (index, answer) in answers.indexed) {
    final [card, at, ms, ...passed] = _as<List<Object?>>(answer);
    final time = DateTime.parse(_as<String>(at));
    batch.insert(
      db.reviews,
      ReviewsCompanion.insert(
        id: '$card $at $index',
        cardId: _as<String>(card),
        rating: passed.contains(false) ? 'again' : 'good',
        reviewedAt: time,
        durationMs: _as<int>(ms),
        updatedAt: time,
      ),
    );
  }
});

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  final histories = _as<List<Object?>>(
    jsonDecode(
      File('../supabase/fixtures/study-day/plan.json').readAsStringSync(),
    ),
  );

  for (final history in histories.map(_as<_Json>)) {
    group(_as<String>(history['name']), () {
      final offset = Duration(minutes: _as<int>(history['utcOffsetMinutes']));
      Duration zone(DateTime _) => offset;
      final before = DateTime.parse(_as<String>(history['before']));
      late AppDatabase db;
      late StudyRepository study;

      setUp(() async {
        // The history's answers name cards the test does not store.
        db = AppDatabase(NativeDatabase.memory());
        await db.customStatement('PRAGMA foreign_keys = OFF');
        study = StudyRepository(db, newId: () => 'unused');
        await db
            .into(db.decks)
            .insert(
              DecksCompanion.insert(
                id: 'deck',
                name: 'French',
                createdAt: before,
                updatedAt: before,
              ),
            );
        await _store(db, _as<List<Object?>>(history['answers']));
        if (history['model'] == 'fsrs6') {
          await db
              .into(db.scheduleModels)
              .insert(
                ScheduleModelsCompanion.insert(
                  since: DateTime.utc(2026),
                  model: 6,
                ),
              );
        }
      });
      tearDown(() => db.close());

      test("its study days' totals and its pace", () async {
        final days = await readStudyDays(study, before, zone);

        expect(days, [
          for (final day in _as<List<Object?>>(history['days']).map(_as<_Json>))
            (
              reviewMs: _as<int>(day['reviewMs']),
              reviews: _as<int>(day['reviews']),
              firstMs: _as<int>(day['firstMs']),
              firstAnswers: _as<int>(day['firstAnswers']),
              reviewCards: _as<int>(day['reviewCards']),
              firstMisses: _as<int>(day['firstMisses']),
              reviewMisses: _as<int>(day['reviewMisses']),
            ),
        ]);
        final pace = _as<_Json>(history['pace']);
        expect(
          paceOf(days, model: latestModel(await study.scheduleModels())),
          Pace(
            reviewMs: _as<int>(pace['reviewMs']),
            firstMs: _as<int>(pace['firstMs']),
          ),
        );
      });

      for (final day in _as<List<Object?>>(history['cases']).map(_as<_Json>)) {
        test(_as<String>(day['name']), () async {
          await _store(db, _as<List<Object?>>(day['answers']));
          final states = {
            for (final card in _as<List<Object?>>(
              day['cards'],
            ).map(_as<List<Object?>>))
              if (card case [
                final String id,
                final String last,
                final String due,
                ...,
              ])
                CardId(id): CardState(
                  stability: 1,
                  difficulty: 5,
                  lastReview: DateTime.parse(last),
                  due: DateTime.parse(due),
                ),
          };
          // Created a minute apart, in the order listed, and deleted today when
          // the fixture marks them so.
          final stored = [
            for (final (index, card) in _as<List<Object?>>(
              day['cards'],
            ).map(_as<List<Object?>>).indexed)
              CardsCompanion.insert(
                id: _as<String>(card.first),
                deckId: 'deck',
                front: '[]',
                back: '[]',
                source: 'manual',
                cardKey: _as<String>(card.first),
                createdAt: before.add(Duration(minutes: index)),
                updatedAt: before,
                deletedAt: Value(card.length > 3 ? before : null),
              ),
          ];
          final answers = <String, int>{};
          for (final answer in await db.select(db.reviews).get()) {
            answers.update(answer.cardId, (n) => n + 1, ifAbsent: () => 1);
          }
          await db.batch((batch) {
            batch.insertAll(db.cards, stored);
            batch.insertAll(db.cardMemories, [
              for (final MapEntry(key: card, value: state) in states.entries)
                CardMemoriesCompanion.insert(
                  cardId: card.value,
                  model: 6,
                  stability: state.stability,
                  difficulty: state.difficulty,
                  lastReview: state.lastReview,
                  due: state.due,
                  reviewCount: answers[card.value] ?? 0,
                  updatedAt: state.lastReview,
                ),
            ]);
          });
          final minutes = _as<int?>(day['minutes']);
          if (minutes != null) await storeDailyMinutes(db, minutes, at: before);

          final read = await readStudyDay(
            study,
            DateTime.parse(_as<String>(day['now'])),
            zone,
          );
          final cards = [
            for (final row in stored)
              if (row.deletedAt.value == null)
                textCard(row.id.value, createdAt: row.createdAt.value),
          ];
          final plan = dayPlanOf(cards, states, read.day, [
            for (final answer in await study.answersSince(read.day.start))
              (card: answer.card, answer: answer.answer, at: answer.at),
          ]);

          final tomorrow = await tomorrowOf(
            DeckRepository(db, clock: () => before, newId: () => 'unused'),
            study,
            DateTime.parse(_as<String>(day['now'])),
            zone,
          );

          expect(
            {
              'due': read.load.due,
              'newCards': read.load.newCards(read.dailyMinutes),
              'newCardsLeft': read.day.newCardsLeft,
              'reviews': read.load.reviews(read.dailyMinutes),
              'waiting': [
                for (final card in plan.selected.waiting) card.id.value,
              ],
              'extra': [for (final card in read.day.extra) card.value]..sort(),
              'backlog': plan.selected.backlog,
              'studies': [
                for (final card in plan.selected.cards) card.id.value,
              ],
              'missed': [for (final card in plan.relearn) card.id.value],
              'order': [
                for (final card in orderQueue(plan.selected, FirstDraw()))
                  card.id.value,
              ],
              'left': plan.left,
              'total': plan.left + plan.done.length,
              'tomorrow': {
                'cards': tomorrow.cards,
                'minutes': tomorrow.minutes,
              },
            },
            {
              for (final MapEntry(:key, :value) in day.entries)
                if (!{
                  'name',
                  'now',
                  'minutes',
                  'cards',
                  'answers',
                }.contains(key))
                  key: value,
            },
          );
        });
      }
    });
  }
}
