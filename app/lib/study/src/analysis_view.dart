import 'dart:math';

import 'package:flutter/material.dart' hide Card;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../deck/deck.dart';
import '../../design/app_button.dart';
import '../../design/app_icon.dart';
import '../../design/mascot.dart';
import '../../design/theme.dart';
import '../../design/word_break.dart';
import '../../l10n/app_localizations.dart';
import 'analysis.dart';
import 'analysis_pages.dart';
import 'analysis_parts.dart';
import 'analysis_read.dart';
import 'analysis_style.dart';
import 'failure.dart';
import 'failure_message.dart';
import 'providers.dart';
import 'stats.dart';
import 'study_rereads.dart';
import 'study_screen.dart';
import 'today_counter.dart';

/// How many of the cards often missed the 분석 screen itself shows.
const _missedShown = 3;

/// The 분석 tab's content, as a sliver: what [readAnalysis] reads of [decks],
/// in panels.
///
/// It is read again when [decks] changes, whenever the route that shows it
/// comes back on top, and, while it is on top, after the cards, their states
/// or the reviews change.
class AnalysisView extends ConsumerStatefulWidget {
  const AnalysisView({super.key, required this.all, required this.onOpenDeck});

  /// Every note.
  final List<Deck> all;

  /// Opens a note's screen: where a stuck note has nothing to study today.
  final ValueChanged<Deck> onOpenDeck;

  @override
  ConsumerState<AnalysisView> createState() => _AnalysisViewState();
}

class _AnalysisViewState extends ConsumerState<AnalysisView> with StudyRereads {
  late Future<AnalysisRead> _read = _readAll();

  @override
  DeckSelection get decks =>
      DeckSelection.of([for (final deck in widget.all) deck.id])!;

  @override
  void read() => _read = _readAll();

  Future<AnalysisRead> _readAll() => readAnalysis(
    widget.all,
    cards: ref.read(deckRepositoryProvider),
    repository: ref.read(studyRepositoryProvider),
    scheduler: ref.read(schedulerProvider),
    now: ref.read(studyClockProvider)(),
    offsetAt: ref.read(studyZoneProvider),
  );

  /// Studies [deck] where it has cards left today, else opens it.
  Future<void> _study(Deck deck) async {
    final count = (await readToday(DeckSelection(deck.id), ref)).count;
    if (!mounted) return;
    if (count.review + count.fresh > 0) {
      await openStudy(context, DeckSelection(deck.id));
    } else {
      widget.onOpenDeck(deck);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    return SliverToBoxAdapter(
      child: FutureBuilder(
        future: _read,
        builder: (context, read) => switch (read) {
          AsyncSnapshot(hasError: true, :final error?) => Text(switch (error) {
            DeckFailure() => describeFailure(l10n, error),
            StudyFailure() => describeStudyFailure(l10n, error),
            _ => Error.throwWithStackTrace(
              error,
              read.stackTrace ?? StackTrace.empty,
            ),
          }, style: AppType.body.copyWith(color: colors.ink)),
          AsyncSnapshot<AnalysisRead>(:final data?) =>
            data.analysis.firstAnswer == null
                ? AnalysisEmpty(
                    onStudy: data.cards.isEmpty
                        ? null
                        : () => openStudy(context, decks),
                  )
                : _panels(context, data),
          // A read of the device's own data: nothing to wait on shown.
          _ => const SizedBox.shrink(),
        },
      ),
    );
  }

  Widget _panels(BuildContext context, AnalysisRead read) {
    final analysis = read.analysis;
    final stuck = [
      for (final note in analysis.stuck)
        if (read.notes[note.deck] case final found?) (note, found),
    ];
    final wrong = [
      for (final missed in analysis.wrong)
        if (read.cards[missed.card] case final card?) (card, missed.days),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AnalysisStyle.panelGap,
      children: [
        if (!analysis.judged)
          const _Learning()
        else
          ?_suggestion(context, read),
        if (stuck.isNotEmpty)
          _Stuck(notes: stuck, onStudy: () => _study(stuck.first.$2.deck)),
        if (wrong.isNotEmpty) _Wrong(missed: wrong),
        _Remembered(
          analysis: analysis,
          onStudy: () => openStudy(context, decks),
        ),
        _Upcoming(days: analysis.upcoming),
        _Studied(read: read),
      ],
    );
  }

  Widget? _suggestion(BuildContext context, AnalysisRead read) {
    final suggestion = read.analysis.suggestion;
    if (suggestion == null) return null;
    final l10n = AppLocalizations.of(context);
    final stuck = switch (read.notes[suggestion.stuck]) {
      final note? => l10n.analysisSuggestStuck(note.deck.name),
      null => null,
    };
    final busy = switch (suggestion.busy) {
      final day? => l10n.analysisSuggestBusy(analysisWeekday(context, day)),
      null => null,
    };
    final first = stuck ?? busy;
    return first == null
        ? null
        : _Suggestion(title: first, line: stuck == null ? null : busy);
  }
}

/// The 분석 screen of someone who has answered nothing: that, and a button to
/// start where there is a card to study.
class AnalysisEmpty extends StatelessWidget {
  const AnalysisEmpty({super.key, this.onStudy});

