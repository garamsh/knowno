import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart' hide Card;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show NumberFormat;

import '../../deck/deck.dart';
import '../../design/app_notice.dart';
import 'study_coach.dart';
import '../../design/app_icon.dart';
import '../../design/empty_state.dart';
import '../../design/theme.dart';
import '../../design/word_break.dart';
import '../../l10n/app_localizations.dart';
import 'autoplay.dart';
import 'current_card.dart';
import 'failure.dart';
import 'failure_message.dart';
import 'moment_card.dart';
import 'providers.dart';
import 'queue.dart' show studyDateOf, studyDayStart;
import 'previous_card.dart';
import 'previous_placeholder.dart';
import 'rust/api/engine.dart';
import 'session.dart';
import 'stop_sound.dart';
import 'study_rereads.dart';
import 'study_style.dart';

/// The study coach's steps: answering "Know", answering "Don't know", and
/// changing an answered card.
enum _CoachStep {
  know,
  dontKnow,
  redecide;

  /// The step after this one; null after the last.
  _CoachStep? get next => switch (this) {
    know => dontKnow,
    dontKnow => redecide,
    redecide => null,
  };

  /// The step before this one; the first is its own.
  _CoachStep get previous => switch (this) {
    know => know,
    dontKnow => know,
    redecide => dontKnow,
  };
}

/// Opens a session over [decks] in a [StudyScreen]. True where it was left
/// from the card saying its one note ran out, so the caller shows that note.
Future<bool> openStudy(BuildContext context, DeckSelection decks) async {
  final noteDone = await Navigator.of(context)
      .push(MaterialPageRoute<bool>(builder: (_) => StudyScreen(decks: decks)));
  return noteDone ?? false;
}

/// Studies the cards of [decks] left today in one session, one card at a time,
/// answered by swiping, below the card answered just before it, for as long as
/// the user goes on; leaving goes back to the screen before it, once that shows
/// the answers given here (ADR 0378).
///
/// Reaching the day's goal, finishing a backlog and running out of cards each
/// say so in the next card's place ([MomentCard]), below the card just
/// answered, which still takes a change. A goal reached by the last card says
/// so once, on one card.
///
/// On a device's first session, a coach teaches the swipes on the cards, and
/// "안내 다시 보기" shows it again.
class StudyScreen extends ConsumerStatefulWidget {
  const StudyScreen({super.key, required this.decks});

  final DeckSelection decks;

  @override
  ConsumerState<StudyScreen> createState() => _StudyScreenState();
}

