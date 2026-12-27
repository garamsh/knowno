import 'package:flutter/material.dart' hide Card;
import 'package:intl/intl.dart';

import '../../deck/deck.dart';
import '../../design/app_icon.dart';
import '../../design/screen_skeleton.dart';
import '../../design/theme.dart';
import '../../l10n/app_localizations.dart';
import 'analysis.dart';
import 'analysis_parts.dart';
import 'analysis_style.dart';
import 'stats.dart';

/// Every card often missed, most missed first.
class MissedCardsScreen extends StatelessWidget {
  const MissedCardsScreen({super.key, required this.missed});

  final List<(Card, int)> missed;

  @override
  Widget build(BuildContext context) {
    final rows = missedRows(context, missed);
    return Scaffold(
      body: SafeArea(
        child: ScreenSkeleton(
          title: AppLocalizations.of(context).analysisWrongTitle,
          body: [
            DecoratedSliver(
              decoration: BoxDecoration(
                color: AppColors.of(context).surface,
                borderRadius: BorderRadius.circular(AnalysisStyle.panelRadius),
              ),
              sliver: SliverPadding(
                padding: const EdgeInsets.all(AnalysisStyle.panelPadding),
                sliver: SliverList.builder(
                  itemCount: rows.length,
                  itemBuilder: (context, index) => rows[index],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The study days month by month, from Monday, with what the chosen day holds.
class StudyCalendarScreen extends StatefulWidget {
  const StudyCalendarScreen({
    super.key,
    required this.studied,
    required this.today,
  });

  final Map<DateTime, DayStudy> studied;
  final DateTime today;

  @override
  State<StudyCalendarScreen> createState() => _StudyCalendarScreenState();
}

class _StudyCalendarScreenState extends State<StudyCalendarScreen> {
  late DateTime _month = DateTime.utc(widget.today.year, widget.today.month);
  late DateTime _chosen = widget.today;

  /// The month [by] months after the shown one, on its last studied day or
  /// its first.
  void _turn(int by) => setState(() {
    _month = DateTime.utc(_month.year, _month.month + by);
    final within = [
      for (final date in widget.studied.keys)
        if (date.year == _month.year && date.month == _month.month) date,
    ]..sort();
    _chosen = within.lastOrNull ?? _month;
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final days = DateTime.utc(_month.year, _month.month + 1, 0).day;
    final dates = [
      for (var day = 1; day <= days; day++)
        DateTime.utc(_month.year, _month.month, day),
    ];
    var most = 0;
    for (final date in dates) {
      final cards = widget.studied[date]?.cards ?? 0;
      if (cards > most) most = cards;
    }
    // The blanks before the first, so each column is one weekday.
    final cells = [
      for (var blank = 1; blank < _month.weekday; blank++) null,
      ...dates,
    ];
    final first = widget.studied.keys.fold(
      widget.today,
      (first, date) => date.isBefore(first) ? date : first,
    );
    final chosen = widget.studied[_chosen];
    final monday = DateTime.utc(2026, 1, 5);
    return Scaffold(
      body: SafeArea(
        child: ScreenSkeleton(
          title: l10n.analysisStudiedTitle,
          body: [
            SliverToBoxAdapter(
              child: AnalysisPanel(
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: l10n.analysisPreviousMonth,
                        onPressed:
                            _month.isAfter(
                              DateTime.utc(first.year, first.month),
                            )
                            ? () => _turn(-1)
                            : null,
                        icon: const AppIcon(AppGlyph.left),
                      ),
                      Expanded(
                        child: Text(
                          DateFormat.yMMMM(locale)
                              .format(DateTime(_month.year, _month.month)),
                          textAlign: TextAlign.center,
                          style: AnalysisStyle.title.copyWith(
                            color: colors.ink,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: l10n.analysisNextMonth,
                        onPressed:
                            _month.isBefore(
                              DateTime.utc(
                                widget.today.year,
                                widget.today.month,
                              ),
                            )
                            ? () => _turn(1)
                            : null,
                        icon: const AppIcon(AppGlyph.right),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.s12),
                  GridView.count(
                    crossAxisCount: 7,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    padding: EdgeInsets.zero,
                    mainAxisSpacing: AnalysisStyle.cellGap,
                    crossAxisSpacing: AnalysisStyle.cellGap,
                    children: [
                      for (var day = 0; day < 7; day++)
                        Center(
                          child: ExcludeSemantics(
                            child: Text(
                              analysisWeekday(
                                context,
                                monday.add(Duration(days: day)),
                                short: true,
                              ),
                              style: AnalysisStyle.small.copyWith(
                                color: colors.ink2,
                              ),
                            ),
                          ),
                        ),
                      for (final date in cells)
                        if (date == null)
                          const SizedBox.shrink()
                        else
                          _Day(
                            date: date,
                            cards: widget.studied[date]?.cards ?? 0,
                            most: most,
                            chosen: date == _chosen,
                            today: date == widget.today,
                            onTap: date.isAfter(widget.today)
                                ? null
                                : () => setState(() => _chosen = date),
                          ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.s16),
                  Semantics(
                    liveRegion: true,
                    child: Column(
                      children: [
                        Text(
                          analysisDate(context, _chosen),
                          style: AppType.bodyStrong.copyWith(color: colors.ink),
                        ),
                        Text(
                          l10n.analysisDayDetail(
                            chosen?.cards ?? 0,
                            analysisTime(l10n, chosen?.time ?? Duration.zero),
                          ),
                          style: AnalysisStyle.line.copyWith(
                            color: colors.ink2,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One day of the calendar: its number on the shade of its cards.
class _Day extends StatelessWidget {
  const _Day({
    required this.date,
    required this.cards,
    required this.most,
    required this.chosen,
    required this.today,
    required this.onTap,
  });

  final DateTime date;
  final int cards;
  final int most;
  final bool chosen;
  final bool today;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final level = heatLevel(cards, most);
    final radius = BorderRadius.circular(AnalysisStyle.cellRadius);
    return Semantics(
      button: onTap != null,
      selected: chosen,
      label: l10n.analysisDayCards(analysisDate(context, date), cards),
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: chosen ? colors.accent : AnalysisStyle.heat(colors)[level],
            borderRadius: radius,
            border: today
                ? Border.all(
                    color: colors.todayMark,
                    width: AnalysisStyle.todayRing,
                  )
                : null,
          ),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '${date.day}',
                style: AnalysisStyle.line.copyWith(
                  // The chosen day and the darker shades take the surface's
                  // colour; a day to come is muted.
                  color: chosen || level > 1
                      ? colors.surface
                      : onTap == null
                      ? colors.ink2
                      : colors.ink,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
