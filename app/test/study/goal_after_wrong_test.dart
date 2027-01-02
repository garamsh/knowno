import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/database/database.dart';
import 'package:knowno/deck/deck.dart';
import 'package:knowno/study/src/day_progress.dart';
import 'package:knowno/study/src/failure.dart';
import 'package:knowno/study/src/model.dart';
import 'package:knowno/study/src/rust/api/engine.dart';
import 'package:knowno/study/src/scheduler.dart';
import 'package:knowno/study/src/session.dart';
import 'package:knowno/study/src/study_goals.dart';
import 'package:knowno/study/src/study_repository.dart';

import 'fixtures.dart';

/// A day's goal is reached by cards known, and once its cards are drawn only
/// those still missed are shown (ADR 0389). Past it the session counts the
/// cards known (ADR 0392), with no server: every read is the device's own.

final _start = DateTime.utc(2026, 10, 14, 9);

Duration _utc(DateTime _) => Duration.zero;

/// Puts no card to wait, so a card missed is reinserted a few cards on.
class _Scheduler extends Fake implements Scheduler {
  _Scheduler([this.interval = const Duration(days: 1), this.repeats = false]);

  /// How long after an answer its card is due again.
  final Duration interval;

  /// Whether a card known in the day is shown again once [interval] passes.
  final bool repeats;

  @override
  Future<double> retrievability(CardState state, DateTime at) async => 0.9;

  @override
  DayRepeat? repeatAt(
    CardState? before,
    List<GivenAnswer> answers,
    List<ScheduleModelRow> models, {
    required DateTime dayStart,
    required DateTime dayEnd,
  }) => repeats && answers.last.answer == Answer.know
      ? (at: answers.last.at.add(interval), known: true, early: false)
      : null;

  @override
  Future<CardState?> fold(
    List<ReviewRow> reviews,
    List<ScheduleModelRow> models,
  ) async {
    final last = latestOf(reviews);
    return CardState(
      stability: 1,
      difficulty: 5,
      lastReview: last.reviewedAt,
      due: last.reviewedAt.add(interval),
    );
  }
}

class _Device {
  _Device() {
    addTearDown(db.close);
  }

  final db = AppDatabase(NativeDatabase.memory());
  DateTime now = _start;
  final failures = <StudyFailure>[];
  var _ids = 0;
  var _created = DateTime.utc(2026, 9, 1);

  late final cards = DeckRepository(
    db,
    clock: () => _created = _created.add(const Duration(minutes: 1)),
    newId: () => 'id${_ids++}',
  );
  late final study = StudyRepository(db, newId: () => 'review${_ids++}');

  /// A new deck of [count] new cards.
  Future<Deck> deck(String name, int count) async {
    final deck = await cards.createDeck(name);
    for (var i = 0; i < count; i++) {
      await cards.addCard(
        deck.id,
        front: [TextContent('$name $i')],
        back: [TextContent('$name $i')],
      );
    }
    return deck;
  }

  /// Stores a goal of [goal] cards for today.
  Future<void> goal(int goal) => storeGoal(
    db,
    DayGoal.counted(
      date: DateTime.utc(2026, 10, 14),
      goal: goal,
      finished: 0,
      met: false,
    ),
    at: now,
  );

  var interval = const Duration(days: 1);
  var repeats = false;

  /// Gives [card] an answer long before today, due before it.
  Future<void> due(String card) => answered(card, DateTime.utc(2026, 9, 2));

  /// Stores an [answer] to [card] given [at], its card due [after] it.
  Future<void> answered(
    String card,
    DateTime at, {
    Answer answer = Answer.know,
    Duration after = const Duration(days: 1),
  }) => study.record(
    CardId(card),
    [
      Review(
        id: study.newReviewId(),
        cardId: CardId(card),
        answer: answer,
        reviewedAt: at,
        duration: Duration.zero,
        fuzzFactor: FuzzFactor.draw(FirstDraw()),
      ),
    ],
    _Scheduler(after).fold,
    at: at,
  );

  Future<StudySession> session(List<Deck> decks) async {
    final session = StudySession(
      decks: DeckSelection.of([for (final deck in decks) deck.id])!,
      cards: cards,
      repository: study,
      scheduler: _Scheduler(interval, repeats),
      clock: () => now,
      random: FirstDraw(),
      onFailure: failures.add,
      offsetAt: _utc,
    );
    addTearDown(session.dispose);
    addTearDown(() => session.settled);
    await untilLoaded(session);
    return session;
  }

  Future<DayProgress> progress() =>
      readDayProgress(cards, study, _Scheduler(), now, _utc);

  Future<(int, int, bool)> stored() async {
    final row = await (db.select(
      db.studyGoals,
    )..where((row) => row.day.equals('2026-10-14'))).getSingle();
    return (row.goal, row.finished, row.met);
  }
}

String _current(StudySession session) =>
    (session.state as SessionStudying).current.id.value;

SessionProgress _progress(StudySession session) =>
    (session.state as SessionStudying).progress;

int _known(StudySession session) => switch (session.state) {
  SessionStudying(:final progress) => progress.known,
  SessionAllSeen(:final progress) => progress.known,
  _ => -1,
};

