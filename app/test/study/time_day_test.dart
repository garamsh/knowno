import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/database/database.dart';
import 'package:knowno/deck/deck.dart';
import 'package:knowno/study/src/day_progress.dart';
import 'package:knowno/study/src/exam_mode.dart' show examModeOpensAt;
import 'package:knowno/study/src/scheduler.dart';
import 'package:knowno/study/src/study_goals.dart';
import 'package:knowno/study/src/study_repository.dart';
import 'package:knowno/study/src/study_time_read.dart';
import 'package:knowno/study/src/time_goal.dart';

/// The day counted from the picked study time (ADR 0381), and everyone it is
/// not open to.

/// 09:00 UTC on 14 October, five hours into the study day, before the time
/// opens.
final _now = DateTime.utc(2026, 10, 14, 9);

Duration _utc(DateTime _) => Duration.zero;

/// Reads no memory: no card here has an answer before its day.
class _Scheduler extends Fake implements Scheduler {}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;
  late DeckRepository cards;
  late StudyRepository study;

  setUp(() async {
    final first = firstGoalDay;
    firstGoalDay = DateTime.utc(2026, 1, 1);
    addTearDown(() => firstGoalDay = first);
    db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    var ids = 0;
    var created = DateTime.utc(2026, 9, 1);
    cards = DeckRepository(
      db,
      clock: () => created = created.add(const Duration(minutes: 1)),
      newId: () => 'id${ids++}',
    );
    study = StudyRepository(db, newId: () => 'review${ids++}');
    final deck = await cards.createDeck('fr');
    for (var i = 0; i < 200; i++) {
      await cards.addCard(
        deck.id,
        front: [TextContent('mot $i')],
        back: [TextContent('word $i')],
      );
    }
  });

  /// Opens the picked time to the account before its day, as a test account.
  Future<void> openEarly() => db
      .into(db.examAccess)
      .insertOnConflictUpdate(
        const ExamAccessRow(id: 0, openEarly: true, plus: false),
      );

  Future<void> picks(int minutes, {DateTime? at}) => study.saveStudyTimeChoice(
    minutes,
    at: at ?? _now.subtract(const Duration(days: 40)),
  );

  Future<DayProgress> progress([DateTime? now]) =>
      readDayProgress(cards, study, _Scheduler(), now ?? _now, _utc);

  Future<void> answered(DateTime at) async {
    final card = (await db.select(db.cards).get()).first;
    await db
        .into(db.reviews)
        .insert(
          ReviewsCompanion.insert(
            id: 'stored',
            cardId: card.id,
            rating: 'good',
            reviewedAt: at,
            durationMs: 3000,
            fuzzFactor: const Value(0),
            updatedAt: at,
          ),
        );
  }

  test('a user it is not open to is left as they were, whatever time they '
      'picked', () async {
    final before = await progress();

    await picks(maxStudyMinutes);
    final after = await progress();

    expect(
      (after.goal, after.head, after.minutes, after.met),
      (before.goal, before.head, before.minutes, before.met),
    );
    expect(after.time, isNull);
    expect(after.studyMinutes, isNull);
  });

  test(
    'while an exam is on the picked time is said and counts nothing',
    () async {
      await openEarly();
      await study.saveExamPlus(true);
      final deck = (await db.select(db.decks).get()).first;
      await study.saveExam('2026-11-13', {DeckId(deck.id)}, at: _now);

      final unpicked = await progress();
      await picks(60);
      final picked = await progress();

      expect(
        (unpicked.studyMinutes, unpicked.time),
        (defaultStudyMinutes, null),
      );
      expect((picked.studyMinutes, picked.time), (60, null));
      expect(picked.goal, unpicked.goal);
    },
  );

  test('it opens on 2027-01-02 in Korea, and counts the days after it for a '
      'user who picked no time', () async {
    final opens = DateTime.utc(2027, 1, 1, 15);
    expect(
      await readStudyTime(
        study,
        opens.subtract(const Duration(seconds: 1)),
        _utc,
      ),
      isNull,
    );

    final read = await readStudyTime(study, opens, _utc);

    expect(read?.since, DateTime.utc(2027, 1, 2));
  });

  test('from the day it opens every user is counted from the time', () async {
    final opened = await progress(examModeOpensAt);

    expect(opened.time?.chosen, defaultStudyMinutes);
  });

  test('the goal holds the cards of the picked time', () async {
    await openEarly();
    final unpicked = await progress();
    final basis = unpicked.time!.basis;
    expect(unpicked.time!.chosen, defaultStudyMinutes);
    expect(unpicked.goal, timeDayOf(defaultStudyMinutes, basis).fresh);

    await picks(30);
    final picked = await progress();

    expect(picked.time!.chosen, 30);
    expect(picked.goal, timeDayOf(30, basis).fresh);
    expect(picked.goal, greaterThan(unpicked.goal));
    expect(picked.head, (reviews: 0, fresh: picked.goal));
  });

  test('the goal stored with the day\'s first answer stands over a time picked '
      'after it', () async {
    await openEarly();
    await answered(_now);
    await study.saveGoal(
      DayGoal.counted(
        date: DateTime.utc(2026, 10, 14),
        goal: 20,
        finished: 1,
        met: false,
      ),
      at: _now,
      offsetAt: _utc,
    );

    await picks(60, at: _now);
    final day = await progress();

    expect((day.goal, day.finished, day.time!.chosen), (20, 1, 60));
  });

  test('a picked time asks for the day to be read again', () async {
    final told = study.changes.first.timeout(const Duration(seconds: 5));

    await picks(30);

    await expectLater(told, completes);
  });
}
