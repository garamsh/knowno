import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../deck/deck.dart';
import '../../database/database.dart' show ScheduleModelRow;
import 'day_count.dart';
import 'day_progress.dart';
import 'exam_today.dart';
import 'failure.dart';
import 'model.dart';
import 'queue.dart';
import 'rust/api/engine.dart';
import 'scheduler.dart';
import 'study_goals.dart';
import 'study_order.dart';
import 'study_repository.dart';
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

/// What a session stops to say in the next card's place, until it goes on
/// ([StudySession.goOn]).
enum SessionMoment {
  /// The day's goal was reached by the answer just given.
  goalReached,

  /// The last of a backlog's reviews was answered just now.
  backlogDone,
}

/// [current] is on screen, below every card answered so far in [previous].
final class SessionStudying extends SessionState {
  const SessionStudying(
    this.current,
    this.previous,
    this.progress, {
    required this.more,
    this.moment,
    this.earlier,
  });

  final Card current;

  /// Oldest first.
  final List<PreviousCard> previous;
  final SessionProgress progress;

  /// Whether another card is left after [current].
  final bool more;

  /// What stands in [current]'s place until the session goes on, if anything.
  final SessionMoment? moment;

  /// Before the session's first answer, the day's last answer given in an
  /// earlier session; otherwise null.
  final EarlierAnswer? earlier;
}

/// No card of the session's decks is left to take.
final class SessionAllSeen extends SessionState {
  const SessionAllSeen(
    this.previous,
    this.progress, {
    required this.noteOnly,
    this.moment,
  });

  /// Every answer given in the session, oldest first.
  final List<PreviousCard> previous;
  final SessionProgress progress;

  /// As [SessionStudying.moment], where the last card's answer made one.
  final SessionMoment? moment;

  /// Whether only the session's one note ran out, another holding a card left
  /// to take today, and the day's goal was not reached by the last answer.
  final bool noteOnly;
}

/// The day's last answer to a card of the session's decks, given before the
/// session opened: shown in the previous card's place until the session's
/// first answer, and not changed from there.
final class EarlierAnswer {
  const EarlierAnswer(this.card, this.answer);

  final Card card;
  final Answer answer;
}

/// The session's decks hold no card at all.
final class SessionEmpty extends SessionState {
  const SessionEmpty();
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

/// The cards answered "Know" today, each once across every deck, the day's
/// goal, how many cards the decks held as the session opened, and how many of
/// those the user knows now (`knownCardsOf`).
final class SessionProgress {
  const SessionProgress(this.finished, this.goal, this.cards, this.known);

  final int finished;
  final int goal;
  final int cards;
  final int known;