SessionMoment? _moment(StudySession session) => switch (session.state) {
  SessionStudying(:final moment) => moment,
  SessionAllSeen(:final moment) => moment,
  _ => null,
};

/// Answers [session]'s cards, "Don't know" to the first [misses] of each
/// card's showings, until a moment stops it, and returns the cards shown and
/// how many were finished after each answer.
Future<List<(String, int)>> _study(
  StudySession session,
  int Function(String card) misses,
) async {
  final shown = <(String, int)>[];
  final times = <String, int>{};
  while (_moment(session) == null && session.state is SessionStudying) {
    final card = _current(session);
    final time = times.update(card, (time) => time + 1, ifAbsent: () => 1);
    session.answer(time <= misses(card) ? Answer.dontKnow : Answer.know);
    final finished = switch (session.state) {
      SessionStudying(:final progress) => progress.finished,
      SessionAllSeen(:final progress) => progress.finished,
      _ => -1,
    };
    shown.add((card, finished));
    expect(shown.length, lessThan(100), reason: 'the session ends');
  }
  await session.settled;
  return shown;
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  setUp(() => firstGoalDay = DateTime.utc(2026, 10));
  tearDown(() => firstGoalDay = shippedGoalDay);

  test('twenty cards, six of them missed and two of those again and again: '
      'the goal is met by the last card known', () async {
    final device = _Device();
    final deck = await device.deck('French', 30);
    await device.goal(20);
    final session = await device.session([deck]);
    final dated = await device.cards.listDatedCards(DeckSelection(deck.id));
    dated.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    final cards = [for (final card in dated) card.id.value];
    final missed = {
      for (final at in [2, 5, 8, 11, 14, 17]) cards[at]: 1,
    };
    missed[cards[5]] = 3;
    missed[cards[11]] = 4;

    final shown = await _study(session, (card) => missed[card] ?? 0);

    // No card past the goal's twenty is drawn before the goal is met.
    expect({for (final (card, _) in shown) card}, {...cards.take(20)});
    expect(shown.length, 20 + missed.values.fold(0, (a, b) => a + b));
    // Once all twenty are drawn, only missed cards come.
    final drawn = <String>{};
    for (final (card, _) in shown) {
      if (drawn.length == 20) expect(missed.keys, contains(card));
      drawn.add(card);
    }
    // The count rises by one with each card first known, and the goal's card
    // comes with the twentieth, not before.
    final known = <String>{};
    final seen = <String, int>{};
    for (final (card, finished) in shown) {
      final time = seen.update(card, (time) => time + 1, ifAbsent: () => 1);
      if (time > (missed[card] ?? 0)) known.add(card);
      expect(finished, known.length);
    }
    expect(
      [for (final (_, finished) in shown) finished].indexOf(20),
      shown.length - 1,
    );
    expect(_moment(session), SessionMoment.goalReached);
    expect(await device.stored(), (20, 20, true));
    final progress = await device.progress();
    expect((progress.finished, progress.drawn, progress.cards), (20, 20, 30));

    // Studying on, each new card known raises the count, out of every card.
    session.goOn();
    expect(cards.skip(20), contains(_current(session)));
    expect((_progress(session).finished, _progress(session).cards), (20, 30));
    session.answer(Answer.dontKnow);
    expect(_progress(session).finished, 20);
    session.answer(Answer.know);
    expect(_progress(session).finished, 21);
    await session.settled;
    // A card missed past the goal undoes nothing and holds to nothing.
    expect(await device.stored(), (20, 20, true));
    expect(cards.skip(22), contains(_current(session)));
  });

  test('left and opened again, over one note or all, only the missed cards '
      'are shown', () async {
    final device = _Device();
    final french = await device.deck('French', 3);
    final german = await device.deck('German', 3);
    await device.goal(3);
    final first = await device.session([french]);
    final missed = _current(first);
    first
      ..answer(Answer.dontKnow)
      ..answer(Answer.know)
      ..answer(Answer.know);
    expect(_current(first), missed);
    await first.settled;

    for (final decks in [
      [french],
      [french, german],
    ]) {
      final again = await device.session(decks);
      expect(_current(again), missed);
    }

    // A note with no missed card of its own is studied as ever, not a dead end.
    final other = await device.session([german]);
    expect(_current(other), isNot(missed));
    expect(_progress(other).finished, 2);
  });

  test('a missed card deleted leaves the goal to the cards that can finish '
      'it', () async {
    final device = _Device();
    final french = await device.deck('French', 3);
    await device.goal(3);
    final first = await device.session([french]);
    final missed = _current(first);
    first
      ..answer(Answer.dontKnow)
      ..answer(Answer.know)
      ..answer(Answer.know);
    await first.settled;
    await device.cards.deleteCard(CardId(missed));

    final progress = await device.progress();

    expect((progress.goal, progress.finished, progress.met), (2, 2, true));
  });

  test('the last missed card changed to known meets the goal, and stops for '
      'its card once', () async {
    final device = _Device();
    final french = await device.deck('French', 3);
    await device.goal(2);
    final session = await device.session([french]);
    final missed = _current(session);
    session
      ..answer(Answer.dontKnow)
      ..answer(Answer.know);
    expect(_current(session), missed);

    session.toggle(0);

    expect(_moment(session), SessionMoment.goalReached);
    await session.settled;
    expect(await device.stored(), (2, 2, true));
    session
      ..goOn()
      ..toggle(0)
      ..toggle(0);
    expect(_moment(session), isNull);
    await session.settled;
    expect(await device.stored(), (2, 2, true));
  });

  test(
    'a session open across 04:00 goes on holding to its missed cards',
    () async {
      final device = _Device()..now = DateTime.utc(2026, 10, 15, 3, 59);
      await storeGoal(
        device.db,
        DayGoal.counted(
          date: DateTime.utc(2026, 10, 14),
          goal: 2,
          finished: 0,
          met: false,
        ),
        at: device.now,
      );
      final french = await device.deck('French', 3);
      final session = await device.session([french]);
      final missed = _current(session);
      session
        ..answer(Answer.dontKnow)
        ..answer(Answer.know);
      device.now = DateTime.utc(2026, 10, 15, 4, 1);

      expect(_current(session), missed);
      session.answer(Answer.know);

      expect(_moment(session), SessionMoment.goalReached);
      await session.settled;
      expect(await device.stored(), (2, 2, true));
    },
  );

  test("a backlog's card stops only once every one of its reviews is "
      'known', () async {
    final device = _Device();
    await device.deck('French', 5);
    for (final card in await device.db.select(device.db.cards).get()) {
      await device.due(card.id);
    }
    await device.deck('German', 2);
    await device.goal(2);
    final session = await device.session(await device.cards.watchDecks().first);
    session
      ..answer(Answer.know)
      ..answer(Answer.know);
    expect(_moment(session), SessionMoment.goalReached);
    session.goOn();
    final missed = _current(session);
    session
      ..answer(Answer.dontKnow)
      ..answer(Answer.know)
      ..answer(Answer.know);
    expect(_moment(session), isNull);
    while (_current(session) != missed) {
      session.answer(Answer.know);
    }

    session.answer(Answer.know);

    expect(_moment(session), SessionMoment.backlogDone);
    await session.settled;
  });

  test('the cards known are those learned before and not due, up with each '
      'card due or new known and down with one missed', () async {
    final device = _Device();
    final french = await device.deck('French', 6);
    final ids = [
      for (final card in await device.db.select(device.db.cards).get()) card.id,
    ];
    final yesterday = _start.subtract(const Duration(days: 1));
    const later = Duration(days: 5);
    await device.answered(ids[0], yesterday, after: later);
    await device.answered(ids[1], yesterday, after: later);
    await device.due(ids[2]);
    await device.answered(
      ids[3],
      yesterday,
      answer: Answer.dontKnow,
      after: later,
    );
    await device.goal(1);
    final session = await device.session([french]);
    expect(_progress(session).known, 2);

    // The card due, then the two new ones.
    expect(_current(session), ids[2]);
    session.answer(Answer.know);
    expect(_progress(session).known, 3);
    session.goOn();
    session.answer(Answer.dontKnow);
    expect(_progress(session).known, 3);
    session.answer(Answer.know);
    expect(_progress(session).known, 4);

    // The last answer changed takes its card off and back.
    session.toggle(2);
    expect(_progress(session).known, 3);
    session.toggle(2);
    expect(_progress(session).known, 4);

    // The card missed comes back: wrong again, then right.
    for (var i = 0; _current(session) != ids[4]; i++) {
      expect(i, lessThan(5), reason: 'at ${_current(session)}');
      session.answer(Answer.know);
    }
    final before = _progress(session).known;
    session.answer(Answer.know);
    expect(_progress(session).known, before + 1);
    // Changing an answer a later one replaced changes nothing.
    session.toggle(1);
    expect(_progress(session).known, before + 1);
    await session.settled;
  });

  test('every card due and new known fills the count, which a card shown '
      'again in the day stays in, left and opened again', () async {
    final device = _Device()
      ..interval = const Duration(hours: 1)
      ..repeats = true;
    final french = await device.deck('French', 2);
    final german = await device.deck('German', 2);
    await device.goal(1);
    final first = await device.session([french]);
    expect((_progress(first).known, _progress(first).cards), (0, 4));
    first.answer(Answer.know);
    first.goOn();
    first.answer(Answer.know);
    await first.settled;
    // Their times to be asked again pass while the session is open.
    device.now = device.now.add(const Duration(hours: 3));
    expect(_known(first), 2);

    final again = await device.session([german]);
    expect(_known(again), 2);
    again.answer(Answer.dontKnow);
    expect(_known(again), 2);
    again
      ..answer(Answer.know)
      ..answer(Answer.know);
    expect(_known(again), 4);
    await again.settled;

    final all = await device.session([french, german]);
    expect(_known(all), 4);
    // A card known today and missed at its showing again is not known.
    all.answer(Answer.dontKnow);
    expect(_known(all), 3);
    await all.settled;
  });
}