  final VoidCallback? onStudy;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final onStudy = this.onStudy;
    return AnalysisPanel(
      children: [
        const Center(
          child: Mascot(
            expression: MascotExpression.thinking,
            size: AnalysisStyle.mascot,
          ),
        ),
        const SizedBox(height: AppSpace.s16),
        Text(
          keepWords(l10n.analysisEmpty),
          semanticsLabel: l10n.analysisEmpty,
          textAlign: TextAlign.center,
          style: AnalysisStyle.title.copyWith(color: colors.ink),
        ),
        if (onStudy != null) ...[
          const SizedBox(height: AppSpace.s16),
          AppButton(label: l10n.analysisStudy, onPressed: onStudy),
        ],
      ],
    );
  }
}

class _Suggestion extends StatelessWidget {
  const _Suggestion({required this.title, this.line});

  final String title;
  final String? line;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final line = this.line;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AnalysisStyle.panelRadius),
      child: ColoredBox(
        color: colors.brandTint,
        child: Stack(
          children: [
            const Positioned(
              right: AppSpace.s16,
              bottom: -AnalysisStyle.mascotCut,
              child: Mascot(
                expression: MascotExpression.thinking,
                size: AnalysisStyle.mascot,
              ),
            ),
            Container(
              // Tall enough that a single line leaves the mascot its head.
              constraints: const BoxConstraints(
                minHeight: AnalysisStyle.suggestionMin,
              ),
              padding: const EdgeInsets.fromLTRB(
                AnalysisStyle.panelPadding,
                AnalysisStyle.panelPadding,
                AnalysisStyle.mascot + AppSpace.s24,
                AnalysisStyle.panelPadding,
              ),
              child: SizedBox(
                width: double.infinity,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: AppSpace.s4,
                  children: [
                    Text(
                      keepWords(title),
                      semanticsLabel: title,
                      style: AnalysisStyle.title.copyWith(color: colors.ink),
                    ),
                    if (line != null)
                      Text(
                        keepWords(line),
                        semanticsLabel: line,
                        style: AnalysisStyle.line.copyWith(color: colors.ink2),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// In place of the suggestion and the stuck notes until a note has answers
/// enough to be judged.
class _Learning extends StatelessWidget {
  const _Learning();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    return AnalysisPanel(
      children: [
        Row(
          spacing: AppSpace.s16,
          children: [
            const Mascot(
              expression: MascotExpression.thinking,
              size: AnalysisStyle.mascot,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpace.s8,
                children: [
                  Text(
                    keepWords(l10n.analysisLearningTitle),
                    semanticsLabel: l10n.analysisLearningTitle,
                    style: AnalysisStyle.title.copyWith(color: colors.ink),
                  ),
                  Text(
                    keepWords(l10n.analysisLearningBody),
                    semanticsLabel: l10n.analysisLearningBody,
                    style: AnalysisStyle.line.copyWith(color: colors.ink2),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// A rounded bar [share] of its track full.
class _Bar extends StatelessWidget {
  const _Bar({required this.share, required this.color});

  final double share;
  final Color color;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(AnalysisStyle.bar),
    child: ColoredBox(
      color: AppColors.of(context).hairline,
      child: SizedBox(
        height: AnalysisStyle.bar,
        child: FractionallySizedBox(
          alignment: Alignment.centerLeft,
          widthFactor: share,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(AnalysisStyle.bar),
            ),
          ),
        ),
      ),
    ),
  );
}

class _Stuck extends StatelessWidget {
  const _Stuck({required this.notes, required this.onStudy});

  final List<(StuckNote, AnalysisNote)> notes;
  final VoidCallback onStudy;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    return AnalysisPanel(
      children: [
        PanelTitle(
          glyph: AppGlyph.notes,
          title: l10n.analysisStuckTitle,
          link: l10n.analysisStudy,
          onLink: onStudy,
        ),
        for (final (index, (stuck, note)) in notes.indexed)
          Padding(
            padding: EdgeInsets.only(top: index == 0 ? 0 : AppSpace.s16),
            child: MergeSemantics(
              child: Row(
                spacing: AppSpace.s12,
                children: [
                  CoverTile(
                    cover: coverOf(
                      id: note.deck.id,
                      name: note.deck.name,
                      icon: note.deck.icon?.name,
                    ),
                    painted: note.progress.painted,
                    size: AnalysisStyle.cover,
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: AppSpace.s8,
                      children: [
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: AppSpace.s8,
                          children: [
                            Text(
                              keepWords(note.deck.name),
                              semanticsLabel: note.deck.name,
                              style: AppType.label.copyWith(color: colors.ink),
                            ),
                            Text.rich(
                              TextSpan(
                                children: [
                                  // The measure is named on the first alone.
                                  if (index == 0)
                                    TextSpan(
                                      text: '${l10n.analysisKnownShare} ',
                                      style: AnalysisStyle.small.copyWith(
                                        color: colors.ink2,
                                      ),
                                    ),
                                  TextSpan(
                                    text: l10n.analysisPercent(_percent(stuck)),
                                  ),
                                ],
                              ),
                              style: AppType.bodyStrong.copyWith(
                                color: colors.ink,
                              ),
                            ),
                          ],
                        ),
                        _Bar(
                          share: stuck.known / stuck.reviews,
                          color: index == 0
                              ? colors.accent
                              : colors.progressLearning,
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

  /// Rounded down, so a note under 90% never reads as 90%.
  static int _percent(StuckNote note) => note.known * 100 ~/ note.reviews;
}

class _Wrong extends StatelessWidget {
  const _Wrong({required this.missed});

  final List<(Card, int)> missed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AnalysisPanel(
      children: [
        PanelTitle(
          glyph: AppGlyph.cardWrong,
          title: l10n.analysisWrongTitle,
          link: missed.length > _missedShown
              ? l10n.analysisSeeAll(missed.length)
              : null,
          onLink: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => MissedCardsScreen(missed: missed),
            ),
          ),
        ),
        ...missedRows(context, missed.take(_missedShown)),
      ],
    );
  }
}

class _Remembered extends StatelessWidget {
  const _Remembered({required this.analysis, required this.onStudy});

  final Analysis analysis;
  final VoidCallback onStudy;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    // A part without a card is left out, of the bar and of the legend.
    final parts = [
      (l10n.analysisMasteredLabel, analysis.mastered, colors.accent),
      (l10n.analysisLearningLabel, analysis.learning, colors.progressLearning),
      (l10n.analysisFreshLabel, analysis.fresh, colors.progressNew),
    ].where((part) => part.$2 > 0).toList();
    return AnalysisPanel(
      children: [
        PanelTitle(
          glyph: AppGlyph.cardKnown,
          title: l10n.analysisRememberedTitle,
        ),
        MergeSemantics(
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: AppSpace.s12,
            children: [
              Text(
                l10n.analysisCards(analysis.remembered),
                style: AnalysisStyle.remembered.copyWith(color: colors.ink),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.s8),
                child: Text(
                  l10n.analysisOfReviewed(analysis.reviewed),
                  style: AnalysisStyle.line.copyWith(color: colors.ink2),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.s16),
        ExcludeSemantics(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AnalysisStyle.barEnd),
            child: SizedBox(
              height: AnalysisStyle.rememberedBar,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AnalysisStyle.pieceGap,
                children: [
                  for (final (_, count, color) in parts)
                    Expanded(
                      flex: count,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: BorderRadius.circular(
                            AnalysisStyle.barInner,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpace.s12),
        Wrap(
          spacing: AppSpace.s28,
          runSpacing: AppSpace.s12,
          children: [
            for (final (label, count, color) in parts)
              MergeSemantics(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: AppSpace.s8,
                      children: [
                        _Swatch(color: color),
                        Flexible(
                          child: Text(
                            label,
                            style: AnalysisStyle.small.copyWith(
                              color: colors.ink2,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      l10n.analysisCards(count),
                      style: AppType.bodyStrong.copyWith(color: colors.ink),
                    ),
                  ],
                ),
              ),
          ],
        ),
        if (analysis.fading > 0) ...[
          Divider(height: AppSpace.s32, color: colors.hairline),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpace.s8,
            children: [
              MergeSemantics(
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: AppSpace.s8,
                  children: [
                    Text(
                      l10n.analysisFading,
                      style: AppType.label.copyWith(color: colors.ink),
                    ),
                    Text(
                      l10n.analysisCards(analysis.fading),
                      style: AnalysisStyle.number.copyWith(color: colors.ink),
                    ),
                  ],
                ),
              ),
              AppButton(
                label: l10n.analysisStudy,
                variant: AppButtonVariant.onward,
                onPressed: onStudy,
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: AnalysisStyle.swatch,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(AnalysisStyle.barInner),
      ),
    ),
  );
}

class _Upcoming extends StatelessWidget {
  const _Upcoming({required this.days});

  final List<UpcomingDay> days;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final most = days.map((day) => day.cards).reduce(max);
    return AnalysisPanel(
      children: [
        PanelTitle(glyph: AppGlyph.calendar, title: l10n.analysisUpcomingTitle),
        if (most == 0)
          Text(
            keepWords(l10n.analysisUpcomingNone),
            semanticsLabel: l10n.analysisUpcomingNone,
            style: AnalysisStyle.line.copyWith(color: colors.ink2),
          )
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: AnalysisStyle.upcomingGap,
            children: [
              for (final (index, day) in days.indexed)
                Expanded(
                  child: _UpcomingBar(
                    cards: day.cards,
                    height: AnalysisStyle.upcomingHeight * day.cards / most,
                    label: index == 0
                        ? l10n.analysisTomorrow
                        : analysisWeekday(context, day.date, short: true),
                    tomorrow: index == 0,
                    most: day.cards == most,
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _UpcomingBar extends StatelessWidget {
  const _UpcomingBar({
    required this.cards,
    required this.height,
    required this.label,
    required this.tomorrow,
    required this.most,
  });

  final int cards;
  final double height;
  final String label;
  final bool tomorrow;
  final bool most;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    Widget fitted(String text, TextStyle style) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(text, style: style),
    );
    return Semantics(
      label: l10n.analysisDayCards(label, cards),
      child: ExcludeSemantics(
        child: Column(
          spacing: AppSpace.s4,
          children: [
            fitted(
              '$cards',
              AnalysisStyle.small.copyWith(
                color: most ? colors.ink : colors.ink2,
                fontWeight: most ? FontWeight.w800 : null,
              ),
            ),
            Container(
              height: height,
              decoration: BoxDecoration(
                color: tomorrow ? colors.accent : colors.progressLearning,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(AnalysisStyle.upcomingTop),
                  bottom: Radius.circular(AnalysisStyle.upcomingBottom),
                ),
              ),
            ),
            fitted(
              label,
              AnalysisStyle.small.copyWith(
                color: tomorrow ? colors.accent : colors.ink2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Studied extends StatelessWidget {
  const _Studied({required this.read});

  final AnalysisRead read;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final analysis = read.analysis;
    final last = analysis.lastWeekTime;
    final difference = last == null
        ? null
        : analysis.weekTime.inMinutes - last.inMinutes;
    return AnalysisPanel(
      children: [
        PanelTitle(
          glyph: AppGlyph.sprout,
          title: l10n.analysisStudiedTitle,
          link: analysis.firstWeek ? null : l10n.analysisCalendar,
          onLink: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => StudyCalendarScreen(
                studied: analysis.studied,
                today: read.today,
              ),
            ),
          ),
        ),
        if (analysis.firstWeek)
          _Week(studied: analysis.studied, today: read.today)
        else
          _Weeks(studied: analysis.studied, today: read.today),
        Divider(height: AppSpace.s32, color: colors.hairline),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _Figure(
                  title: l10n.analysisStreakTitle,
                  figure: l10n.analysisDays(read.streak),
                  line: analysis.firstWeek
                      ? null
                      : l10n.analysisBest(read.bestStreak),
                ),
              ),
              VerticalDivider(width: AppSpace.s32, color: colors.hairline),
              Expanded(
                child: _Figure(
                  title: l10n.analysisWeekTitle,
                  figure: analysisTime(l10n, analysis.weekTime),
                  line: switch (difference) {
                    null => null,
                    0 => l10n.analysisSameAsLast,
                    > 0 => l10n.analysisMoreThanLast(
                      analysisTime(l10n, Duration(minutes: difference)),
                    ),
                    _ => l10n.analysisLessThanLast(
                      analysisTime(l10n, Duration(minutes: -difference)),
                    ),
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.title, required this.figure, this.line});

  final String title;
  final String figure;
  final String? line;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final line = this.line;
    final small = AnalysisStyle.small.copyWith(color: colors.ink2);
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(keepWords(title), semanticsLabel: title, style: small),
          Text(figure, style: AnalysisStyle.number.copyWith(color: colors.ink)),
          if (line != null)
            Text(keepWords(line), semanticsLabel: line, style: small),
        ],
      ),
    );
  }
}

/// The Monday of the week [date] is in.
DateTime _monday(DateTime date) =>
    date.subtract(Duration(days: date.weekday - 1));

/// The shade of a day with [day]'s cards, the busiest shown day holding
/// [most].
Color _shade(AppColors colors, DayStudy? day, int most) =>
    AnalysisStyle.heat(colors)[heatLevel(day?.cards ?? 0, most)];

/// This week's seven days, each under its letter, for the first week.
class _Week extends StatelessWidget {
  const _Week({required this.studied, required this.today});

  final Map<DateTime, DayStudy> studied;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final dates = [
      for (var day = 0; day < 7; day++) _monday(today).add(Duration(days: day)),
    ];
    final most = dates.fold(0, (most, d) => max(most, studied[d]?.cards ?? 0));
    return Row(
      spacing: AnalysisStyle.weekGap,
      children: [
        for (final date in dates)
          Expanded(
            child: Semantics(
              label: l10n.analysisDayCards(
                analysisWeekday(context, date),
                studied[date]?.cards ?? 0,
              ),
              child: ExcludeSemantics(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: _shade(colors, studied[date], most),
                      borderRadius: BorderRadius.circular(AppRadius.cover),
                      border: date == today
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
                          analysisWeekday(context, date, short: true),
                          style: AnalysisStyle.line.copyWith(
                            // The darker shades take the surface's colour.
                            color:
                                heatLevel(studied[date]?.cards ?? 0, most) > 1
                                ? colors.surface
                                : colors.ink,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// As many weeks as fit, this one last, a column each from Monday, and the
/// legend of their shades.
class _Weeks extends StatelessWidget {
  const _Weeks({required this.studied, required this.today});

  final Map<DateTime, DayStudy> studied;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final small = AnalysisStyle.small.copyWith(color: colors.ink2);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpace.s8,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final weeks = max(
              1,
              (constraints.maxWidth + AnalysisStyle.cellGap) ~/
                  AnalysisStyle.weekColumn,
            );
            final first = _monday(today)
                .subtract(Duration(days: 7 * (weeks - 1)));
            final columns = [
              for (var week = 0; week < weeks; week++)
                [
                  for (var day = 0; day < 7; day++)
                    first.add(Duration(days: 7 * week + day)),
                ],
            ];
            var most = 0;
            var days = 0;
            for (final date in columns.expand((column) => column)) {
              if (studied[date] case final day?) {
                days++;
                most = max(most, day.cards);
              }
            }
            return Semantics(
              label: l10n.analysisStudiedSemantics(weeks, days),
              child: Row(
                spacing: AnalysisStyle.cellGap,
                children: [
                  for (final column in columns)
                    Expanded(
                      child: Column(
                        spacing: AnalysisStyle.cellGap,
                        children: [
                          for (final date in column)
                            AspectRatio(
                              aspectRatio: 1,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: _shade(colors, studied[date], most),
                                  borderRadius: BorderRadius.circular(
                                    AnalysisStyle.cellRadius,
                                  ),
                                  border: date == today
                                      ? Border.all(
                                          color: colors.todayMark,
                                          width: AnalysisStyle.todayRing,
                                        )
                                      : null,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            );
          },
        ),
        ExcludeSemantics(
          child: Wrap(
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpace.s4,
            children: [
              Text(l10n.analysisLess, style: small),
              for (final shade in AnalysisStyle.heat(colors))
                _Swatch(color: shade),
              Text(l10n.analysisMore, style: small),
            ],
          ),
        ),
      ],
    );
  }
}