  bool get reached => finished >= goal;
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
/// It takes the day's reviews, then the new cards, oldest first, then the
/// others, the least likely to be recalled first, until the user leaves or
/// none is left (ADR 0366); a card answered in the day comes back at the time
/// the engine sets, ahead of them. Once the day has drawn its goal's cards
/// without finishing it, only the cards still missed are shown (ADR 0389).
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
    required this._decks,
    required DeckRepository cards,
    required this._repository,
    required this._scheduler,
    required this._clock,
    required this._random,
    required this._onFailure,
    this._offsetAt = localOffsetAt,
  }) : _cards = cards {
    _load(_decks, cards);
  }

  final DeckSelection _decks;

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

  /// Whether the session is over one note while another held a card left to
  /// take as it opened: one not answered in the day, or answered "Don't know".
  bool _leftElsewhere = false;

  bool get _noteOnly => _leftElsewhere && _moment != SessionMoment.goalReached;

  /// The card on screen, then the cards still to show.
  final _queue = <Card>[];

  /// The cards answered today that wait to be shown again, apart from [_queue],
  /// under FSRS-7; under FSRS-6 a missed card waits in [_queue].
  final _waiting = WaitingCards();

  /// The models the account has run.
  var _models = const <ScheduleModelRow>[];

  /// The cards to take once [_queue] first runs out, in the order taken.
  var _early = const <Card>[];
  var _earlyTaken = false;

  /// The reviews the session opened with that are not answered yet, where the
  /// day's were more than its goal.
  final _backlog = <CardId>{};

  /// What the session stops to say, until it goes on.
  SessionMoment? _moment;

  /// Each card's stored state when the session opened; a new card is absent.
  final _before = <CardId, CardState>{};

  /// Every answer stored before the session opened to each card answered in the
  /// day by then, which its time to be shown again is computed from.
  var _history = const <CardId, List<GivenAnswer>>{};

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

  /// The study day the session opened in.
  late StudyDay _day;

  /// The goal over every deck as the day stood when the session opened.
  late int _goal;

  /// Whether the day had reviews due, without which one answer meets it.
  late bool _reviewsDue;

  /// The answers given in the day before the session opened, to every deck.
  var _answersInDay = const <({CardId card, Answer answer})>[];

  /// How many cards the decks held when the session opened.
  var _cardCount = 0;

  /// The cards the user knows: counted as the session opened, then changed
  /// only by its answers, so a card falling due while it is open stays.
  var _known = <CardId>{};

  /// Whether the day's goal was reached, by the time the session opened or in
  /// it, which holds it to no card again.
  bool _filled = false;

  /// Whether the day the session opened in is over.
  bool get dayOver => !_clock().isBefore(_day.end);

  /// The day's last answer stored before the session opened, if any.
  EarlierAnswer? _earlier;

  SessionState get state {
    if (_loadFailure case final failure?) return failure;
    if (!_loaded) return const SessionLoading();
    if (_cardless) return const SessionEmpty();
    final previous = [
      for (final (position, answered) in _answers.indexed)
        PreviousCard(
          position: position,
          card: answered.card,
          answer: answered.answer,
          changed: answered.answer != answered.first,
        ),
    ];
    final progress = SessionProgress(
      _count.finished.length,
      _goal,
      _cardCount,
      _known.length,
    );
    if (_queue.isEmpty) {
      return SessionAllSeen(
        previous,
        progress,
        noteOnly: _noteOnly,
        moment: _moment,
      );
    }
    return SessionStudying(
      _queue.first,
      previous,
      progress,
      more:
          _queue.length > 1 ||
          _waiting.cards.isNotEmpty ||
          (!_earlyTaken && _early.isNotEmpty),
      moment: _moment,
      earlier: _answers.isEmpty ? _earlier : null,
    );
  }

  /// The day's count over every deck. The session's own answers count in the
  /// day it opened in, whatever their time, so a session open across 04:00
  /// goes on counting.
  DayCount get _count => dayCountOf([
    ..._answersInDay,
    for (final answered in _answers)
      (card: answered.card.id, answer: answered.answer),
  ]);

  /// Whether the day the session opened in is met, or its cards meet it.
  bool get _meets {
    final finished = _count.finished.length;
    return finished > 0 && (!_reviewsDue || finished >= _goal);
  }

  /// The cards the session holds to, once the day has drawn its goal's cards
  /// without finishing it: those still missed. Empty while it takes its cards
  /// as ever, which it also does with no missed card of its own.
  Set<CardId> get _held {
    final count = _count;
    if (!holdsMissed(
      drawn: count.drawn.length,
      finished: count.finished.length,
      goal: _goal,
      filled: _filled,
    )) {
      return const {};
    }
    final missed = count.drawn.difference(count.finished);
    return {
      for (final card in _queue.followedBy(_waiting.missed))
        if (missed.contains(card.id)) card.id,
    };
  }

  /// Stops for the goal's card where the answers just reached it, once.
  bool _reachGoal() {
    if (_filled || _goal == 0 || _count.finished.length < _goal) return false;
    _filled = true;
    _moment = SessionMoment.goalReached;
    return true;
  }

  /// Goes on past the [SessionMoment] on screen.
  void goOn() {
    if (_moment == null) return;
    _moment = null;
    _show(_clock());
    notifyListeners();
  }

  /// Whether the session has an answer to tell of as it is left.
  bool get answered => _answers.isNotEmpty;

  /// The calendar date the next review is due on, the day after the session's
  /// at the earliest, once every answer is stored; null where no card has one.
  /// Where only the session's note ran out, it is the next review of that note.
  ///
  /// A failed read throws the `StudyFailure` that reports it.
  Future<DateTime?> nextReview() async {
    await settled;
    var states = await _repository.allStates();
    if (_noteOnly) {
      final own = (await _repository.liveCards(_decks.ids)).toSet();
      states = {
        for (final MapEntry(:key, :value) in states.entries)
          if (own.contains(key)) key: value,
      };
    }
    DateTime? first;
    for (final CardState(:due) in states.values) {
      final at = due.isBefore(_day.end) ? _day.end : due;
      if (first == null || at.isBefore(first)) first = at;
    }
    return first == null
        ? null
        : studyDateOf(studyDayStart(first, _offsetAt), _offsetAt);
  }

  /// Completes when every answer and toggle given so far has been written or
  /// reported.
  Future<void> get settled => _writes;

  /// Answers the card on screen and shows the next.
  void answer(Answer answer) {
    if (state is! SessionStudying || _moment != null) return;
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
    _answerKnown(card.id, answer);
    _putBack(card);
    _bringWaiting(now);
    _show(now);
    final backlogDone =
        answer == Answer.know && _backlog.remove(card.id) && _backlog.isEmpty;
    if (_reachGoal()) {
      // The goal's card stands in the next card's place.
    } else if (backlogDone && _queue.isNotEmpty) {
      _moment = SessionMoment.backlogDone;
    }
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

  /// Counts [card] by [answer], now its latest.
  void _answerKnown(CardId card, Answer answer) =>
      answer == Answer.know ? _known.add(card) : _known.remove(card);

  /// Puts [card] back after its last answer when the day shows it again: at the
  /// time the engine sets, or, missed under FSRS-6, after a gap of other cards.
  void _putBack(Card card) {
    final answers = [
      ...?_history[card.id],
      for (final answered in _answers)
        if (answered.card.id == card.id)
          (answer: answered.answer, at: answered.review.reviewedAt),
    ];
    final missed = answers.last.answer == Answer.dontKnow;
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

  /// Brings the waiting card to show at [now], if one is, ahead of the queue,
  /// which takes the cards studied ahead where it has run out.
  void _bringWaiting(DateTime now) {
    if (_queue.isEmpty && !_earlyTaken) {
      _earlyTaken = true;
      final taken = {
        for (final answered in _answers) answered.card.id,
        for (final card in _waiting.cards) card.id,
      };
      _queue.addAll([
        for (final card in _early)
          if (!taken.contains(card.id)) card,
      ]);
    }
    final held = _held;
    final card = _waiting.next(
      now,
      answered: _answers.length,
      nothingElse: held.isEmpty
          ? _queue.isEmpty
          : !_queue.any((card) => held.contains(card.id)),
      missedOnly: held.isNotEmpty,
    );
    if (card != null) {
      _queue.insert(0, card);
    } else if (held.isNotEmpty) {
      final at = _queue.indexWhere((card) => held.contains(card.id));
      if (at > 0) _queue.insert(0, _queue.removeAt(at));
    }
  }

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
    if (isLast) _answerKnown(card.id, answered.answer);
    _toggleQueued(card, answered.answer, isLast);
    _reachGoal();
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
    // Under a moment's card the next one is not on screen yet, so it moves as
    // any other.
    if (_moment == null && _queue.firstOrNull?.id == card.id) return;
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
      _day = StudyDay(
        start: start,
        end: studyDayEnd(start, _offsetAt),
        newCardsLeft: read.length,
        extra: const {},
      );
      _cardless = read.isEmpty;
      final byId = {for (final card in read) card.id: card};
      final storedSince = await _repository.answersSince(start);
      final storedToday = [
        for (final stored in storedSince)
          if (byId.containsKey(stored.card)) stored,
      ];
      final answeredToday = [
        for (final id in {for (final stored in storedToday) stored.card})
          byId[id]!,
      ];
      if (storedToday.lastOrNull case final last?) {
        _earlier = EarlierAnswer(byId[last.card]!, last.answer);
      }
      final progress = await readDayProgress(
        cards,
        _repository,
        _scheduler,
        now,
        _offsetAt,
      );
      _goal = progress.goal;
      // A card answered and since deleted still counts, as [readDayProgress]
      // counts it.
      _answersInDay = [
        for (final stored in storedSince)
          (card: stored.card, answer: stored.answer),
      ];
      _cardCount = progress.cards;
      final every = await cards.everyDeck();
      _known = knownCardsOf(
        every == null
            ? const []
            : await _repository.liveCards(every.ids.toSet()),
        latest: await _repository.latestAnswers(),
        due: {
          for (final MapEntry(:key, :value)
              in (await _repository.allStates()).entries)
            key: value.due,
        },
        start: _day.start,
        end: _day.end,
      );
      if (decks.ids.length == 1) {
        final others = {...?(await cards.everyDeck())?.ids}
            .difference(decks.ids.toSet());
        final last = {
          for (final stored in storedSince) stored.card: stored.answer,
        };
        _leftElsewhere =
            others.isNotEmpty &&
            (await _repository.liveCards(others))
                .any((card) => last[card] != Answer.know);
      }
      _reviewsDue = progress.due > 0;
      _filled =
          _goal > 0 && progress.finished >= _goal ||
          // A day with no review due is met by one card, short of its goal.
          _reviewsDue && progress.met;
      _before.addAll(states);
      _history = await _repository.answersTo([
        for (final card in answeredToday) card.id,
      ]);
      final answeredIds = {for (final card in answeredToday) card.id};
      // A session over notes of the user's choosing keeps its own order, an
      // exam or none.
      var exam = await readExamToday(_repository, now, _offsetAt);
      if (exam != null &&
          (await cards.watchDecks().first).any(
            (deck) => !decks.ids.contains(deck.id),
          )) {
        exam = null;
      }
      bool chosen(Card card) => exam!.deckIds.contains(card.deckId);
      // A card the exam takes before it is due is queued as one due as the day
      // ends.
      var ordering = states;
      if (exam != null) {
        final dueBy = examDueBy(exam, _day.end, _offsetAt);
        ordering = {...states};
        for (final card in read.where(chosen)) {
          final state = states[card.id];
          if (state != null &&
              !state.due.isBefore(_day.end) &&
              state.due.isBefore(dueBy)) {
            ordering[card.id] = CardState(
              stability: state.stability,
              stabilityFast: state.stabilityFast,
              difficulty: state.difficulty,
              lastReview: state.lastReview,
              due: _day.end.subtract(const Duration(seconds: 1)),
            );
          }
        }
      }
      final selected = studyOrder(
        read,
        ordering,
        answered: answeredIds,
        end: _day.end,
      );
      final queue = orderQueue(selected, _random);
      final ordered = exam == null
          ? goalOrder(queue, fresh: selected.fresh, head: progress.head)
          : examOrder(
              queue,
              fresh: selected.fresh,
              head: progress.head,
              chosen: chosen,
            );
      _queue.addAll(ordered);
      if (progress.due > progress.reviews) {
        final today = _count;
        _backlog.addAll([
          for (final card in ordered)
            if (states.containsKey(card.id)) card.id,
          for (final card in answeredToday)
            if (!today.finished.contains(card.id)) card.id,
        ]);
      }
      final queued = {for (final card in ordered) card.id};
      final recalls = <CardId, double>{};
      for (final MapEntry(:key, :value) in states.entries) {
        if (!queued.contains(key) && !answeredIds.contains(key)) {
          recalls[key] = await _scheduler.retrievability(value, now);
        }
      }
      _early = earlyOrder(read, recalls, answered: answeredIds);
      _models = await _repository.scheduleModels();
      answeredToday.forEach(_putBack);
      _bringWaiting(now);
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

  /// Stops notifying listeners. Writes already queued still run.
  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  /// The goal of the study day holding [now] as it is stored; null while the
  /// day holds no answer.
  Future<DayGoal?> _goalOn(StudyRepository repository, DateTime now) async {
    final progress = await readDayProgress(
      _cards,
      repository,
      _scheduler,
      now,
      _offsetAt,
    );
    if (progress.drawn == 0) return null;
    return DayGoal.counted(
      date: studyDateOf(studyDayStart(now, _offsetAt), _offsetAt),
      goal: progress.goal,
      finished: progress.finished,
      met: progress.met,
    );
  }

  /// Queues the rescheduling of [card] behind every earlier write to the
  /// repository, this session's and any closed one's: its written answers in
  /// this session, as they stand now, stored with the state all its answers
  /// lead to and the day's goal as they leave it: of the day the session opened
  /// in, while the answer still finishes it ([stillFinishes]), and once that
  /// day is over, of the day it is given in.
  void _write(CardId card) {
    final history = [
      for (final answered in _answers)
        if (answered.card.id == card) answered.review,
    ];
    final now = _clock();
    final opened = stillFinishes(_day.end, now)
        ? DayGoal.counted(
            date: studyDateOf(_day.start, _offsetAt),
            finished: _count.finished.length,
            goal: _goal,
            met: _meets,
          )
        : null;
    final over = dayOver;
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
  }
}
