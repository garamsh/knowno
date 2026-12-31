import 'dart:math';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/database/database.dart';
import 'package:knowno/deck/deck.dart';
import 'package:knowno/study/src/model.dart';
import 'package:knowno/study/src/queue.dart';
import 'package:knowno/study/src/rust/api/engine.dart';
import 'package:knowno/study/src/scheduler.dart';
import 'package:knowno/study/src/session.dart';
import 'package:knowno/study/src/today.dart';
import 'package:knowno/study/src/study_repository.dart';
import 'package:knowno/study/src/study_time.dart';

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
  Future<double> retrievability(CardState state, DateTime at) =>
      throw UnimplementedError('sessions read no recall');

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
    await StudyRepository(
      db,
      newId: () => 'setting',
    ).setDailyMinutes(5, at: created);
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
  /// [duration].
  Future<void> answer(
    String front,
    DateTime at, {
    Duration duration = Duration.zero,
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
        stability: 1,
        difficulty: 5,
        lastReview: at,
        due: at.add(const Duration(days: 1)),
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

/// The day's new cards: what the 5 daily minutes [_Deck] stores take at the
/// pace while too few answers are stored. A deck of more cards stops short of
/// them.
const _today = 4;

/// The day's reviews, at the same minutes and pace.
const _todaysReviews = 30;

/// The time an answer takes at that pace.
const _answerTime = Duration(milliseconds: defaultAnswerMs);

/// The fronts of a deck of [count] cards, created oldest first.
List<String> _names(int count) => [
  for (var i = 0; i < count; i++) 'c${i.toString().padLeft(2, '0')}',
];

/// Answers "Know" to each card on screen until none is.
void _answerAll(StudySession session) {
  while (session.state is SessionStudying) {
    session.answer(_know);
  }
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test('past today\'s cards, the next session takes the next new cards oldest first, each answer written and counted apart from the day\'s goal', () async {
    final deck = await _Deck.open(_names(_today + 2));
    final today = await deck.session();
    _answerAll(today);
    await today.settled;

    final complete = today.state as SessionComplete;
    expect(complete.progress.total, _today);
    expect(complete.finish.kind, FinishKind.goal);
    // Control: today's cards alone are written so far.
    expect((await deck.rows()).$1, hasLength(_today));

    final session = await deck.session();
    expect(_current(session), 'c${_today.toString().padLeft(2, '0')}');
    session.answer(_know);
    expect(_current(session), 'c${(_today + 1).toString().padLeft(2, '0')}');
    session.answer(_know);
    await session.settled;

    final done = session.state as SessionComplete;
    // The session's own two cards, past a goal met before it.
    expect((done.finish.kind, done.finish.cards), (FinishKind.extra, 2));
    // The day's count stays at its plan; the two past it are counted apart.
    expect((done.progress.done, done.progress.total), (_today, _today));
    expect(done.progress.extra, 2);
    final (reviews, states) = await deck.rows();
    expect(reviews, hasLength(_today + 2));
    expect(states, hasLength(_today + 2));
    // Recorded answers, outside the day's goal.
    final stored = await deck.study.answersSince(DateTime.utc(2026, 10, 14, 4));
    final (cards, cardStates) = await readCards(
      DeckSelection(deck.id),
      deck.cards,
      deck.study,
    );
    final plan = dayPlanOf(
      cards,
      cardStates,
      StudyDay.at(
        _now,
        firstAnswers: {for (final answer in stored) answer.card: answer.at},
        newCards: _today,
        offsetAt: _utc,
      ),
      [
        for (final answer in stored)
          (card: answer.card, answer: answer.answer, at: answer.at),
      ],
    );
    expect((plan.done.length, plan.left), (_today, 0));
    expect(plan.extra, hasLength(2));
  });

  test('ten cards past the day, five answered Don\'t know, leave the day done on return: its goal unchanged and the ten counted apart, one still missed shown again', () async {
    final deck = await _Deck.open(_names(_today + 10));
    final planned = await deck.session();
    _answerAll(planned);
    await planned.settled;
    final first = await deck.session();
    final seen = <String>{};
    while (seen.length < 10) {
      final front = _current(first);
      // Each extra's first answer: Don't know for five, Know for the others;
      // a re-show is answered Know.
      final fresh = seen.add(front);
      first.answer(fresh && seen.length.isOdd ? _dontKnow : _know);
    }
    await first.settled;

    final again = await deck.session();
    void expectApart(SessionProgress progress) {
      expect((progress.done, progress.total), (_today, _today));
      expect(progress.extra, 10);
    }

    expectApart((again.state as SessionStudying).progress);
    again.answer(_know);
    expectApart((again.state as SessionComplete).progress);
    await again.settled;
    final (:day, load: _, started: _, dailyMinutes: _) = await readStudyDay(
      deck.study,
      _now,
      _utc,
    );
    final (cards, states) = await readCards(
      DeckSelection(deck.id),
      deck.cards,
      deck.study,
    );
    final plan = dayPlanOf(cards, states, day, [
      for (final answer in await deck.study.answersSince(day.start))
        (card: answer.card, answer: answer.answer, at: answer.at),
    ]);
    expect((plan.done.length, plan.left), (_today, 0));
    expect(plan.extra, hasLength(10));
  });

  test('control: before the day is done, a planned card answered Don\'t know stays left on return', () async {
    final deck = await _Deck.open(_names(_today + 10));
    final first = await deck.session();
    first.answer(_dontKnow);
    await first.settled;

    final again = await deck.session();
    final progress = (again.state as SessionStudying).progress;
    expect((progress.done, progress.total, progress.extra), (0, _today, 0));
    final (:day, load: _, started: _, dailyMinutes: _) = await readStudyDay(
      deck.study,
      _now,
      _utc,
    );
    final (cards, states) = await readCards(
      DeckSelection(deck.id),
      deck.cards,
      deck.study,
    );
    final plan = dayPlanOf(cards, states, day, [
      for (final answer in await deck.study.answersSince(day.start))
        (card: answer.card, answer: answer.answer, at: answer.at),
    ]);
    expect(plan.left, _today);
    expect(plan.extra, isEmpty);
  });

  test('past today\'s cards, a card answered today comes back only as the re-show after Don\'t know', () async {
    final deck = await _Deck.open(_names(_today + 2));
    final planned = await deck.session();
    _answerAll(planned);
    await planned.settled;
    final session = await deck.session();

    final shown = <String>[];
    for (final answer in [_dontKnow, _know, _know]) {
      shown.add(_current(session));
      session.answer(answer);
    }
    final first = 'c${_today.toString().padLeft(2, '0')}';
    final second = 'c${(_today + 1).toString().padLeft(2, '0')}';
    expect(shown, [first, second, first]);
    expect(session.state, isA<SessionComplete>());
  });

  test('a session opened with no card left today starts on the next new cards, its size holding no card, under the day\'s last card answered earlier', () async {
    final deck = await _Deck.open(_names(_today + 2));
    final first = await deck.session();
    // Control: a session with today's cards opens on them, sized, with no
    // earlier answer of the day.
    expect(first.size.cards, _today);
    expect((first.state as SessionStudying).earlier, isNull);
    _answerAll(first);
    await first.settled;

    final again = await deck.session();
    final state = again.state as SessionStudying;
    expect(
      plainText(state.current.front),
      'c${_today.toString().padLeft(2, '0')}',
    );
    expect(again.size.cards, 0);
    expect(state.earlier?.answer, Answer.know);
    // The day's count stays at today's answered cards; the new cards past
    // them count apart once answered.
    expect(
      (state.progress.done, state.progress.total, state.progress.extra),
      (_today, _today, 0),
    );
    again.answer(_know);
    expect((again.state as SessionStudying).progress.extra, 1);
  });

  test('a session shows the due cards, then the new ones, a missed card before them once its gap has passed, and one left partway leaves the new ones', () async {
    final due = _names(5);
    final deck = await _Deck.open([...due, 'n1', 'n2', 'n3', 'n4']);
    for (final front in due) {
      await deck.answer(front, DateTime.utc(2026, 10, 12, 9));
    }
    final session = await deck.session();
    // Every gap is three cards under a source whose every draw is 0.
    final shown = <String>[];
    void show(Answer answer) {
      shown.add(_current(session));
      session.answer(answer);
    }

    for (final answer in [_know, _know, _know, _dontKnow, _know, _dontKnow]) {
      show(answer);
    }
    expect(shown, [...due, 'n1']);
    show(_know);
    show(_know);
    expect(shown.skip(6), ['n2', due[3]]);
    await session.settled;

    // Reopened, only new cards are left, the missed one, which this scheduler
    // makes due again within the day, before those not yet seen.
    final again = await deck.session();
    final left = <String>[];
    while (again.state is SessionStudying) {
      left.add(_current(again));
      again.answer(_know);
    }
    expect(left, ['n1', 'n3', 'n4']);
  });

  test('due cards past the day\'s reviews wait with their due time, and the next session takes them, earliest due first, before the new cards', () async {
    final names = _names(_todaysReviews + 2);
    final deck = await _Deck.open([...names, 'new']);
    // Each due an hour before the one before it, so the first two read wait.
    for (final (index, front) in names.indexed) {
      await deck.answer(
        front,
        DateTime.utc(2026, 10, 12, 9).subtract(Duration(hours: index)),
        duration: _answerTime,
      );
    }
    final session = await deck.session();
    expect(session.size.cards, _todaysReviews);
    final studied = <String>{};
    while (session.state is SessionStudying) {
      studied.add(_current(session));
      session.answer(_know);
    }
    await session.settled;
    expect(studied, names.skip(2).toSet());
    expect(session.state, isA<SessionComplete>());
    final waiting = await deck.card(names[1]);
    expect(
      (await deck.study.statesOf([waiting.id]))[waiting.id]?.due,
      DateTime.utc(2026, 10, 13, 8),
    );

    final more = await deck.session();
    final after = <String>[];
    while (more.state is SessionStudying) {
      after.add(_current(more));
      more.answer(_know);
    }
    await more.settled;
    expect(after, [names[1], names[0], 'new']);
    // Reopened too, the day is done and the three are counted apart.
    for (final done in [more, await deck.session()]) {
      final progress = (done.state as SessionComplete).progress;
      expect(
        (progress.done, progress.total, progress.extra),
        (_todaysReviews, _todaysReviews, 3),
      );
    }
  });

  test('reviews that pile up for days on end each come up, the longest waiting first', () async {
    // Thirty cards more fall due every day than the day before, and every card
    // answered falls due again the next day, so more than a day takes are due
    // on every one.
    const perDay = 30;
    const days = 4;
    final names = _names(perDay * days);
    final deck = await _Deck.open(names);
    for (final (index, front) in names.indexed) {
      await deck.answer(
        front,
        DateTime.utc(2026, 10, 13 + index ~/ perDay, 5, index % perDay),
        duration: _answerTime,
      );
    }
    final firstShown = <String>[];
    for (var day = 0; firstShown.length < names.length; day++) {
      // A card that came back takes its turn too, so half of each day at least
      // goes to the cards not shown yet.
      expect(day, lessThan((2 * names.length / _todaysReviews).ceil()));
      final now = _now.add(Duration(days: day));
      final (cards, states) = await readCards(
        DeckSelection(deck.id),
        deck.cards,
        deck.study,
      );
      final read = await readStudyDay(deck.study, now, _utc);
      final today = [
        for (final card in dayPlanOf(
          cards,
          states,
          read.day,
          const [],
        ).selected.cards)
          plainText(card.front),
      ];
      // None missed, a card takes less than that pace, so later days take more.
      expect(today.length, greaterThanOrEqualTo(_todaysReviews));
      firstShown.addAll(
        names
            .where(
              (front) => today.contains(front) && !firstShown.contains(front),
            )
            .toList(),
      );
      for (final front in today) {
        await deck.answer(front, now, duration: _answerTime);
      }
    }
    expect(firstShown, names);
  });

  test('the day\'s reviews are the longest waiting of every deck, whichever deck is studied first', () async {
    final names = _names(_todaysReviews + 12);
    final early = names.take(20).toList();
    final late = names.skip(20).toList();
    final deck = await _Deck.open(late);
    final other = await deck.cards.createDeck('German');
    for (final front in early) {
      await deck.cards.addCard(
        other.id,
        front: [TextContent(front)],
        back: [TextContent(front)],
      );
    }
    for (final (index, front) in names.indexed) {
      await deck.answer(
        front,
        DateTime.utc(2026, 10, 12, 5, index),
        duration: _answerTime,
      );
    }
    final session = await deck.session();
    expect(session.size.cards, _todaysReviews - early.length);
    _answerAll(session);
    await session.settled;
    // The other deck's cards have kept their places.
    expect(
      (await deck.session(null, DeckSelection(other.id))).size.cards,
      early.length,
    );
  });

  test('reopened with no card left, today\'s or past it, a session tells of the whole day', () async {
    final deck = await _Deck.open(['a', 'b']);
    final session = await deck.session();
    _answerAll(session);
    await session.settled;
    final again = await deck.session();
    final finish = (again.state as SessionComplete).finish;
    expect((finish.kind, finish.cards), (FinishKind.goal, 2));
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
