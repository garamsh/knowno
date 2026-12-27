import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../deck/deck.dart';
import '../../database/database.dart' show ScheduleModelRow;
import 'failure.dart';
import 'model.dart';
import 'overview.dart' show chartDays;
import 'queue.dart';
import 'rust/api/engine.dart';
import 'scheduler.dart';
import 'study_days.dart';
import 'study_goals.dart';
import 'study_repository.dart';
import 'study_time.dart';
import 'today.dart';
import 'waiting_cards.dart';

/// What a session shows.
sealed class SessionState {
  const SessionState();
}

/// The queue is being read.
final class SessionLoading extends SessionState {
  const SessionLoading();
}

/// The queue could not be read.
sealed class SessionLoadFailed extends SessionState {
  const SessionLoadFailed();
}

/// The decks' cards could not be read.
final class CardsUnreadable extends SessionLoadFailed {
  const CardsUnreadable(this.failure);

  final DeckFailure failure;
}

/// The cards' scheduling states could not be read.
final class StatesUnreadable extends SessionLoadFailed {
  const StatesUnreadable(this.failure);

  final StudyFailure failure;
}

/// [current] is on screen, below every card answered so far in [previous].
final class SessionStudying extends SessionState {
  const SessionStudying(
    this.current,
    this.previous,
    this.progress, {
    required this.more,
    this.earlier,
  });

  final Card current;

  /// Oldest first.
  final List<PreviousCard> previous;
  final SessionProgress progress;

  /// Whether another card is left after [current]: one in the queue, or one of
  /// the day's not known yet.
  final bool more;

  /// Before the session's first answer, the day's last answer given in an
  /// earlier session; otherwise null.
  final EarlierAnswer? earlier;
}

/// The day's last answer to a card of the session's decks, given before the
/// session opened: shown in the previous card's place until the session's
/// first answer, and not changed from there.
final class EarlierAnswer {
  const EarlierAnswer(this.card, this.answer);

  final Card card;
  final Answer answer;
}

/// How many cards a session opened with, and the whole minutes they take at
/// the user's pace, as the today card counts them, and whether it [resumed] a
/// study day that already had cards done, which the screen announces.
final class SessionSize {
  const SessionSize({
    required this.cards,
    required this.minutes,
    this.resumed = false,
  });

  final int cards;
  final int minutes;

  /// Whether a card of the day was done when the session opened, so the
  /// session goes on with the day rather than starting it.
  final bool resumed;

  @override
  bool operator ==(Object other) =>
      other is SessionSize &&
      other.cards == cards &&
      other.minutes == minutes &&
      other.resumed == resumed;

  @override
  int get hashCode => Object.hash(cards, minutes, resumed);
}

/// No card of the session is left: the screen shows its [finish].
final class SessionComplete extends SessionState {
  const SessionComplete(this.finish, this.previous, this.progress);

  final SessionFinish finish;

  /// Every answer given in the session, oldest first.
  final List<PreviousCard> previous;
  final SessionProgress progress;
}

/// No card is left to take and none of the decks' cards was answered today,
/// or the decks hold no card at all, [cardless].
final class SessionEmpty extends SessionState {
  const SessionEmpty({required this.cardless});

  final bool cardless;
}

/// An answer given in this session, shown above the current card.
final class PreviousCard {
  const PreviousCard({
    required this.position,
    required this.card,
    required this.answer,
    required this.changed,
  });

  /// Where the answer stands among the session's answers, first at 0; what
  /// [StudySession.toggle] takes.
  final int position;
  final Card card;
  final Answer answer;

  /// Whether [answer] differs from the answer first given.
  final bool changed;
}

/// How many of the day's cards are done, out of the day's cards: done and
/// left, as today's list (`todayOf`) places them; and apart from them, how
/// many cards were studied past the day's plan.
final class SessionProgress {
  const SessionProgress(this.done, this.total, {required this.extra});

  /// The day's cards with a "Know" today, in this session or an earlier one.
  final int done;

  /// The day's cards: those of the decks answered today before the session
  /// opened and within the day's plan, and the queue it opened with.
  final int total;

  /// The cards of the decks answered today past the day's plan, in this
  /// session or an earlier one ([StudyDay.extra]).
  final int extra;
}

/// What a session's end finished (ADR 0343).
enum FinishKind {
  /// The day's goal over every deck.
  goal,

