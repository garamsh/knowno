import 'dart:async';
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../deck/deck.dart' show DeckFailure;
import '../../design/app_button.dart';
import '../../design/bottom_actions.dart';
import '../../design/home_grass.dart';
import '../../design/home_scene.dart';
import '../../design/mascot.dart';
import '../../design/sky_over_ground.dart';
import '../../design/theme.dart';
import '../../design/word_break.dart';
import '../../l10n/app_localizations.dart';
import 'failure.dart';
import 'session.dart';
import 'streak_days.dart';
import 'tomorrow.dart';

/// What a session finished, on 홈's own sky and ground (ADR 0343): the day's
/// goal, its notes alone or cards past the goal, over the cards answered and
/// their minutes; the mascot on the hill, and the streak over the week, where
/// 홈 has them; and under them what is left today or, at the day's goal, what
/// tomorrow is expected to take.
///
/// Where the session met the goal, today fills, its check comes with the new
/// count, the grass grows by the day, and then the lines under them show (ADR
/// 0351); reduce motion shows them as they end.
///
/// "완료" calls [onDone]. While other notes have cards left today, "이어서
/// 학습" beside it calls [onGoOn].
class FinishView extends ConsumerStatefulWidget {
  const FinishView({
    super.key,
    required this.finish,
    required this.onDone,
    required this.onGoOn,
  });

  final SessionFinish finish;
  final VoidCallback onDone;
  final VoidCallback onGoOn;

  @override
  ConsumerState<FinishView> createState() => _FinishViewState();
}

