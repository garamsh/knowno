import 'dart:math';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/database/database.dart';
import 'package:knowno/deck/deck.dart';
import 'package:knowno/study/src/day_progress.dart';
import 'package:knowno/study/src/model.dart';
import 'package:knowno/study/src/rust/api/engine.dart';
import 'package:knowno/study/src/scheduler.dart';
import 'package:knowno/study/src/session.dart';
import 'package:knowno/study/src/study_goals.dart';
import 'package:knowno/study/src/study_repository.dart';
import 'package:knowno/study/src/queue.dart';

import 'fixtures.dart';

/// Schedules a review answered "Know" one day out and one answered "Don't
/// know" ten minutes out, within the day, at once.
class _InstantScheduler implements Scheduler {
  @override
  Future<List<StudiedCard>> studyAhead(
    List<CardState?> cards,
    Model model, {
    required DateTime at,
    required DateTime until,
    required DateTime dayEnd,
    required double misses,
    required int before,
  }) => throw UnimplementedError('sessions read no days ahead');

  @override
  DayRepeat? repeatAt(
    CardState? before,
    List<GivenAnswer> answers,
    List<ScheduleModelRow> models, {
    required DateTime dayStart,
    required DateTime dayEnd,
  }) => null;

  @override
  Future<List<CardState>> history(
    List<ReviewRow> reviews,
    List<ScheduleModelRow> models,
  ) => throw UnimplementedError('sessions read no history');

  @override
  Future<double> retrievability(CardState state, DateTime at) async =>
      state.stability / 100;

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
      due: last.reviewedAt.add(
        last.rating == 'good'
            ? const Duration(days: 1)
            : const Duration(minutes: 10),
      ),
    );
  }
}

/// UTC as the device's time zone.
Duration _utc(DateTime _) => Duration.zero;

/// 09:00 UTC on 14 October, five hours into the study day.
final _now = DateTime.utc(2026, 10, 14, 9);

/// A deck holding a card for each of [names], in a database of its own.
class _Deck {
  _Deck._(this.db, this.cards, this.study, this.id);

  final AppDatabase db;
  final DeckRepository cards;
  final StudyRepository study;
  final DeckId id;

  static Future<_Deck> open(List<String> names) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    var created = DateTime.utc(2026, 9, 1);
    var ids = 0;
    final cards = DeckRepository(
      db,
      clock: () => created = created.add(const Duration(minutes: 1)),
      newId: () => 'id${ids++}',
    );
    final deck = await cards.createDeck('French');
    for (final name in names) {
      await cards.addCard(
        deck.id,
        front: [TextContent(name)],
        back: [TextContent(name)],
      );
    }
    return _Deck._(
      db,
      cards,
      StudyRepository(db, newId: () => 'review${ids++}'),
      deck.id,
    );
  }

  /// A session opened at [at] in UTC, [_now] by default, over [decks], this
  /// deck's by default, drawing from [random].
  Future<StudySession> session([
    Random? random,
    DeckSelection? decks,
    DateTime? at,
  ]) async {
    final session = StudySession(
      decks: decks ?? DeckSelection(id),
      cards: cards,
      repository: study,
      scheduler: _InstantScheduler(),
      clock: () => at ?? _now,
      random: random ?? FirstDraw(),
      onFailure: (failure) => fail('unexpected $failure'),
      offsetAt: _utc,
    );
    addTearDown(session.dispose);
    // Runs before the database closes: the writes still queued need it.
    addTearDown(() => session.settled);
    await untilLoaded(session);
    return session;
  }

  /// The card of this database whose front reads [front].
  Future<Card> card(String front) async {
    for (final deck in await cards.watchDecks().first) {
      for (final card in await cards.listCards(deck.id)) {
        if (plainText(card.front) == front) return card;
      }
    }
    throw StateError('no card reads $front');
  }

  /// Stores an answer of "Know" to the card reading [front] at [at], after
  /// [duration], next due at [due], a day on by default, with [stability].
  Future<void> answer(
    String front,
    DateTime at, {
    Duration duration = Duration.zero,
    DateTime? due,
    double stability = 1,
  }) async {
    final card = await this.card(front);
    await study.record(
      card.id,
      [
        Review(
          id: study.newReviewId(),
          cardId: card.id,
          answer: Answer.know,
          reviewedAt: at,
          duration: duration,
          fuzzFactor: FuzzFactor.draw(FirstDraw()),
        ),
      ],
      (_, _) async => CardState(
        stability: stability,
        difficulty: 5,
        lastReview: at,
        due: due ?? at.add(const Duration(days: 1)),
      ),
      at: at,
    );
  }

  /// Every stored review and card state, as rows.
  Future<(List<ReviewRow>, List<CardMemoryRow>)> rows() async => (
    await db.select(db.reviews).get(),
    await db.select(db.cardMemories).get(),
  );
}

