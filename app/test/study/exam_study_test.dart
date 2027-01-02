import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/database/database.dart';
import 'package:knowno/deck/deck.dart';
import 'package:knowno/study/src/card_memory.dart';
import 'package:knowno/study/src/day_progress.dart';
import 'package:knowno/study/src/model.dart';
import 'package:knowno/study/src/rust/api/engine.dart';
import 'package:knowno/study/src/scheduler.dart';
import 'package:knowno/study/src/session.dart';
import 'package:knowno/study/src/study_repository.dart';

import 'fixtures.dart';

// The day's goal and a session's order with an exam on and off (ADR 0376).

/// Five hours into the study day of 20 January, with exam mode open to all.
final _now = DateTime.utc(2027, 1, 20, 9);

Duration _utc(DateTime _) => Duration.zero;

/// Schedules a card three days out.
class _Scheduler extends Fake implements Scheduler {
  @override
  DayRepeat? repeatAt(
    CardState? before,
    List<GivenAnswer> answers,
    List<ScheduleModelRow> models, {
    required DateTime dayStart,
    required DateTime dayEnd,
  }) => null;

  @override
  Future<CardState?> fold(
    List<ReviewRow> reviews,
    List<ScheduleModelRow> models,
  ) async => CardState(
    stability: 1,
    difficulty: 5,
    lastReview: latestOf(reviews).reviewedAt,
    due: latestOf(reviews).reviewedAt.add(const Duration(days: 3)),
  );
}

/// What a user is shown of a day: its goal, and the notes' cards in the order
/// a session over every note takes them.
typedef _Shown = ({
  int goal,
  int reviews,
  int due,
  ({int reviews, int fresh}) head,
  List<String> order,
});

/// Two notes, "other" and "exam", each of two cards due and two new ones, as
/// [turn] then leaves the stored exam, read at [now].
Future<_Shown> _shown(
  Future<void> Function(StudyRepository study, DeckId exam) turn, {
  DateTime? now,
  Set<String> missed = const {},
}) async {
  final clock = now ?? _now;
  final db = AppDatabase(NativeDatabase.memory());
  addTearDown(db.close);
  var ids = 0;
  var created = DateTime.utc(2026, 9);
  final cards = DeckRepository(
    db,
    clock: () => created = created.add(const Duration(minutes: 1)),
    newId: () => 'id${ids++}',
  );
  final study = StudyRepository(db, newId: () => 'review${ids++}');
  final scheduler = _Scheduler();

  final names = <CardId, String>{};
  final decks = <DeckId>[];
  for (final note in ['other', 'exam']) {
    final deck = (await cards.createDeck(note)).id;
    decks.add(deck);
    for (final name in ['due 1', 'due 2', 'new 1', 'new 2']) {
      await cards.addCard(
        deck,
        front: [TextContent('$note $name')],
        back: [TextContent('$note $name')],
      );
      final card = (await db.select(db.cards).get())
          .map((row) => CardId(row.id))
          .firstWhere((id) => !names.containsKey(id));
      names[card] = '$note $name';
      if (!name.startsWith('due')) continue;
      final at = clock.subtract(const Duration(days: 3));
      await db
          .into(db.reviews)
          .insert(
            ReviewsCompanion.insert(
              id: 'stored${ids++}',
              cardId: card.value,
              rating: 'good',
              reviewedAt: at,
              durationMs: 1000,
              fuzzFactor: const Value(0),
              updatedAt: at,
            ),
          );
      await db.transaction(
        () => storeMemory(
          db,
          card.value,
          (_, _) async => CardState(
            stability: 3,
            difficulty: 5,
            lastReview: at,
            due: clock,
          ),
          at: at,
        ),
      );
    }
  }
  await turn(study, decks.last);

  final progress = await readDayProgress(cards, study, scheduler, clock, _utc);
  final failures = <Object>[];
  final session = StudySession(
    decks: DeckSelection.of(decks)!,
    cards: cards,
    repository: study,
    scheduler: scheduler,
    clock: () => clock,
    random: FirstDraw(),
    onFailure: failures.add,
    offsetAt: _utc,
  );
  addTearDown(session.dispose);
  await untilLoaded(session);
  final order = <String>[];
  while (session.state is SessionStudying) {
    final studying = session.state as SessionStudying;
    if (studying.moment != null) {
      session.goOn();
      continue;
    }
    final name = names[studying.current.id]!;
    final first = !order.contains(name);
    order.add(name);
    session.answer(
      first && missed.contains(name) ? Answer.dontKnow : Answer.know,
    );
    await session.settled;
  }
  expect(failures, isEmpty);
  return (
    goal: progress.goal,
    reviews: progress.reviews,
    due: progress.due,
    head: progress.head,
    order: order,
  );
}

/// Turns exam mode on over [exam] for [date], the plan being [plus].
Future<void> _save(
  StudyRepository study,
  DeckId exam, {
  String? date = '2027-03-01',
  bool plus = true,
}) async {
  await study.saveExam(date, {exam}, at: _now);
  await study.saveExamPlus(plus);
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  Future<void> none(StudyRepository study, DeckId exam) async {}

  final off = <String, Future<void> Function(StudyRepository, DeckId)>{
    'turned off': (study, exam) => _save(study, exam, date: null),
    'past its day': (study, exam) => _save(study, exam, date: '2027-01-19'),
    'of a Free plan': (study, exam) => _save(study, exam, plus: false),
    'with its note gone': (study, exam) => _save(study, const DeckId('gone')),
  };
  for (final MapEntry(key: name, value: turn) in off.entries) {
    test('an exam $name leaves the goal and the order as with none', () async {
      final without = await _shown(none);
      final with_ = await _shown(turn);
      expect(with_.order, without.order);
      expect(
        (with_.goal, with_.reviews, with_.due, with_.head),
        (without.goal, without.reviews, without.due, without.head),
      );
    });
  }

  test('an exam before the mode opens leaves the goal and the order as with '
      'none', () async {
    final before = DateTime.utc(2027, 1, 1, 9);
    final without = await _shown(none, now: before);
    final with_ = await _shown(_save, now: before);
    expect(with_.order, without.order);
    expect(
      (with_.goal, with_.reviews, with_.due, with_.head),
      (without.goal, without.reviews, without.due, without.head),
    );
  });

  test('an exam that is on counts its notes alone into the goal and takes '
      'them first', () async {
    final without = await _shown(none);
    final on = await _shown(_save);
    expect(on.due, 2);
    expect(without.due, 4);
    expect(on.goal, on.head.reviews + on.head.fresh);
    expect(on.order.take(on.goal), everyElement(startsWith('exam')));
    expect(on.order.toSet(), without.order.toSet());
    expect(on.order, isNot(without.order));
  });

  test('a card missed inside an exam\'s goal comes back before any card past '
      'the goal', () async {
    final on = await _shown(_save);
    final missed = await _shown(_save, missed: {on.order.first});
    expect(missed.goal, on.goal);
    expect(missed.order.take(on.goal).toSet(), on.order.take(on.goal).toSet());
    expect(missed.order[on.goal], on.order.first);
    expect(missed.order.skip(on.goal + 1).toSet(), {...on.order.skip(on.goal)});
  });
}
