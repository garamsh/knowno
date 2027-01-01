import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../design/app_icon.dart';
import '../../design/theme.dart';
import '../../design/word_break.dart';
import '../../l10n/app_localizations.dart';

/// A month of days to pick an exam's date from, from [first] to [last], each a
/// date at UTC midnight. A day outside them cannot be picked, and the arrows
/// stop at their months. It opens on [selected]'s month, or [first]'s.
class ExamDates extends StatefulWidget {
  const ExamDates({
    super.key,
    required this.first,
    required this.last,
    required this.selected,
    required this.onPicked,
  });

  final DateTime first;
  final DateTime last;
  final DateTime? selected;
  final ValueChanged<DateTime> onPicked;

  @override
  State<ExamDates> createState() => _ExamDatesState();
}

class _ExamDatesState extends State<ExamDates> {
  late var _month = _monthOf(widget.selected ?? widget.first);

  static DateTime _monthOf(DateTime date) =>
      DateTime.utc(date.year, date.month);

  void _turn(int by) =>
      setState(() => _month = DateTime.utc(_month.year, _month.month + by));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final material = MaterialLocalizations.of(context);
    final colors = AppColors.of(context);
    final locale = l10n.localeName;
    final quiet = AppType.caption.copyWith(color: colors.muted);
    final month = DateFormat.yMMMM(locale).format(_month);
    final start = material.firstDayOfWeekIndex;
    // DateTime.weekday is 1 for Monday to 7 for Sunday, and the index 0 for
    // Sunday.
    final blank = (_month.weekday % 7 - start) % 7;
    final count = DateTime.utc(_month.year, _month.month + 1, 0).day;
    final cells = [
      for (var i = 0; i < blank; i++) const SizedBox.shrink(),
      for (var day = 1; day <= count; day++)
        _day(DateTime.utc(_month.year, _month.month, day), locale),
    ];
    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(AppRadius.group),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.s8),
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: l10n.examPreviousMonth,
                  onPressed: _month.isAfter(_monthOf(widget.first))
                      ? () => _turn(-1)
                      : null,
                  icon: const AppIcon(AppGlyph.back),
                ),
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      keepWords(month),
                      semanticsLabel: month,
                      textAlign: TextAlign.center,
                      style: AppType.bodyStrong,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: l10n.examNextMonth,
                  onPressed: _month.isBefore(_monthOf(widget.last))
                      ? () => _turn(1)
                      : null,
                  icon: const AppIcon(AppGlyph.chevronRight),
                ),
              ],
            ),
            // Each day is read with its weekday.
            ExcludeSemantics(
              child: _week([
                for (var i = 0; i < 7; i++)
                  _fitted(material.narrowWeekdays[(start + i) % 7], quiet),
              ]),
            ),
            for (var i = 0; i < cells.length; i += 7)
              _week([
                for (var j = i; j < i + 7; j++)
                  j < cells.length ? cells[j] : const SizedBox.shrink(),
              ]),
          ],
        ),
      ),
    );
  }

  Widget _week(List<Widget> days) =>
      Row(children: [for (final day in days) Expanded(child: day)]);

  /// [text] in [style], made smaller where its column is too narrow for it.
  Widget _fitted(String text, TextStyle style) => Center(
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(text, style: style),
    ),
  );

  Widget _day(DateTime date, String locale) {
    final colors = AppColors.of(context);
    final open = !date.isBefore(widget.first) && !date.isAfter(widget.last);
    final picked = date == widget.selected;
    final onTap = open ? () => widget.onPicked(date) : null;
    return Semantics(
      button: true,
      enabled: open,
      selected: picked,
      label: DateFormat.MMMMEEEEd(locale).format(date),
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        shape: const CircleBorder(),
        type: picked ? MaterialType.canvas : MaterialType.transparency,
        color: picked ? colors.accent : null,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            height: AppSize.tapTarget,
            child: _fitted(
              '${date.day}',
              AppType.body.copyWith(
                color: picked
                    ? colors.onInk
                    : open
                    ? colors.ink
                    : colors.muted.withValues(alpha: AppFade.heldLabel),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