class _StudyScreenState extends ConsumerState<StudyScreen>
    with SingleTickerProviderStateMixin {
  late final StudySession _session;

  /// The coach's step; null while it does not show.
  _CoachStep? _coach;

  /// Drives the coach's demonstration, one cycle after another.
  late final _demo = AnimationController(vsync: this, duration: coachCycle);

  /// Whether the session has been studied on screen, after which the coach
  /// is no longer started on its own.
  var _studied = false;

  /// Whether the session is being left.
  var _leaving = false;

  /// When the next review is due, read once no card is left.
  Future<DateTime?>? _nextReview;
  late final AppLifecycleListener _lifecycle;
  late ScaffoldMessengerState _messenger;
  late AppLocalizations _l10n;

  /// The places of the two cards.
  final _places = GlobalKey();

  @override
  void initState() {
    super.initState();
    final clock = ref.read(studyClockProvider);
    _session = StudySession(
      decks: widget.decks,
      cards: ref.read(deckRepositoryProvider),
      repository: ref.read(studyRepositoryProvider),
      scheduler: ref.read(schedulerProvider),
      clock: clock,
      random: ref.read(studyRandomProvider)(clock()),
      onFailure: _report,
      offsetAt: ref.read(studyZoneProvider),
    )..addListener(_onSession);
    // An answer counts only the time the app is resumed.
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        if (state == AppLifecycleState.resumed) {
          _session.resume();
        } else {
          // A sound does not play on in the background.
          stopSound(_providers);
          _session.pause();
        }
      },
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Kept for writes that fail after this screen has closed.
    _messenger = ScaffoldMessenger.of(context);
    _providers = ProviderScope.containerOf(context, listen: false);
    _l10n = AppLocalizations.of(context);
  }

  /// Whether each card's front sound plays as it appears, read once as the
  /// session opens.
  late final _autoplay = autoplaysAudio(ref.read(studyStorageProvider));

  /// The providers, kept to stop a sound still playing when the screen
  /// closes.
  late ProviderContainer _providers;

  @override
  void dispose() {
    stopSound(_providers);
    _demo.dispose();
    _lifecycle.dispose();
    _session.dispose();
    super.dispose();
  }

  /// The first time a card is on screen, starts the coach unless it has shown
  /// on this device, and stores it as shown. What a session stops to say ends
  /// the coach.
  void _onSession() {
    final state = _session.state;
    if (state case SessionStudying(moment: _?) || SessionAllSeen()) {
      _endCoach();
    }
    if (state is! SessionAllSeen) _nextReview = null;
    if (!_studied && state is SessionStudying && state.moment == null) {
      _studied = true;
      final storage = ref.read(studyStorageProvider);
      if (storage.getBool(studyCoachShownKey) != true) {
        unawaited(storage.setBool(studyCoachShownKey, true));
        _startCoach();
      }
    }
  }

  /// Starts the coach at its first step; its demonstration moves unless
  /// reduce motion is on, where each step holds still.
  void _startCoach() {
    _coach = _CoachStep.know;
    if (!MediaQuery.disableAnimationsOf(context) && !_demo.isAnimating) {
      _demo.repeat();
    }
  }

  /// Leaves the session for the screen before it. With an answer given, that
  /// screen reads the day again first, which waits for the answers' writes.
  Future<void> _leave() async {
    if (_leaving) return;
    stopSound(_providers);
    if (_session.answered) {
      setState(() => _leaving = true);
      await rereadStudy(ref.read(studyReadersProvider));
      if (!mounted) return;
    }
    Navigator.of(context).pop(switch (_session.state) {
      SessionAllSeen(:final noteOnly) => noteOnly,
      _ => false,
    });
  }

  void _setCoach(_CoachStep? step) {
    if (step == null && _coach == null) return;
    setState(() => step == null ? _endCoach() : _coach = step);
  }

  void _endCoach() {
    _coach = null;
    _demo.reset();
  }

  void _answer(Answer answer) {
    _setCoach(null);
    _session.answer(answer);
  }

  void _report(StudyFailure failure) =>
      _messenger.showSnackBar(AppNotice(describeStudyFailure(_l10n, failure)));

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _session,
      builder: (context, _) {
        final state = _session.state;
        return PopScope(
          // Back with an answer given waits as the other ways out do.
          canPop: !_session.answered,
          onPopInvokedWithResult: (popped, _) {
            if (!popped) _leave();
          },
          // Nothing is opened or answered on a screen being left.
          child: AbsorbPointer(
            absorbing: _leaving,
            child: Scaffold(
              body: SafeArea(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _TopBar(
                      progress: switch (state) {
                        SessionStudying(:final progress) => progress,
                        SessionAllSeen(:final progress) => progress,
                        _ => null,
                      },
                      onClose: _leave,
                    ),
                    Expanded(child: _body(context, state)),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _body(BuildContext context, SessionState state) {
    final l10n = AppLocalizations.of(context);
    final (previous, current) = switch (state) {
      SessionLoading() => (
        null,
        const Center(child: CircularProgressIndicator()),
      ),
      CardsUnreadable(:final failure) => (
        null,
        Center(child: Text(describeFailure(l10n, failure))),
      ),
      StatesUnreadable(:final failure) => (
        null,
        Center(child: Text(describeStudyFailure(l10n, failure))),
      ),
      SessionStudying(:final previous, moment: final moment?) => (
        previous,
        moment == SessionMoment.goalReached
            ? _endCard(context, goal: true, left: true)
            : _backlogDone(context),
      ),
      // A backlog done with no card left says no more than that.
      SessionAllSeen(:final previous, :final moment, :final noteOnly) => (
        previous,
        _endCard(
          context,
          goal: moment == SessionMoment.goalReached,
          left: false,
          noteOnly: noteOnly,
        ),
      ),
      SessionStudying(:final current, :final previous) => (
        previous,
        AnimatedBuilder(
          // A new key for each card shown, a re-shown card included.
          key: ValueKey(('card', previous.length)),
          animation: _demo,
          builder: (context, _) => CurrentCard(
            card: current,
            autoplay: _autoplay,
            onAnswer: _answer,
            onGuide: () => setState(_startCoach),
            onDragStart: () => _setCoach(null),
            demo: switch (_coach) {
              _CoachStep.know => Answer.know,
              _CoachStep.dontKnow => Answer.dontKnow,
              _ => null,
            },
            demoProgress: _demoProgress(context),
            coach: _coachCaption(),
            next: state.more,
          ),
        ),
      ),
      SessionEmpty() => (
        null,
        CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.s20,
                0,
                AppSpace.s20,
                AppSpace.s24,
              ),
              sliver: SliverEmptyState(
                first: true,
                title: l10n.noCards,
                action: (
                  label: l10n.close,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ),
          ],
        ),
      ),
    };
    if (previous == null) return current;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    Widget switcher(
      Widget? child,
      AnimatedSwitcherTransitionBuilder transition,
    ) => AnimatedSwitcher(
      duration: reduceMotion
          ? StudyStyle.fadeDuration
          : StudyStyle.settleDuration,
      switchInCurve: Curves.easeOutCubic,
      transitionBuilder: reduceMotion
          ? AnimatedSwitcher.defaultTransitionBuilder
          : transition,
      layoutBuilder: (current, previous) =>
          Stack(fit: StackFit.expand, children: [...previous, ?current]),
      child: child,
    );
    final newest = previous.lastOrNull;
    final earlier = switch (state) {
      SessionStudying(:final earlier) => earlier,
      _ => null,
    };
    // The previous card's place holds the coach's sample in its last step;
    // otherwise the card answered last in the session, or the day's last card
    // from an earlier session, or, while studying, the empty place's outline.
    final Widget? above = switch (state) {
      SessionStudying() when _coach == _CoachStep.redecide => AnimatedBuilder(
        key: const ValueKey('coach'),
        animation: _demo,
        builder: (context, _) => PreviousCardDemo(
          front: [TextContent(l10n.studyCoachSampleFront)],
          back: [TextContent(l10n.studyCoachSampleBack)],
          progress: _demoProgress(context),
        ),
      ),
      _ when newest != null => PreviousCardView(
        // A new key for each answer, so the card answered just now rises in
        // and a change of its answer leaves it in place.
        key: ValueKey(newest.position),
        card: newest,
        onRedecide: (answer) => _session.redecide(newest.position, answer),
      ),
      _ when earlier != null => EarlierCardView(
        key: const ValueKey('earlier'),
        earlier: earlier,
      ),
      SessionStudying() => const PreviousPlaceholder(
        key: ValueKey('placeholder'),
      ),
      _ => null,
    };
    // While the coach shows the current card's answers, what is above it
    // steps back.
    final dimmed = _coach == _CoachStep.know || _coach == _CoachStep.dontKnow;
    // On a small screen a card that stops the session leaves the one above it
    // room for a line of its word, and the screen scrolls where both do not
    // fit.
    final stopped = switch (state) {
      SessionAllSeen() => true,
      SessionStudying(:final moment) => moment != null,
      _ => false,
    };
    final keptAbove =
        stopped &&
            MediaQuery.sizeOf(context).height < StudyStyle.momentSmallScreen
        ? MediaQuery.textScalerOf(context).scale(
                StudyStyle.previousFront.fontSize! *
                    StudyStyle.previousFront.height!,
              ) +
              StudyStyle.cardPadding * 2
        : null;
    return LayoutBuilder(
      builder: (context, constraints) {
        final heights = StudyStyle.cardHeights(constraints.maxHeight);
        // What the two cards' places share.
        final below =
            constraints.maxHeight -
            StudyStyle.topGap -
            StudyStyle.currentBottomGap -
            StudyStyle.cardGap;
        final places = Padding(
          // Keeps the cards' state as the screen starts or stops scrolling.
          key: _places,
          padding: const EdgeInsets.fromLTRB(
            StudyStyle.cardMargin,
            StudyStyle.topGap,
            StudyStyle.cardMargin,
            StudyStyle.currentBottomGap,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Gives up height where a large text size leaves what is under
              // it too little.
              Expanded(
                // Tight, so that the card above is not measured.
                child: SizedBox(
                  height: keptAbove,
                  child: AnimatedOpacity(
                    opacity: dimmed ? StudyStyle.coachDim : 1,
                    duration: StudyStyle.fadeDuration,
                    child: switcher(above, _rise),
                  ),
                ),
              ),
              const SizedBox(height: StudyStyle.cardGap),
              // What the session stops to say comes in its own way.
              ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: below - heights.previous,
                  maxHeight: below,
                ),
                child: IntrinsicHeight(
                  child: switch (state) {
                    SessionStudying(moment: null) => switcher(current, _emerge),
                    _ => current,
                  },
                ),
              ),
            ],
          ),
        );
        if (keptAbove == null) return places;
        return SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: IntrinsicHeight(child: places),
          ),
        );
      },
    );
  }

  /// A backlog's last review answered, above the guide's row, as the current
  /// card stands.
  Widget _backlogDone(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: MomentCard(
            key: const ValueKey('backlogDone'),
            title: l10n.backlogDoneTitle,
            line: l10n.studyMayGoOn,
            onGoOn: _session.goOn,
            onDone: _leave,
          ),
        ),
        const SizedBox(height: StudyStyle.guideGap),
        // Going on brings a card for the coach to show on.
        _coachCaption() ??
            GuideButton(
              onGuide: () {
                _session.goOn();
                setState(_startCoach);
              },
            ),
      ],
    );
  }

  /// The day's [goal] met, or no card left, in the next card's place and the
  /// guide's row's. With cards [left] it offers to go on to them; with none it
  /// says when the next review is. The goal's card is one card, which stays as
  /// it is changed from the one to the other.
  Widget _endCard(
    BuildContext context, {
    required bool goal,
    required bool left,
    bool noteOnly = false,
  }) {
    final l10n = AppLocalizations.of(context);
    return FutureBuilder(
      key: ValueKey(goal ? 'goalReached' : 'allSeen'),
      future: left ? null : _nextReview ??= _session.nextReview(),
      builder: (context, next) => MomentCard(
        mascot: true,
        title: goal
            ? l10n.goalReachedTitle
            : noteOnly
            ? l10n.allSeenNoteTitle
            : l10n.allSeenTitle,
        line: left
            ? l10n.studyMayGoOn
            : switch (next.data) {
                null => null,
                final day when _isTomorrow(day) => l10n.allSeenTomorrow,
                final day => l10n.allSeenLater(day),
              },
        onGoOn: left ? _session.goOn : null,
        onDone: _leave,
      ),
    );
  }

  bool _isTomorrow(DateTime day) {
    final today = studyDateOf(
      studyDayStart(
        ref.read(studyClockProvider)(),
        ref.read(studyZoneProvider),
      ),
      ref.read(studyZoneProvider),
    );
    return !day.isAfter(today.add(const Duration(days: 1)));
  }

  /// The coach's progress through its cycle: held where the card is out under
  /// reduce motion, so each step is a still image.
  double _demoProgress(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context)
      ? StudyStyle.coachStill
      : _demo.value;

  /// The coach's caption in the guide's row's place while it shows.
  Widget? _coachCaption() {
    final step = _coach;
    if (step == null) return null;
    return StudyCoach(
      line: keepWords(switch (step) {
        _CoachStep.know => _l10n.studyCoachKnow,
        _CoachStep.dontKnow => _l10n.studyCoachDontKnow,
        _CoachStep.redecide => _l10n.studyCoachRedecide,
      }),
      step: step.index,
      steps: _CoachStep.values.length,
      onPrevious: () => _setCoach(step.previous),
      onNext: () => _setCoach(step.next),
    );
  }
}