/// The front of the card on screen.
String _current(StudySession session) => switch (session.state) {
  SessionStudying(:final current) => plainText(current.front),
  final state => fail('no card is on screen: $state'),
};

const _know = Answer.know;
const _dontKnow = Answer.dontKnow;

/// The time an answer takes while too few answers are stored.
const _answerTime = Duration(milliseconds: defaultAnswerMs);

/// The fronts of a deck of [count] cards, created oldest first.
List<String> _names(int count) => [
  for (var i = 0; i < count; i++) 'c${i.toString().padLeft(2, '0')}',
];

SessionProgress _progress(StudySession session) => switch (session.state) {
  SessionStudying(:final progress) => progress,
  SessionAllSeen(:final progress) => progress,
  final state => fail('the session holds no progress: $state'),
};

SessionMoment? _momentOf(StudySession session) => switch (session.state) {
  SessionStudying(:final moment) => moment,
  SessionAllSeen(:final moment) => moment,
  final state => fail('the session holds no moment: $state'),
};

/// Answers "Know", going on past each moment, until no card is left, and tells
/// the fronts shown.
List<String> _answerAll(StudySession session) {
  final shown = <String>[];
  while (session.state is SessionStudying) {
    session.goOn();
    shown.add(_current(session));
    session.answer(_know);
  }
  session.goOn();
  return shown;
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  setUp(() => firstGoalDay = DateTime.utc(2026, 9));
  tearDown(() => firstGoalDay = shippedGoalDay);

  test('a session takes the due cards, then the new ones oldest first, then the others least likely recalled first, each once', () async {
    final deck = await _Deck.open(['due', 'likely', 'unlikely', 'n1', 'n2']);
    await deck.answer('due', DateTime.utc(2026, 10, 12, 9));
    for (final (front, stability) in [('likely', 90.0), ('unlikely', 10.0)]) {
      await deck.answer(
        front,
        DateTime.utc(2026, 10, 12, 9),
        due: DateTime.utc(2026, 10, 30),
        stability: stability,
      );
    }
    final session = await deck.session();

    expect(_answerAll(session), ['due', 'n1', 'n2', 'unlikely', 'likely']);
    expect(session.state, isA<SessionAllSeen>());
    await session.settled;
    expect((await deck.rows()).$1, hasLength(8));
  });

  test(
    'a missed card comes back once its gap has passed, ahead of the queue',
    () async {
      final deck = await _Deck.open(_names(6));
      final session = await deck.session();
      session.answer(_dontKnow);
      final shown = <String>[];
      for (var i = 0; i < 4; i++) {
        shown.add(_current(session));
        session.answer(_know);
      }
      // Every gap is three cards under a source whose every draw is 0.
      expect(shown, ['c01', 'c02', 'c03', 'c00']);
    },
  );

  test('the answer that reaches the goal stops the session once, takes no answer meanwhile, and going on shows the next card', () async {
    final deck = await _Deck.open(_names(100));
    final session = await deck.session();
    final goal = _progress(session).goal;
    expect(goal, allOf(greaterThan(1), lessThan(100)));
    for (var i = 0; i < goal - 1; i++) {
      session.answer(_know);
      expect(_momentOf(session), isNull);
    }
    session.answer(_know);
    expect(_momentOf(session), SessionMoment.goalReached);
    expect(_progress(session).finished, goal);

    final next = _current(session);
    session.answer(_know);
    expect((_current(session), _progress(session).finished), (next, goal));

    session.goOn();
    session.answer(_know);
    expect(_momentOf(session), isNull);
    expect(_progress(session).finished, goal + 1);
    await session.settled;

    // Reopened past the goal, the session goes on with no moment.
    final again = await deck.session();
    expect(_progress(again).finished, goal + 1);
    again.answer(_know);
    expect(_momentOf(again), isNull);
    expect(again.finish().met, isTrue);
  });

  test(
    'the last of more reviews than the goal holds is told of once',
    () async {
      final names = _names(60);
      final deck = await _Deck.open([...names, 'new']);
      for (final front in names) {
        await deck.answer(
          front,
          DateTime.utc(2026, 10, 12, 9),
          duration: _answerTime,
        );
      }
      final session = await deck.session();
      expect(_progress(session).goal, lessThan(names.length));

      final moments = <SessionMoment>[];
      for (var i = 0; i < names.length; i++) {
        session.goOn();
        session.answer(_know);
        if (_momentOf(session) case final moment?) moments.add(moment);
      }
      expect(moments, [SessionMoment.goalReached, SessionMoment.backlogDone]);
      session.goOn();
      expect(_current(session), 'new');
    },
  );

  test('an answer to a card since deleted still counts toward the day, as 홈 counts it', () async {
    final deck = await _Deck.open(_names(30));
    final first = await deck.session();
    final front = _current(first);
    first.answer(_know);
    await first.settled;
    await deck.cards.deleteCard((await deck.card(front)).id);

    final session = await deck.session();
    final home = await readDayProgress(
      deck.cards,
      deck.study,
      _InstantScheduler(),
      _now,
      _utc,
    );
    expect(home.finished, 1);
    expect(_progress(session).finished, home.finished);

    session.answer(_know);
    await session.settled;
    final stored = (await deck.study.goals()).values.map((row) => row.finished);
    expect(stored, everyElement(2));
  });

  test(
    'the last card of a backlog with none left after it tells of no backlog',
    () async {
      final names = _names(60);
      final deck = await _Deck.open(names);
      for (final front in names) {
        await deck.answer(
          front,
          DateTime.utc(2026, 10, 12, 9),
          duration: _answerTime,
        );
      }
      final session = await deck.session();
      expect(_progress(session).goal, lessThan(names.length));

      final moments = <SessionMoment>[];
      for (var i = 0; i < names.length; i++) {
        session.goOn();
        session.answer(_know);
        if (_momentOf(session) case final moment?) moments.add(moment);
      }
      expect(moments, [SessionMoment.goalReached]);
      expect(session.state, isA<SessionAllSeen>());
    },
  );

  test('a session tells the cards it answered, each once', () async {
    final deck = await _Deck.open(_names(3));
    final session = await deck.session();
    session.answer(_dontKnow);
    expect(session.answered, isTrue);
    _answerAll(session);
    expect(session.finish().cards, 3);
  });

  test('the next review is the first day after the session\'s with a card due, from 04:00', () async {
    final deck = await _Deck.open(['a', 'b']);
    for (final (front, due) in [
      // Before this study day ends: the next day's at the earliest.
      ('a', DateTime.utc(2026, 10, 18, 4)),
      ('b', DateTime.utc(2026, 10, 18, 3, 59)),
    ]) {
      await deck.answer(front, DateTime.utc(2026, 10, 12, 9), due: due);
    }
    final session = await deck.session();
    expect(await session.nextReview(), DateTime.utc(2026, 10, 17));
  });

  group("the day's last card from an earlier session", () {
    /// The front of the earlier answer [session] shows, or null.
    String? earlier(StudySession session) => switch (session.state) {
      SessionStudying(:final earlier) =>
        earlier == null ? null : plainText(earlier.card.front),
      _ => null,
    };

    test('is the last answer to a card still in the decks, not one to a card deleted since', () async {
      final deck = await _Deck.open(['a', 'b', 'c']);
      await deck.answer('a', DateTime.utc(2026, 10, 14, 6));
      await deck.answer('b', DateTime.utc(2026, 10, 14, 7));
      // Control: with b in the deck, its answer is the last.
      expect(earlier(await deck.session()), 'b');

      await deck.cards.deleteCard((await deck.card('b')).id);
      expect(earlier(await deck.session()), 'a');
    });

    test("is the last answer within the session's decks, not a later one in another deck", () async {
      final deck = await _Deck.open(['a', 'b']);
      final other = await deck.cards.createDeck('German');
      await deck.cards.addCard(
        other.id,
        front: [TextContent('z')],
        back: [TextContent('z')],
      );
      await deck.answer('a', DateTime.utc(2026, 10, 14, 6));
      await deck.answer('z', DateTime.utc(2026, 10, 14, 7));

      expect(earlier(await deck.session()), 'a');
      // Control: over both decks, the other deck's later answer is the last.
      expect(
        earlier(await deck.session(null, DeckSelection(deck.id, [other.id]))),
        'z',
      );
    });

    test(
      'is an answer from 04:00 today, not one at 03:59, the day before',
      () async {
        final deck = await _Deck.open(['a', 'b', 'c']);
        await deck.answer('a', DateTime.utc(2026, 10, 14, 3, 59));
        expect(earlier(await deck.session()), isNull);

        // Control: at 04:00 the answer is the day's.
        await deck.answer('b', DateTime.utc(2026, 10, 14, 4));
        expect(earlier(await deck.session()), 'b');
      },
    );
  });
}
