import 'dart:math';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../design/home_grass.dart';
import '../../design/theme.dart';
import '../../l10n/app_localizations.dart';
import 'study_days.dart';

/// "n일 연속", the count in [AppColors.streakNumber], over a circle a day for
/// the last seven study days, today's last: a day whose goal was met full with
/// a check, a day partly done filled from below as far as it was done, and any
/// other empty. Today is filled in [AppColors.todayMark] until it is met, and drawn as any
/// other day while it has nothing to review. Each
/// is over its weekday, today's "오늘".
///
/// While [meeting], today, met, is drawn on its way there, and the count
/// without it until its check comes. A screen reader reads both as they end.
class StreakDays extends StatelessWidget {
  const StreakDays({
    super.key,
    required this.streak,
    required this.week,
    this.meeting,
  });

  final int streak;
  final List<({DateTime date, DayState state})> week;
  final DayMeeting? meeting;

  /// The width of a day's circle.
  static const _day = AppSpace.s28;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final last = week.length - 1;
    String name(int index, DateFormat weekday) =>
        index == last ? l10n.dayToday : weekday.format(week[index].date);
    String read(int index) {
      final day = name(index, DateFormat.EEEE(locale));
      return switch (week[index].state) {
        DayMet() => l10n.weekDayMet(day),
        DayPartly(:final finished, :final goal) => l10n.weekDayPartly(
          day,
          goal,
          finished,
        ),
        DayRest() => l10n.weekDayRest(day),
        DayMissed() => l10n.weekDayMissed(day),
      };
    }

    final meeting = this.meeting;
    final counted = meeting != null && meeting.check == 0 ? streak - 1 : streak;
    final streakText = l10n.streakDays(counted);
    final number = '$counted';
    final at = streakText.indexOf(number);
    return Column(
      spacing: AppSpace.s8,
      children: [
        OffGrass(
          child: Semantics(
            header: true,
            child: Text.rich(
              // The count in its colour, where the sentence holds it.
              at < 0
                  ? TextSpan(text: streakText)
                  : TextSpan(
                      children: [
                        TextSpan(text: streakText.substring(0, at)),
                        TextSpan(
                          text: number,
                          style: TextStyle(color: colors.streakNumber),
                        ),
                        TextSpan(
                          text: streakText.substring(at + number.length),
                        ),
                      ],
                    ),
              semanticsLabel: l10n.streakDays(streak),
              textAlign: TextAlign.center,
              style: AppType.title.copyWith(color: colors.ink),
            ),
          ),
        ),
        OffGrass.week(
          child: Semantics(
            container: true,
            image: true,
            label: [for (final index in week.asMap().keys) read(index)]
                .join('. '),
            excludeSemantics: true,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpace.s8,
              children: [
                for (final (index, day) in week.indexed)
                  Expanded(
                    child: Column(
                      spacing: AppSpace.s4,
                      children: [
                        CustomPaint(
                          size: const Size.square(_day),
                          painter: DayPainter(
                            day.state,
                            today: index == last,
                            colors: colors,
                            meeting: index == last ? meeting : null,
                          ),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            name(index, DateFormat.E(locale)),
                            style: index == last
                                ? AppType.section.copyWith(
                                    color:
                                        day.state is DayRest ||
                                            day.state is DayMet &&
                                                (meeting == null ||
                                                    meeting.check > 0)
                                        ? colors.dayText
                                        : colors.todayText,
                                  )
                                : AppType.micro.copyWith(color: colors.dayText),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// How far a day is on its way to being met: filled to [share], then its check
/// come as far as [check], both from 0 to 1.
typedef DayMeeting = ({double share, double check});

/// A day of 홈's streak, drawn on a 28 by 28 frame scaled to its size: full
/// with a check, or a ringed circle filled from below by its share, with a
/// short line across it on a day with nothing to review. While
/// [meeting], a day met is that circle, with the check coming over it.
@visibleForTesting
class DayPainter extends CustomPainter {
  const DayPainter(
    this.state, {
    required this.today,
    required this.colors,
    this.meeting,
  });

  final DayState state;
  final bool today;
  final AppColors colors;
  final DayMeeting? meeting;

  static const _full = 14.0;
  static const _ring = 2.4;
  static const _inner = _full - _ring / 2;
  static const _check = 3.0;
  static const _dash = 5.0;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..scale(size.shortestSide / (2 * _full));
    final check = meeting?.check ?? 1;
    if (state is! DayMet || check < 1) _paintShare(canvas);
    if (state is DayMet && check > 0) {
      canvas
        ..drawCircle(
          Offset.zero,
          _full,
          Paint()..color = colors.dayFull.withValues(alpha: check),
        )
        ..drawPath(
          Path()
            ..moveTo(-5.4, 0.4)
            ..lineTo(-1.5, 4.2)
            ..lineTo(5.8, -4),
          Paint()
            ..color = colors.dayCheck.withValues(alpha: check)
            ..style = PaintingStyle.stroke
            ..strokeWidth = _check
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );
    }
  }

  /// The ringed circle, filled from below as far as the day is done.
  void _paintShare(Canvas canvas) {
    final share = switch (state) {
      DayPartly(:final share) => share,
      _ => meeting?.share ?? 0,
    };
    canvas.drawCircle(Offset.zero, _inner, Paint()..color = colors.dayEmpty);
    if (share > 0) {
      // The circle's part under the level the share reaches.
      final level = _inner * (1 - 2 * share);
      final from = asin(level / _inner);
      canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: _inner),
        from,
        pi - 2 * from,
        false,
        Paint()..color = today ? colors.todayMark : colors.dayPart,
      );
    }
    // A day with nothing to review is drawn as any other, today too: there is
    // nothing of it left to do.
    final ring = today && state is! DayRest ? colors.todayRing : colors.dayRing;
    canvas.drawCircle(
      Offset.zero,
      _inner,
      Paint()
        ..color = ring
        ..style = PaintingStyle.stroke
        ..strokeWidth = _ring,
    );
    // A day with nothing to review: not missed, so it is marked apart.
    if (state is DayRest) {
      canvas.drawLine(
        const Offset(-_dash, 0),
        const Offset(_dash, 0),
        Paint()
          ..color = ring
          ..strokeWidth = _check
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(DayPainter old) =>
      old.state != state ||
      old.today != today ||
      old.colors != colors ||
      old.meeting != meeting;
}