/// Rises the card answered just now into the previous card's place.
Widget _rise(Widget child, Animation<double> animation) => AnimatedBuilder(
  animation: animation,
  builder: (context, child) => Transform.translate(
    offset: Offset(0, StudyStyle.emergeOffset * (1 - animation.value)),
    child: FadeTransition(opacity: animation, child: child),
  ),
  child: child,
);

/// Brings the next card up from slightly below and smaller.
Widget _emerge(Widget child, Animation<double> animation) => AnimatedBuilder(
  animation: animation,
  builder: (context, child) => Transform.translate(
    offset: Offset(0, StudyStyle.emergeOffset * (1 - animation.value)),
    child: Transform.scale(
      scale:
          StudyStyle.emergeScale +
          (1 - StudyStyle.emergeScale) * animation.value,
      child: FadeTransition(opacity: animation, child: child),
    ),
  ),
  child: child,
);

/// The close button, and the cards finished today as a bar and a count: towards
/// the day's goal, then, once it is reached, out of every card (ADR 0389).
class _TopBar extends StatelessWidget {
  const _TopBar({required this.progress, required this.onClose});

  final SessionProgress? progress;
  final VoidCallback onClose;

  /// How far the close button's tap target reaches past its icon.
  static const _closeOverhang =
      (kMinInteractiveDimension - StudyStyle.closeIcon) / 2;