class _FinishViewState extends ConsumerState<FinishView>
    with SingleTickerProviderStateMixin {
  final _clearance = SceneClearance();

  /// What tomorrow is expected to take, once read.
  ({int cards, int minutes})? _tomorrow;

  /// Today's way to being met, over [_meets]: it fills, its check comes, the
  /// grass grows, and the lines under the week show.
  late final _meeting = AnimationController(vsync: this, duration: _meets);
  static const _meets = Duration(milliseconds: 1700);
  static const _fills = Interval(0, 500 / 1700, curve: Curves.easeInOut);
  static const _checks = Interval(500 / 1700, 700 / 1700);
  static const _grows = Interval(
    700 / 1700,
    1500 / 1700,
    curve: Curves.easeInOut,
  );
  static const _tells = Interval(1500 / 1700, 1);
  late final _growing = _meeting.drive(CurveTween(curve: _grows));

  /// The room the lines under the week take, the tab bar's, which 홈 has in
  /// their place, so the streak stands where it does on 홈.
  static const _lines = AppSize.tabBar + AppSpace.s8;

  @override
  void initState() {
    super.initState();
    if (widget.finish.kind == FinishKind.goal) unawaited(_readTomorrow());
  }

  @override
  void didUpdateWidget(FinishView old) {
    super.didUpdateWidget(old);
    if (widget.finish.kind == FinishKind.goal &&
        old.finish.kind != FinishKind.goal) {
      unawaited(_readTomorrow());
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.finish.metFrom == null ||
        MediaQuery.disableAnimationsOf(context)) {
      _meeting.value = 1;
    } else if (_meeting.isDismissed) {
      unawaited(_meeting.forward());
    }
  }

  /// Reads what tomorrow takes once the session's answers are stored. The
  /// screen says nothing of a tomorrow it cannot read.
  Future<void> _readTomorrow() async {
    try {
      final tomorrow = await readTomorrow(ref);
      if (mounted) setState(() => _tomorrow = tomorrow);
    } on DeckFailure {
      return;
    } on StudyFailure {
      return;
    }
  }

  @override
  void dispose() {
    _meeting.dispose();
    _clearance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final l10n = AppLocalizations.of(context);
    final SessionFinish(:kind, :left) = widget.finish;
    final goesOn = kind == FinishKind.decks && left != null;
    final done = AppButton(
      label: l10n.studyDone,
      variant: goesOn ? AppButtonVariant.secondary : AppButtonVariant.primary,
      size: AppButtonSize.cta,
      onPressed: widget.onDone,
    );
    // The sky is drawn under the status bar, whose glyphs are light on it.
    return AnnotatedRegion(
      value: AppStatusBar.over(Brightness.dark),
      child: PopScope(
        // Still while the screen goes away.
        onPopInvokedWithResult: (popped, _) {
          if (popped) _meeting.stop();
        },
        child: Scaffold(
          backgroundColor: colors.ground,
          // So the grass goes on behind the actions. Where the words need more
          // than the screen, at a large text size, they scroll above them.
          extendBody: true,
          body: LayoutBuilder(
            builder: (context, constraints) {
              final bar = MediaQuery.paddingOf(context).bottom;
              return Padding(
                padding: EdgeInsets.only(bottom: bar),
                child: SingleChildScrollView(
                  clipBehavior: Clip.none,
                  child: SkyOverGround(
                    viewport: constraints.maxHeight - bar,
                    sky:
                        MediaQuery.sizeOf(context).height *
                        SkyOverGround.skyShare,
                    children: [_sky(context), _ground(context)],
                  ),
                ),
              );
            },
          ),
          bottomNavigationBar: BottomActions(
            secondary: done,
            primary: goesOn
                ? AppButton(
                    label: l10n.finishGoOn,
                    size: AppButtonSize.cta,
                    onPressed: widget.onGoOn,
                  )
                : null,
          ),
        ),
      ),
    );
  }

  Widget _sky(BuildContext context) {
    final colors = AppColors.of(context);
    final l10n = AppLocalizations.of(context);
    final SessionFinish(:kind, :cards, :timeSpent) = widget.finish;
    final title = switch (kind) {
      FinishKind.goal => l10n.finishGoal,
      FinishKind.decks => l10n.finishDecks,
      FinishKind.extra => l10n.finishExtra,
    };
    Widget words(String text, TextStyle style) => KeepClear(
      clearance: _clearance,
      child: Text(
        keepWords(text),
        semanticsLabel: text.replaceAll('\n', ' '),
        textAlign: TextAlign.center,
        style: style.copyWith(color: colors.onHero),
      ),
    );
    return ColoredBox(
      color: colors.hero,
      child: Stack(
        children: [
          Positioned.fill(
            child: HomeScene(
              clearance: _clearance,
              grass: widget.finish.grass,
              growing: widget.finish.grew ? _growing : null,
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpace.gutter,
              MediaQuery.paddingOf(context).top + AppSpace.s12,
              AppSpace.gutter,
              homeMascotFoot + AppSize.mascotHero,
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: AppSpace.s8,
                children: [
                  Semantics(
                    header: true,
                    liveRegion: true,
                    child: words(title, AppType.heroTitle),
                  ),
                  words(
                    l10n.finishSummary(
                      cards,
                      timeSpent < const Duration(minutes: 1)
                          ? 0
                          : (timeSpent.inMilliseconds / 60000).ceil(),
                    ),
                    AppType.bodyStrong,
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: homeMascotFoot,
            child: Center(
              child: KeepClear(
                clearance: _clearance,
                child: const Mascot(
                  expression: MascotExpression.happy,
                  size: AppSize.mascotHero,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _ground(BuildContext context) {
    final colors = AppColors.of(context);
    final l10n = AppLocalizations.of(context);
    final SessionFinish(:kind, :streak, :week, :left, :grass, :grew, :metFrom) =
        widget.finish;
    final tomorrow = _tomorrow;
    final grown = kind == FinishKind.goal && grew ? l10n.finishGrew : null;
    final (strong, line) = switch (kind) {
      FinishKind.decks when left != null => (
        l10n.finishLeft(left.cards),
        l10n.homeMinutes(left.minutes),
      ),
      FinishKind.goal when tomorrow != null && tomorrow.cards > 0 => (
        grown,
        l10n.finishTomorrow(tomorrow.cards, tomorrow.minutes),
      ),
      _ => (grown, null),
    };
    Widget text(String words, TextStyle style, Color color) => OffGrass(
      child: Text(
        keepWords(words),
        semanticsLabel: words,
        textAlign: TextAlign.center,
        style: style.copyWith(color: color),
      ),
    );
    return HomeGrass(
      days: grass,
      growing: grew ? _growing : null,
      below: MediaQuery.paddingOf(context).bottom,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpace.gutter,
          AppSpace.s4,
          AppSpace.gutter,
          0,
        ),
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: left == null
                    ? null
                    : AnimatedBuilder(
                        animation: _meeting,
                        builder: (context, _) => StreakDays(
                          streak: streak,
                          week: week,
                          meeting: metFrom == null || _meeting.isCompleted
                              ? null
                              : (
                                  share: lerpDouble(
                                    metFrom,
                                    1,
                                    _fills.transform(_meeting.value),
                                  )!,
                                  check: _checks.transform(_meeting.value),
                                ),
                        ),
                      ),
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: _lines),
              child: FadeTransition(
                opacity: _meeting.drive(CurveTween(curve: _tells)),
                // Read from the start, whatever is drawn of it.
                alwaysIncludeSemantics: true,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: AppSpace.s4,
                  children: [
                    if (strong != null)
                      text(strong, AppType.bodyStrong, colors.ink),
                    if (line != null) text(line, AppType.label, colors.dayText),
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
