import '../../deck/deck.dart';
import 'model.dart';
import 'overview.dart';
import 'queue.dart';
import 'rust/api/engine.dart' show Answer;
import 'stats.dart';

/// How many study days, today's included, a stuck note's reviews are read
/// over.
const stuckDays = 30;

/// The fewest scheduled reviews in [stuckDays] a note is judged on.
const stuckReviews = 30;

/// How many notes [Analysis.stuck] holds at most.
const stuckNotesShown = 3;

/// The fewest study days a card was not known on review that make it one
/// often missed.
const wrongDays = 3;

/// How many days after today [Analysis.upcoming] covers.
const upcomingDays = 7;

/// The longest one answer counts toward the study time.
const answerTimeCap = Duration(seconds: 30);

/// A live card as the analysis reads it: its note, how far it has come, and,
/// once reviewed, its probability of recall now and when it is due.
typedef AnalysisCard = ({
  CardId id,
  DeckId deck,
  CardProgress progress,
  double? recall,
  DateTime? due,
});

/// A note whose scheduled reviews of the last [stuckDays] were known less
/// than 90% of the time.
typedef StuckNote = ({DeckId deck, int reviews, int known});

/// A card not known on review on [days] study days, the latest [last].
typedef WrongCard = ({CardId card, int days, DateTime last});

/// The calendar [date] of a study day after today, at midnight UTC, and the
/// reviewed cards due on it.
typedef UpcomingDay = ({DateTime date, int cards});

/// The distinct cards answered on a study day and the time its answers took.
typedef DayStudy = ({int cards, Duration time});

/// The one-line suggestion: the note most often missed, the day ahead with
/// many more cards than the others, or both.
typedef Suggestion = ({DeckId? stuck, DateTime? busy});

/// What the 분석 screen shows, computed from a device's or an account's cards
/// and answers. The web computes the same in
/// `web/src/features/study/analysis.ts`, and both are tested on
/// `supabase/fixtures/study-day/analysis.json`.
final class Analysis {
  const Analysis({
    required this.stuck,
    required this.judged,
    required this.wrong,
    required this.remembered,
    required this.reviewed,
    required this.mastered,
    required this.learning,
    required this.fresh,
    required this.fading,
    required this.upcoming,
    required this.studied,
    required this.weekTime,
    required this.lastWeekTime,
    required this.firstAnswer,
    required this.firstWeek,
  });

  /// The stuck notes, lowest share known first, [stuckNotesShown] at most.
  final List<StuckNote> stuck;

  /// Whether any note holds [stuckReviews] scheduled reviews in the window,
  /// so an empty [stuck] means none is stuck rather than too little study.
  final bool judged;

  /// Every card often missed, most days first, then the latest missed.
  final List<WrongCard> wrong;

  /// The sum of the reviewed cards' probabilities of recall, rounded.
  final int remembered;

  /// The cards reviewed at least once.
  final int reviewed;

  final int mastered;
  final int learning;
  final int fresh;

  /// The reviewed cards whose recall is below [fadingRecall].
  final int fading;

  /// The next [upcomingDays] study days, tomorrow's first.
  final List<UpcomingDay> upcoming;

  /// The study days with an answer, by calendar date at midnight UTC.
  final Map<DateTime, DayStudy> studied;

  /// The answer time of this week, from Monday.
  final Duration weekTime;

  /// The answer time of the week before; null where it holds no answer.
  final Duration? lastWeekTime;

  /// The calendar date of the first answer's study day; null without one.
  final DateTime? firstAnswer;

  /// Whether the first answer is under seven study days old.
  final bool firstWeek;

  /// The suggestion, or null when there is nothing to say.
  Suggestion? get suggestion {
    final note = stuck.isEmpty ? null : stuck.first.deck;
    final day = _busyDay;
    return note == null && day == null ? null : (stuck: note, busy: day);
  }

  DateTime? get _busyDay {
    var total = 0;
    var most = upcoming.first;
    for (final day in upcoming) {
      total += day.cards;
      if (day.cards > most.cards) most = day;
    }
    final average = total / upcoming.length;
    return most.cards >= average * 1.5 && most.cards - average > 10
        ? most.date
        : null;
  }

