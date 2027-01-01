import 'dart:math';

import 'daily_goal.dart';
import 'study_time.dart';

// The day counted from the study time the user picked (ADR 0381), as
// web/src/features/study/time-goal.ts counts it. Nothing is read here, so a
// screen may call it on every press.

/// The fewest and most minutes a user picks, and the step between two picks.
const minStudyMinutes = 10;
const maxStudyMinutes = 24 * 60;
const studyMinutesStep = 5;

/// The minutes of a user who picked none.
const defaultStudyMinutes = minStudyMinutes;

/// What a day is counted from: its reviews as it stood when it started, the
/// cards never answered, and the user's pace.
typedef TimeBasis = ({DueCounts due, int unstarted, Pace pace});

/// The day a picked time makes: its reviews and new cards, the whole minutes
/// they take, and whether the reviews alone take more than the picked time, so
/// the goal is longer than it.
typedef TimeDay = ({int reviews, int fresh, int minutes, bool stretched});

/// What a picked time would hold: its cards, and whether a longer time would
/// hold no more.
typedef TimePreview = ({int cards, bool all});

/// Which way the app asks the user to change the picked time, and to how many
/// minutes.
typedef TimeAsk = ({bool up, int minutes});

/// A past day the user studied: the distinct cards answered in it, and its
/// stored goal.
typedef AskDay = ({int cards, int goal, bool met});

/// Today as the picked time stands for it, for a user whose day is counted from
/// it.
typedef DayTime = ({int chosen, bool stretched, TimeBasis basis, TimeAsk? ask});

/// The most reviews a day of [minutes] grows to: those of twice the time, of two
/// hours more, or of a day, whichever is least, and never fewer than the time
/// itself holds.
int reviewLimitOf(int minutes, Pace pace) {
  final longest = min(min(2 * minutes, minutes + 120), maxStudyMinutes);
  return max(_reviewsIn(minutes, pace), longest * 60000 ~/ pace.reviewMs);
}

/// The day [minutes] make of [basis].
TimeDay timeDayOf(int minutes, TimeBasis basis) {
  final (:due, :unstarted, :pace) = basis;
  final limit = reviewLimitOf(minutes, pace);
  final keepsUp = (2 * due.week + due.overdue + 13) ~/ 14;
  final reviews = due.today <= limit
      ? due.today
      : min(limit, max(_reviewsIn(minutes, pace), keepsUp));
  final left = minutes * 60000 - due.today * pace.reviewMs;
  final fresh = min(unstarted, left <= 0 ? 0 : left ~/ pace.firstMs);
  return (
    reviews: reviews,
    fresh: fresh,
    minutes: pace.minutes(reviews: reviews, fresh: fresh),
    stretched: reviews * pace.reviewMs > minutes * 60000,
  );
}

TimePreview timePreviewOf(int minutes, TimeBasis basis) {
  final day = timeDayOf(minutes, basis);
  final most = timeDayOf(maxStudyMinutes, basis);
  final cards = day.reviews + day.fresh;
  return (cards: cards, all: cards == most.reviews + most.fresh);
}

/// What to ask a user whose picked time is [chosen], from [days], the days
/// studied since it was picked and before today, oldest first; the reviews [due]
/// today; and the most a day of the time grows to, [limit]. A longer time is
/// asked about where 5 of the last 7 days answered 1.5 times their goal or more,
/// or, after more than 7 days, today's reviews pass the limit; a shorter one, of
/// 20 minutes or more, where 7 of the last 14 missed their goal, and then no
/// longer one.
TimeAsk? timeAskOf(
  int chosen,
  List<AskDay> days, {
  required int due,
  required int limit,
}) {
  List<AskDay> last(int count) => days.sublist(max(0, days.length - count));
  if (chosen >= 20 && last(14).where((day) => !day.met).length >= 7) {
    return (up: false, minutes: max(minStudyMinutes, chosen - 10));
  }
  final over = last(7).where((day) => day.cards * 2 >= day.goal * 3).length;
  if (chosen < maxStudyMinutes &&
      (over >= 5 || days.length > 7 && due > limit)) {
    return (up: true, minutes: min(maxStudyMinutes, chosen + 10));
  }
  return null;
}

/// The reviews [minutes] hold at [pace], one at the least.
int _reviewsIn(int minutes, Pace pace) =>
    max(1, minutes * 60000 ~/ pace.reviewMs);