  /// The session's decks alone: cards of others are left today.
  decks,

  /// Cards past the day's goal.
  extra,
}

/// What the finished screen says of a session and its study day.
final class SessionFinish {
  const SessionFinish({
    required this.kind,
    required this.cards,
    required this.timeSpent,
    required this.streak,
    required this.week,
    required this.grass,
    required this.grew,
    required this.left,
    required this.metFrom,
  });

  final FinishKind kind;

  /// The cards answered, each once however often, and the time they were on
  /// screen: the whole day's over every deck where it finished the goal, and
  /// the session's own otherwise.
  final int cards;
  final Duration timeSpent;

  /// Study days in a row whose goal was met, as 홈 counts them. After an answer
  /// given once the day the session opened in was over, that is what is stored,
  /// so it is right once the answer is ([StudySession.settled]).
  final int streak;

  /// How each of the last [chartDays] study days stands, as 홈 draws them,
  /// today's last.
  final List<({DateTime date, DayState state})> week;

  /// The cards left today, and the whole minutes they take. After an answer
  /// given once the day the session opened in was over, they are the new day's
  /// over every deck; null until that answer is stored and they are counted,
  /// when [streak], [week] and [grass] are not known either.
  final ({int cards, int minutes})? left;

  /// How many days the grass on 홈 has grown by, today's included once its goal
  /// is met, and whether that is one more; none while [left] is null.
  final int grass;
  final bool grew;

  /// How far today's goal was done when the session opened, from 0 to 1, where
  /// the session's own answers then met it, and null otherwise, as after an
  /// answer given once that day was over.
  final double? metFrom;
}

/// An answer given in this session and the [review] that records it.
final class _Answered {
  _Answered(this.card, this.review) : first = review.answer;

  final Card card;
  Review review;
  final Answer first;

  Answer get answer => review.answer;

  void toggle() => review = review.withAnswer(switch (answer) {
    Answer.know => Answer.dontKnow,
    Answer.dontKnow => Answer.know,
  });
}

/// One study session over one or more decks.
///
/// It shows the cards left today, then what they finished. A session that opens
/// with no card left today takes the cards past today's instead: the due ones,
/// earliest due first, then the new ones, oldest first, each answer recorded
/// as any other.
///
/// Every random choice, the queue's order, each re-show gap and each answer's
/// fuzz factor, is drawn from the one [Random] the session receives.
///
/// Every answer and every toggle changes the session at once. The engine calls
/// and the write that follow run afterwards, one at a time in the order given,
/// behind those of every session over the same [StudyRepository], which holds
/// its reads until they land; a [StudyFailure] they raise goes to [onFailure].
/// Any other error [StudyRepository.queueWrite] reports, and the writes after
/// it still run.
class StudySession extends ChangeNotifier {
  StudySession({
    required DeckSelection decks,
    required DeckRepository cards,
    required this._repository,
    required this._scheduler,
    required this._clock,
    required this._random,
    required this._onFailure,
    this._offsetAt = localOffsetAt,
  }) : _cards = cards {
    _load(decks, cards);
  }

  final DeckRepository _cards;
  final StudyRepository _repository;
  final Random _random;
  final Scheduler _scheduler;
  final DateTime Function() _clock;
  final void Function(StudyFailure failure) _onFailure;
  final UtcOffsetAt _offsetAt;

  SessionLoadFailed? _loadFailure;
  bool _loaded = false;

  /// Whether the decks held no card when the session opened.
  bool _cardless = false;

  /// The card on screen, then the cards still to show.
  final _queue = <Card>[];

  /// The cards answered today that wait to be shown again, apart from [_queue],
  /// under FSRS-7; under FSRS-6 a missed card waits in [_queue].
  final _waiting = WaitingCards();

  /// The models the account has run.
  var _models = const <ScheduleModelRow>[];

  /// The day's cards, each once: those answered today before the session
  /// opened within the day's plan, and the queue it opened with.
  final _dayCards = <CardId>{};

  /// The cards past the day's plan, each once: those answered today before
  /// the session opened past it, and those taken past today's since.
  final _extraCards = <CardId>{};

  /// Each card's stored state when the session opened; a new card is absent.
  final _before = <CardId, CardState>{};