  /// What the bar counts: the cards finished toward the goal, then every card
  /// known.
  static int _done(SessionProgress progress) =>
      progress.reached ? progress.known : progress.finished;

  /// What the bar counts up to: the goal, then every card.
  static int _whole(SessionProgress progress) =>
      progress.reached ? progress.cards : progress.goal;

  /// "9 / 23장" towards the goal, then "264 / 600장", the first count in bold.
  static TextSpan _count(AppLocalizations l10n, SessionProgress progress) {
    final count = l10n.studyOfGoal(_done(progress), _whole(progress));
    final done = NumberFormat.decimalPattern(l10n.localeName)
        .format(_done(progress));
    final at = count.indexOf(done);
    if (at < 0) return TextSpan(text: count);
    return TextSpan(
      children: [
        TextSpan(text: count.substring(0, at)),
        TextSpan(
          text: done,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        TextSpan(text: count.substring(at + done.length)),
      ],
    );
  }

  /// The bar's filled share on a track [width] wide: out of every card, a
  /// count too small to see still shows the bar's start.
  static double _share(SessionProgress progress, double width) {
    final whole = _whole(progress);
    final share = whole == 0 ? 0.0 : min(1.0, _done(progress) / whole);
    if (_done(progress) == 0) return share;
    return max(share, min(1.0, StudyStyle.progressHeight / width));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final progress = this.progress;
    return Material(
      color: colors.ground,
      child: SizedBox(
        height: StudyStyle.topBarHeight,
        child: Padding(
          // The close button's tap target reaches past its icon on each side.
          padding: const EdgeInsets.only(
            left: StudyStyle.topBarLeft - _TopBar._closeOverhang,
            right: StudyStyle.topBarRight,
          ),
          child: LayoutBuilder(
            builder: (context, bar) => Row(
              children: [
                IconButton(
                  tooltip: l10n.close,
                  icon: AppIcon(
                    AppGlyph.close,
                    size: StudyStyle.closeIcon,
                    color: colors.ink,
                  ),
                  onPressed: onClose,
                ),
                const SizedBox(
                  width: StudyStyle.topBarGap - _TopBar._closeOverhang,
                ),
                Expanded(
                  child: progress == null
                      ? const SizedBox.shrink()
                      : LayoutBuilder(
                          builder: (context, track) => LinearProgressIndicator(
                            value: _share(progress, track.maxWidth),
                            minHeight: StudyStyle.progressHeight,
                            color: colors.accent,
                            backgroundColor: colors.hairline,
                            borderRadius: BorderRadius.circular(
                              StudyStyle.progressHeight,
                            ),
                            semanticsLabel: progress.reached
                                ? l10n.studyOfCardsSpoken(
                                    progress.cards,
                                    progress.known,
                                  )
                                : _count(l10n, progress).toPlainText(),
                          ),
                        ),
                ),
                if (progress != null) ...[
                  const SizedBox(width: StudyStyle.topBarGap),
                  // On one line in at most half the bar, shrunk only where a
                  // large text size makes the counts wider or taller than that.
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: bar.maxWidth / 2),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: ExcludeSemantics(
                        child: Text.rich(
                          _count(l10n, progress),
                          style: AppType.count.copyWith(
                            color: colors.ink,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