  /// The [Analysis] at [now] in the time zone [offsetAt] gives. [cards] are
  /// the live ones; [answers] every stored one, a card no longer live
  /// counting toward the study days and time alone.
  static Analysis of(
    Iterable<AnalysisCard> cards,
    Iterable<StoredAnswer> answers,
    DateTime now, {
    UtcOffsetAt offsetAt = localOffsetAt,
  }) {
    DateTime dateOf(DateTime instant) {
      final start = studyDayStart(instant, offsetAt);
      final wall = start.toUtc().add(offsetAt(start));
      return DateTime.utc(wall.year, wall.month, wall.day);
    }

    final live = {for (final card in cards) card.id: card};
    final today = dateOf(now);
    final windowStart = today.subtract(const Duration(days: stuckDays - 1));
    final monday = today.subtract(Duration(days: today.weekday - 1));
    final lastMonday = monday.subtract(const Duration(days: 7));

    final ordered = [...answers]..sort((a, b) => a.at.compareTo(b.at));
    final lastDay = <CardId, DateTime>{};
    final dayCards = <DateTime, Set<CardId>>{};
    final dayTime = <DateTime, Duration>{};
    final reviews = <DeckId, int>{};
    final known = <DeckId, int>{};
    final missed = <CardId, ({int days, DateTime last})>{};
    for (final answer in ordered) {
      final date = dateOf(answer.at);
      final time = answer.duration > answerTimeCap
          ? answerTimeCap
          : answer.duration;
      dayCards.putIfAbsent(date, () => {}).add(answer.card);
      dayTime.update(date, (sum) => sum + time, ifAbsent: () => time);
      final previous = lastDay[answer.card];
      lastDay[answer.card] = date;
      final card = live[answer.card];
      if (card == null || previous == null || !previous.isBefore(date)) {
        continue;
      }
      // A scheduled review: the card's first answer of a day after its first.
      final knew = answer.answer == Answer.know;
      if (!date.isBefore(windowStart)) {
        reviews.update(card.deck, (n) => n + 1, ifAbsent: () => 1);
        known.update(
          card.deck,
          (n) => n + (knew ? 1 : 0),
          ifAbsent: () => knew ? 1 : 0,
        );
      }
      if (!knew) {
        final before = missed[card.id]?.days ?? 0;
        missed[card.id] = (days: before + 1, last: answer.at);
      }
    }

    final stuck =
        [
          for (final MapEntry(key: deck, value: count) in reviews.entries)
            if (count >= stuckReviews && known[deck]! * 10 < count * 9)
              (deck: deck, reviews: count, known: known[deck]!),
        ]..sort((a, b) {
          // known / reviews compared without a division.
          final share = (a.known * b.reviews).compareTo(b.known * a.reviews);
          if (share != 0) return share;
          final more = b.reviews.compareTo(a.reviews);
          return more != 0 ? more : a.deck.value.compareTo(b.deck.value);
        });
    final wrong =
        [
          for (final MapEntry(key: card, value: miss) in missed.entries)
            if (miss.days >= wrongDays)
              (card: card, days: miss.days, last: miss.last),
        ]..sort((a, b) {
          final days = b.days.compareTo(a.days);
          if (days != 0) return days;
          final last = b.last.compareTo(a.last);
          return last != 0 ? last : a.card.value.compareTo(b.card.value);
        });

    var recall = 0.0;
    var reviewed = 0;
    var fading = 0;
    final progress = {for (final p in CardProgress.values) p: 0};
    final due = <DateTime, int>{};
    for (final card in live.values) {
      progress[card.progress] = progress[card.progress]! + 1;
      if (card.recall case final now?) {
        recall += now;
        reviewed++;
        if (now < fadingRecall) fading++;
      }
      if (card.due case final at?) {
        due.update(dateOf(at), (n) => n + 1, ifAbsent: () => 1);
      }
    }

    Duration? timeFrom(DateTime start) {
      Duration? sum;
      for (var day = 0; day < 7; day++) {
        final time = dayTime[start.add(Duration(days: day))];
        if (time != null) sum = (sum ?? Duration.zero) + time;
      }
      return sum;
    }

    final first = ordered.isEmpty ? null : dateOf(ordered.first.at);
    return Analysis(
      stuck: stuck.take(stuckNotesShown).toList(),
      judged: reviews.values.any((count) => count >= stuckReviews),
      wrong: wrong,
      remembered: recall.round(),
      reviewed: reviewed,
      mastered: progress[CardProgress.mastered]!,
      learning: progress[CardProgress.learning]!,
      fresh: progress[CardProgress.fresh]!,
      fading: fading,
      upcoming: [
        for (var day = 1; day <= upcomingDays; day++)
          if (today.add(Duration(days: day)) case final date)
            (date: date, cards: due[date] ?? 0),
      ],
      studied: {
        for (final MapEntry(key: date, value: seen) in dayCards.entries)
          date: (cards: seen.length, time: dayTime[date]!),
      },
      weekTime: timeFrom(monday) ?? Duration.zero,
      lastWeekTime: timeFrom(lastMonday),
      firstAnswer: first,
      firstWeek: first != null && today.difference(first).inDays < 7,
    );
  }
}