  /// Every answer stored before the session opened to each card answered in the
  /// day by then, which its time to be shown again is computed from.
  var _history = const <CardId, List<GivenAnswer>>{};

  /// The time the answers stored in the day before the session opened took, in
  /// any deck, as [_studied] counts it.
  var _storedMs = 0;

  /// The daily study minutes.
  var _dailyMinutes = 0;
  final _answers = <_Answered>[];
  late DateTime _shownAt;

  /// When the app last left the foreground while the card on screen waited,
  /// or null while it is in the foreground.
  DateTime? _pausedAt;

  /// The time out of the foreground since the card on screen was shown,
  /// up to [_pausedAt].
  var _away = Duration.zero;
  bool _disposed = false;
  Future<void> _writes = Future.value();

  /// The answers stored today for the decks' cards before the session
  /// opened, oldest first.
  var _storedToday = const <StoredAnswer>[];

  /// The cards those answers are to, each once, in the order first answered.
  var _answeredToday = const <Card>[];

  /// The study day the session opened in, which today's list reads.
  late StudyDay _day;

  /// How the day's goal over every deck stands as the session goes on.
  late SessionGoal _goal;

  /// The cards left today in other decks, and the minutes they take.
  var _elsewhere = (cards: 0, minutes: 0);

  /// Every answer stored today before the session opened, whatever its deck.
  var _storedInDay = const <StoredAnswer>[];

  /// Whether the session opened on a day with cards left and a goal not met
  /// yet, which its answers can finish.
  var _unfinished = false;

  /// The states of the study days before the one the session opened in, back
  /// to the day that ends the streak and over [chartDays], oldest first.
  var _daysBefore = const <DayState>[];

  /// The grass on 홈 of those days.
  var _grassBefore = 0;

  /// The states of the study days up to the one holding now, [date], oldest
  /// first, as 홈 counts the streak from them and draws them, once an answer
  /// given after the day the session opened in is stored; null until then.
  ({
    DateTime date,
    List<DayState> states,
    int grassBefore,
    ({int cards, int minutes}) left,
  })?
  _daysNow;

  /// Whether an answer was given or changed after the day the session opened in.
  var _answeredLate = false;

  /// Whether the day the session opened in is over.
  bool get dayOver => !_clock().isBefore(_day.end);

  /// Whether the day the session opened in was met, which it stays once it is
  /// ([DayMet]).
  var _met = false;

  /// How far the day's goal was done when the session opened, from 0 to 1, or
  /// null where it was met already.
  double? _openedAt;

  /// The session's size when it opened.
  var _size = const SessionSize(cards: 0, minutes: 0);

  /// The session's size when it opened; zero cards until it has loaded.
  SessionSize get size => _size;

  /// The day's last answer stored before the session opened, if any.
  EarlierAnswer? _earlier;

  SessionState get state {
    if (_loadFailure case final failure?) return failure;
    if (!_loaded) return const SessionLoading();
    final previous = [
      for (final (position, answered) in _answers.indexed)
        PreviousCard(
          position: position,
          card: answered.card,
          answer: answered.answer,
          changed: answered.answer != answered.first,
        ),
    ];
    final answered = {
      for (final stored in _storedToday) stored.card,
      for (final answered in _answers) answered.card.id,
    };
    final progress = SessionProgress(
      _doneToday,
      _dayCards.length,
      extra: _extraCards.where(answered.contains).length,
    );
    if (_queue.isEmpty) {
      return answered.isEmpty
          ? SessionEmpty(cardless: _cardless)
          : SessionComplete(_finish(), previous, progress);
    }
    return SessionStudying(
      _queue.first,
      previous,
      progress,
      more:
          _queue.length > 1 ||
          _today.entries.any(
            (place) =>
                place.value != Today.done && place.key != _queue.first.id,
          ),
      earlier: _answers.isEmpty ? _earlier : null,
    );
  }

  /// Today's list: where each of the day's cards stands.
  Map<CardId, Today> get _today => todayOf(_dayCards, _before, [
    for (final stored in _storedToday)
      (card: stored.card, answer: stored.answer, at: stored.at),
    // The session's own answers count in the day it opened in, whatever
    // their time, so a session open across 04:00 goes on counting.
    for (final answered in _answers)
      (
        card: answered.card.id,
        answer: answered.answer,
        at: _inDay(answered.review.reviewedAt),
      ),
  ], _day);

