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
/// other empty. Today is filled in [AppColors.todayMark] until it is met. Each
/// is over its weekday, today's "오늘".
class StreakDays extends StatelessWidget {
  const StreakDays({super.key, required this.streak, required this.week});

  final int streak;
  final List<({DateTime date, DayState state})> week;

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

    final streakText = l10n.streakDays(streak);
    final number = '$streak';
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
                          ),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            name(index, DateFormat.E(locale)),
                            style: index == last
                                ? AppType.section.copyWith(
                                    color: day.state is DayMet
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

/// A day of 홈's streak, drawn on a 28 by 28 frame scaled to its size: full
/// with a check, or a ringed circle filled from below by its share.
@visibleForTesting
class DayPainter extends CustomPainter {
  const DayPainter(this.state, {required this.today, required this.colors});

  final DayState state;
  final bool today;
  final AppColors colors;

  static const _full = 14.0;
  static const _ring = 2.4;
  static const _inner = _full - _ring / 2;
  static const _check = 3.0;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..scale(size.shortestSide / (2 * _full));
    final state = this.state;
    if (state is DayMet) {
      canvas
        ..drawCircle(Offset.zero, _full, Paint()..color = colors.dayFull)
        ..drawPath(
          Path()
            ..moveTo(-5.4, 0.4)
            ..lineTo(-1.5, 4.2)
            ..lineTo(5.8, -4),
          Paint()
            ..color = colors.dayCheck
            ..style = PaintingStyle.stroke
            ..strokeWidth = _check
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );
      return;
    }
    canvas.drawCircle(Offset.zero, _inner, Paint()..color = colors.dayEmpty);
    if (state is DayPartly && state.finished > 0) {
      // The circle's part under the level the share reaches.
      final level = _inner * (1 - 2 * state.share);
      final from = asin(level / _inner);
      canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: _inner),
        from,
        pi - 2 * from,
        false,
        Paint()..color = today ? colors.todayMark : colors.dayPart,
      );
    }
    canvas.drawCircle(
      Offset.zero,
      _inner,
      Paint()
        ..color = today ? colors.todayRing : colors.dayRing
        ..style = PaintingStyle.stroke
        ..strokeWidth = _ring,
    );
  }

  @override
  bool shouldRepaint(DayPainter old) =>
      old.state != state || old.today != today || old.colors != colors;
}