  /// How many of the day's cards are done.
  int get _doneToday =>
      _today.values.where((place) => place == Today.done).length;

  /// What the session finished, once no card of its own is left.
  SessionFinish _finish() {
    final now = _daysNow;
    final left = _answeredLate ? now?.left : _elsewhere;
    // Its own cards are done, whatever the day has left.
    final kind = left == null || left.cards > 0
        ? FinishKind.decks
        : _unfinished || _answers.isEmpty
        ? FinishKind.goal
        : FinishKind.extra;
    // A session with no answer of its own has the day's to tell.
    final stored = switch (kind) {
      FinishKind.goal => _storedInDay,
      _ when _answers.isEmpty => _storedToday,
      _ => const <StoredAnswer>[],
    };
    final goal = _goal.at(_doneToday);
    final today = _met
        ? const DayMet()
        : goal.goal > 0
        ? DayPartly(finished: goal.finished, goal: goal.goal)
        : const DayRest();
    final shown = now?.states ?? [..._daysBefore, today];
    final date = now?.date ?? goal.date;
    final week = shown.sublist(shown.length - chartDays);
    final grassBefore = now?.grassBefore ?? _grassBefore;
    final grass = left == null ? 0 : grassWith(grassBefore, shown.last);
    return SessionFinish(
      kind: kind,
      cards: {
        for (final answer in stored) answer.card,
        for (final answered in _answers) answered.card.id,
      }.length,
      timeSpent: [
        for (final answer in stored) answer.duration,
        for (final answered in _answers) answered.review.duration,
      ].fold(Duration.zero, (sum, duration) => sum + duration),
      metFrom: _met && _answers.isNotEmpty && !_answeredLate ? _openedAt : null,
      streak: streakOf([
        ...shown,
        // Past the day's end it can no longer be met.
        if (now == null && dayOver) const DayMissed(),
      ]),
      week: [
        for (final (index, state) in week.indexed)
          (
            date: DateTime.utc(
              date.year,
              date.month,
              date.day - (week.length - 1 - index),
            ),
            state: state,
          ),
      ],
      grass: grass,
      grew: grass > grassBefore,
      left: left,
    );
  }

  /// [at], or the nearest second of the study day the session opened in when
  /// [at] is outside it.
  DateTime _inDay(DateTime at) {
    if (at.isBefore(_day.start)) return _day.start;
    return at.isBefore(_day.end)
        ? at
        : _day.end.subtract(const Duration(seconds: 1));
  }

  /// Completes when every answer and toggle given so far has been written or
  /// reported.
  Future<void> get settled => _writes;

  /// Answers the card on screen and shows the next.
  void answer(Answer answer) {
    if (state is! SessionStudying) return;
    final now = _clock();
    final card = _queue.removeAt(0);
    _answers.add(
      _Answered(
        card,
        Review(
          id: _repository.newReviewId(),
          cardId: card.id,
          answer: answer,
          reviewedAt: now,
          duration: _onScreen(now),
          fuzzFactor: FuzzFactor.draw(_random),
        ),
      ),
    );
    _putBack(card);
    _bringWaiting(now);
    _show(now);
    _meet();
    // Before the listeners, which may wait for it ([settled]).
    _write(card.id);
    notifyListeners();
  }

  /// Stops the clock of the card on screen while the app is out of the
  /// foreground, so an answer's duration counts only the time it was in it.
  void pause() => _pausedAt ??= _clock();

  /// Starts the clock of the card on screen again as the app comes back to
  /// the foreground.
  void resume() {
    if (_pausedAt case final since?) _away += _clock().difference(since);
    _pausedAt = null;
  }

  /// Puts [card] back after its last answer when the day shows it again: at the
  /// time the engine sets, or, missed under FSRS-6, after a gap of other cards.
  /// A card studied past the day's plan is not shown again once known.
  void _putBack(Card card) {
    final answers = [
      ...?_history[card.id],
      for (final answered in _answers)
        if (answered.card.id == card.id)
          (answer: answered.answer, at: answered.review.reviewedAt),
    ];
    final missed = answers.last.answer == Answer.dontKnow;
    if (!missed && _extraCards.contains(card.id)) return;
    final repeat = _repeatAt(card.id, answers);
    if (repeat == null) {
      if (missed) reinsert(_queue, card, _random);
      return;
    }
    _waiting.add(
      card,
      missed: missed,
      answeredAt: answers.last.at,
      repeat: repeat,
      answered: _answers.lastIndexWhere((last) => last.card.id == card.id) + 1,
    );
  }

  /// When [card] is shown again after [answers], null when the engine sets no
  /// time. A refusal of the engine sets none too: the write of the same answers
  /// reports it.
  DayRepeat? _repeatAt(CardId card, List<GivenAnswer> answers) {
    try {
      return _scheduler.repeatAt(
        _history.containsKey(card) ? null : _before[card],
        answers,
        _models,
        dayStart: _day.start,
        dayEnd: _day.end,
      );
    } on StudyFailure {
      return null;
    }
  }

  /// Brings the waiting card to show at [now], if one is, ahead of the queue.
  void _bringWaiting(DateTime now) {
    final card = _waiting.next(
      now,
      answered: _answers.length,
      nothingElse: _queue.isEmpty,
      timeLeft: _studied < _dailyMinutes * Duration.millisecondsPerMinute,
    );
    if (card != null) _queue.insert(0, card);
  }

  /// The time the day's answers took, in milliseconds, each up to
  /// [answerCapMs], those to cards past the day's plan left out.
  int get _studied => _answers
      .where((answered) => !_extraCards.contains(answered.card.id))
      .fold(
        _storedMs,
        (sum, answered) => sum + cappedMs(answered.review.duration),
      );

  /// Starts the clock of the next card shown, at [now].
  void _show(DateTime now) {
    _shownAt = now;
    _away = Duration.zero;
    if (_pausedAt != null) _pausedAt = now;
  }

  /// The time the card on screen has been shown at [now] with the app in the
  /// foreground.
  Duration _onScreen(DateTime now) {
    final away = switch (_pausedAt) {
      final since? => _away + now.difference(since),
      null => _away,
    };
    final shown = now.difference(_shownAt) - away;
    return shown.isNegative ? Duration.zero : shown;
  }

  /// Toggles the answer at [position] between "Know" and "Don't know".
  ///
  /// The answer is rescheduled by replaying its card's answers in this
  /// session, each with the fuzz factor drawn when it was given. A toggle to
  /// "Don't know" of a card's last answer puts the card back as an answer
  /// would; one to "Know" puts it
  /// back for the time that answer sets, if that is in the day. A card already
  /// on screen again stays there.
  void toggle(int position) {
    if (!_loaded) return;
    final answered = _answers[position]..toggle();
    final card = answered.card;
    final isLast = !_answers
        .skip(position + 1)
        .any((later) => later.card.id == card.id);
    _toggleQueued(card, answered.answer, isLast);
    _meet();
    _write(card.id);
    notifyListeners();
  }

  /// Changes the answer at [position] to [answer], as [toggle] does; an
  /// answer that already stands as [answer] is left as it is.
  void redecide(int position, Answer answer) {
    if (!_loaded || _answers[position].answer == answer) return;
    toggle(position);
  }

  /// Moves [card] to where its answers now leave it, after a toggle to [answer]
  /// of its last one when [isLast].
  void _toggleQueued(Card card, Answer answer, bool isLast) {
    if (_queue.firstOrNull?.id == card.id) return;
    if (!isLast) {
      if (_waiting.remove(card.id)) _putBack(card);
      return;
    }
    final queued = _queue.indexWhere((queued) => queued.id == card.id);
    if (answer == Answer.dontKnow && queued != -1) return;
    if (queued != -1) _queue.removeAt(queued);
    _waiting.remove(card.id);
    final ended = _queue.isEmpty;
    _putBack(card);
    if (!ended || answer == Answer.know) return;
    final now = _clock();
    _bringWaiting(now);
    _show(now);
  }

  Future<void> _load(DeckSelection decks, DeckRepository cards) async {
    try {
      final now = _clock();
      await _repository.settleGoals(now, _offsetAt);
      final (read, states) = await readCards(decks, cards, _repository);
      final start = studyDayStart(now, _offsetAt);
      final (:day, :load, started: _, :dailyMinutes) = await readStudyDay(
        _repository,
        now,
        _offsetAt,
      );
      _cardless = read.isEmpty;
      final byId = {for (final card in read) card.id: card};
      final storedSince = await _repository.answersSince(start);
      _storedToday = [
        for (final stored in storedSince)
          if (byId.containsKey(stored.card)) stored,
      ];
      _answeredToday = [
        for (final id in {for (final stored in _storedToday) stored.card})
          byId[id]!,
      ];
      if (_storedToday.lastOrNull case final last?) {
        _earlier = EarlierAnswer(byId[last.card]!, last.answer);
      }
      _day = day;
      final days = await readRecentDays(
        _repository,
        now,
        offsetAt: _offsetAt,
        atLeast: chartDays,
      );
      _daysBefore = days.sublist(0, days.length - 1);
      _grassBefore = await readGrassBefore(
        _repository,
        now,
        offsetAt: _offsetAt,
      );
      _met = days.last is DayMet;
      _before.addAll(states);
      _dailyMinutes = dailyMinutes;
      _storedMs = [
        for (final stored in storedSince)
          if (!day.extra.contains(stored.card)) cappedMs(stored.duration),
      ].fold(0, (sum, ms) => sum + ms);
      _history = await _repository.answersTo([
        for (final card in _answeredToday) card.id,
      ]);
      final plan = dayPlanOf(read, states, day, [
        for (final stored in _storedToday)
          (card: stored.card, answer: stored.answer, at: stored.at),
      ]);
      _storedInDay = storedSince;
      final own = (plan: plan, fresh: _freshIn(plan, states));
      final every = await cards.everyDeck();
      final (
        plan: whole,
        fresh: wholeFresh,
      ) = every == null || setEquals(every.ids, decks.ids)
          ? own
          : await _planOver(_repository, every, _day, storedSince);
      _queue.addAll(orderQueue(plan.selected, _random));
      _models = await _repository.scheduleModels();
      plan.relearn.forEach(_putBack);
      _answeredToday
          .where((card) => plan.done.contains(card.id))
          .forEach(_putBack);
      _dayCards.addAll([
        for (final card in _answeredToday)
          if (!plan.extra.contains(card.id)) card.id,
        for (final card in [..._queue, ..._waiting.cards]) card.id,
      ]);
      _extraCards.addAll(plan.extra);
      _goal = SessionGoal(
        date: studyDateOf(start, _offsetAt),
        done: whole.done.length - _doneToday,
        total: whole.done.length + whole.left,
      );
      final opened = _goal.at(_doneToday);
      _openedAt = _met
          ? null
          : opened.goal > 0
          ? opened.finished / opened.goal
          : 0;
      final fresh = max(0, wholeFresh - own.fresh);
      final elsewhere = max(0, whole.left - plan.left);
      _elsewhere = (
        cards: elsewhere,
        minutes: load.pace.minutes(reviews: elsewhere - fresh, fresh: fresh),
      );
      _unfinished = whole.left > 0 && !(keepsGoal(_goal.at(0).date) && _met);
      final taken = {
        for (final card in [..._queue, ..._waiting.cards]) card.id,
      };
      final more = [
        ...plan.selected.waiting,
        for (final card in newCards(read, states))
          if (!taken.contains(card.id)) card,
      ];
      final queuedNew = _queue
          .where((card) => !states.containsKey(card.id))
          .length;
      _size = SessionSize(
        cards: _queue.length,
        minutes: load.pace.minutes(
          reviews: _queue.length - queuedNew,
          fresh: queuedNew,
        ),
        resumed: plan.done.isNotEmpty,
      );
      _bringWaiting(now);
      // Opening the screen with no card left today is the choice to go on.
      if (_queue.isEmpty) {
        _queue.addAll(more);
        _extraCards.addAll([for (final card in more) card.id]);
      }
      _show(now);
      _loaded = true;
    } on DeckFailure catch (failure) {
      _loadFailure = CardsUnreadable(failure);
    } on StudyFailure catch (failure) {
      _loadFailure = StatesUnreadable(failure);
    }
    // The screen may have closed while the queue was read.
    if (!_disposed) notifyListeners();
  }

  /// The cards of [plan] left that hold no state in [states], so are new.
  static int _freshIn(DayPlan plan, Map<CardId, CardState> states) =>
      plan.selected.cards.where((card) => !states.containsKey(card.id)).length;

  /// The plan of [day] over [decks], the decks of the account, with the
  /// [stored] answers of the day, and how many of the cards it has left are
  /// new.
  Future<({DayPlan plan, int fresh})> _planOver(
    StudyRepository repository,
    DeckSelection decks,
    StudyDay day,
    List<StoredAnswer> stored,
  ) async {
    final (read, states) = await readDatedCards(decks, _cards, repository);
    final ids = {for (final card in read) card.id};
    final plan = dayPlanOf(read, states, day, [
      for (final answer in stored)
        if (ids.contains(answer.card))
          (card: answer.card, answer: answer.answer, at: answer.at),
    ]);
    return (plan: plan, fresh: _freshIn(plan, states));
  }

  /// Stops notifying listeners. Writes already queued still run.
  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  /// The plan of the study day holding [now] over every deck, from what
  /// [repository] reads, and the whole minutes the cards it has left take; null
  /// while the day holds no answer.
  Future<({DateTime date, DayPlan plan, int minutes})?> _dayOn(
    StudyRepository repository,
    DateTime now,
  ) async {
    final (:day, :load, started: _, dailyMinutes: _) = await readStudyDay(
      repository,
      now,
      _offsetAt,
    );
    final stored = await repository.answersSince(day.start);
    if (stored.isEmpty) return null;
    final every = await _cards.everyDeck();
    if (every == null) return null;
    final (:plan, :fresh) = await _planOver(repository, every, day, stored);
    return (
      date: studyDateOf(day.start, _offsetAt),
      plan: plan,
      minutes: load.pace.minutes(reviews: plan.left - fresh, fresh: fresh),
    );
  }

  /// The goal of the study day holding [now], as [_dayOn] reads it.
  Future<DayGoal?> _goalOn(StudyRepository repository, DateTime now) async =>
      switch (await _dayOn(repository, now)) {
        (:final date, :final plan, minutes: _) => DayGoal(
          date: date,
          done: plan.done.length,
          left: plan.left,
          answered: true,
        ),
        null => null,
      };

  /// Meets the day once its goal is, before the listeners read the streak. A
  /// day whose goal is not kept is met by its first answer. An answer too long
  /// after the day meets it no more ([stillFinishes]).
  void _meet() {
    if (!stillFinishes(_day.end, _clock())) return;
    final goal = _goal.at(_doneToday);
    _met = _met || goal.met || !keepsGoal(goal.date);
  }

  /// Queues the rescheduling of [card] behind every earlier write to the
  /// repository, this session's and any closed one's: its written answers in
  /// this session, as they stand now, stored with the state all its answers
  /// lead to and the day's goal as they leave it: of the day the session opened
  /// in, while the answer still finishes it ([stillFinishes]), and once that
  /// day is over, of the day it is given in. The streak is then read from what
  /// is stored.
  void _write(CardId card) {
    final history = [
      for (final answered in _answers)
        if (answered.card.id == card) answered.review,
    ];
    final now = _clock();
    final opened = stillFinishes(_day.end, now) ? _goal.at(_doneToday) : null;
    final over = dayOver;
    if (over) {
      _answeredLate = true;
      _daysNow = null;
    }
    _writes = _repository.queueWrite(() async {
      try {
        await _repository.record(
          card,
          history,
          _scheduler.fold,
          at: _clock(),
          goals: (repository) async => [
            ?opened,
            if (over) ?await _goalOn(repository, now),
          ],
        );
      } on StudyFailure catch (failure) {
        _onFailure(failure);
      }
    });
    if (over) _writes = _writes.then((_) => _readDaysNow(now));
  }

  /// Reads the study days, and what today has left, as they are stored at
  /// [now]. Where they cannot be read, they stay unknown.
  Future<void> _readDaysNow(DateTime now) async {
    try {
      final today = await _dayOn(_repository, now);
      // Without the answer stored the day is not counted.
      if (today == null) return;
      _daysNow = (
        date: studyDateOf(studyDayStart(now, _offsetAt), _offsetAt),
        states: await readRecentDays(
          _repository,
          now,
          offsetAt: _offsetAt,
          atLeast: chartDays,
        ),
        grassBefore: await readGrassBefore(
          _repository,
          now,
          offsetAt: _offsetAt,
        ),
        left: (cards: today.plan.left, minutes: today.minutes),
      );
    } on DeckFailure {
      return;
    } on StudyFailure {
      return;
    }
    if (!_disposed) notifyListeners();
  }
}
