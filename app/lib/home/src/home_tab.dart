import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../account/account.dart';
import '../../assistant/assistant.dart';
import '../../deck/deck.dart';
import '../../design/app_button.dart';
import '../../design/app_icon.dart';
import '../../design/home_grass.dart';
import 'home_scene.dart';
import '../../design/mascot.dart';
import 'sky_over_ground.dart';
import '../../design/theme.dart';
import '../../design/word_break.dart';
import '../../l10n/app_localizations.dart';
import '../../sharing/sharing.dart';
import '../../study/study.dart';
import 'above_menu.dart';
import 'exam_days.dart';
import 'goal_chip.dart';
import 'goal_day.dart';
import 'new_deck.dart';
import 'open_assistant.dart';
import 'open_study_time.dart';
import 'study_time_ask.dart';
import 'study_time_sheet.dart';

/// 홈, one screen: the sky, with the app's name, the profile button and the
/// day's words, over a hill on the ground, with the mascot on its crest; on
/// the ground the streak over the last seven study days and the one action.
/// Before the first deck the same screen says how to start. The profile
/// button opens 설정 through [onSettings]; a deck opens in the 노트 tab
/// through [onOpenDeck], and [onNotes] shows that tab.
class HomeTab extends ConsumerWidget {
  const HomeTab({
    super.key,
    required this.onOpenDeck,
    required this.onNotes,
    required this.onSettings,
  });

  final OpenDeck onOpenDeck;
  final VoidCallback onNotes;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final assistant =
        !ref.watch(assistantOfferedProvider) ||
            ref.watch(assistantClientProvider) == null
        ? null
        : _Assistant(
            onOpen: () => unawaited(openAssistant(context)),
            ready: ref.watch(assistantReadyCardsProvider),
          );
    final on = ref.watch(examOpenProvider)
        ? ref.watch(examProvider).value
        : null;
    final exam = on == null
        ? null
        : switch (examDaysLeft(on.date, examToday(ref))) {
            > 0 && final days => AppLocalizations.of(
              context,
            ).examDaysLeft(days),
            _ => AppLocalizations.of(context).examToday,
          };
    return switch ((ref.watch(decksProvider), ref.watch(cardCountsProvider))) {
      (AsyncData(value: final decks), AsyncData(value: final counts)) =>
        switch (DeckSelection.of([for (final deck in decks) deck.id])) {
          null => _Home(
            face: _firstRun(context, ref, assistant),
            assistant: assistant,
            onSettings: onSettings,
          ),
          final all => TodayOverviewReader(
            decks: all,
            builder: (context, overview) {
              final cardless = counts.values.every((count) => count == 0);
              final home = GoalDayMotion(
                overview: switch (overview) {
                  TodayOverview() when !cardless => overview,
                  _ => null,
                },
                builder: (context, moving) => _Home(
                  face: cardless
                      ? _cardless(context, decks)
                      : _face(context, ref, overview, all, exam),
                  assistant: assistant,
                  ground: switch (overview) {
                    _ when cardless => null,
                    TodayOverview(:final streak, :final week) =>
                      ListenableBuilder(
                        listenable: moving.moves,
                        builder: (context, _) => StreakDays(
                          streak: streak,
                          week: week,
                          meeting: moving.meeting,
                        ),
                      ),
                    OverviewUnavailable(:final message) => _ProblemRow(
                      message: message,
                    ),
                    OverviewPending() => null,
                  },
                  grass: switch (overview) {
                    TodayOverview(:final grass) when !cardless => grass,
                    _ => 0,
                  },
                  growing: moving.growing,
                  onSettings: onSettings,
                ),
              );
              return StudyTimeAsking(
                time: switch (overview) {
                  TodayOverview(:final progress) when !cardless =>
                    progress.time,
                  _ => null,
                },
                child: home,
              );
            },
          ),
        },
      _ => const Scaffold(body: Center(child: CircularProgressIndicator())),
    };
  }

  /// Before the first deck: "첫 노트를 만들어 볼까요?", "말랑이와 첫 노트
  /// 만들기", or "새 노트 만들기" where the app offers no chat, and, with
  /// sharing, the public decks.
  _Face _firstRun(BuildContext context, WidgetRef ref, _Assistant? assistant) {
    final l10n = AppLocalizations.of(context);
    final sharing = ref.watch(sharingServiceProvider);
    return _Face(
      mascot: MascotExpression.thinking,
      title: l10n.emptyHomeTitle,
      actions: [
        if (assistant != null)
          AppButton(
            label: l10n.assistantFirstNote,
            size: AppButtonSize.cta,
            onPressed: assistant.onOpen,
          )
        else
          AppButton(
            label: l10n.newDeckTitle,
            size: AppButtonSize.cta,
            onPressed: () => openNewDeck(context, onOpenDeck),
          ),
        if (sharing != null)
          AppButton(
            label: l10n.browsePublicDecks,
            variant: AppButtonVariant.secondary,
            size: AppButtonSize.cta,
            onPressed: () => Navigator.of(aboveMenu(context)).push(
              MaterialPageRoute<void>(builder: (_) => sharing.browseScreen()),
            ),
          ),
      ],
    );
  }

  /// The sky's words and the action for [overview]: today's goal, what was
  /// studied once it is reached, or a day with nothing to review; none while it
  /// is read, and only the action while it cannot be.
  _Face? _face(
    BuildContext context,
    WidgetRef ref,
    TodayOverviewRead overview,
    DeckSelection all,
    String? exam,
  ) {
    final l10n = AppLocalizations.of(context);
    final actions = [
      AppButton(
        label: l10n.homeStudy,
        size: AppButtonSize.cta,
        onPressed: () => unawaited(openStudy(aboveMenu(context), all)),
      ),
    ];
    _Face count(
      int cards,
      MascotExpression mascot,
      String over,
      String line, {
      VoidCallback? onOver,
    }) => _Face(
      mascot: mascot,
      eyebrow: over,
      onEyebrow: onOver,
      title: l10n.homeCards(cards),
      invite: l10n.assistantInviteCards,
      titleStyle: AppType.heroFigure,
      line: line,
      exam: exam,
      actions: actions,
    );
    // 홈's button opens the study time, where that is open.
    VoidCallback? opens(DayProgress progress) => progress.studyMinutes == null
        ? null
        : () => unawaited(openStudyTime(context, ref, progress));
    // What the button says on a day with no goal to name: the time picked, or,
    // while an exam sets the day and the sheet shows no time, exam mode.
    String? timeLabel(DayProgress progress) => switch (progress) {
      (
        studyMinutes: null,
        time: _,
        goal: _,
        finished: _,
        drawn: _,
        cards: _,
        due: _,
        reviews: _,
        head: _,
        met: _,
        minutes: _,
      ) =>
        null,
      _ when progress.time == null => l10n.examMode,
      _ => l10n.homeDailyTime(studyTimeWords(l10n, progress.studyMinutes!)),
    };
    return switch (overview) {
      TodayOverview(:final progress)
          when progress.goal == 0 && progress.finished == 0 =>
        _Face(
          mascot: MascotExpression.sleepy,
          eyebrow: timeLabel(progress),
          onEyebrow: opens(progress),
          title: l10n.homeNoReviews,
          invite: l10n.assistantInviteDone,
          line: l10n.homeRest,
          exam: exam,
          actions: actions,
        ),
      // The line keeps its place where it says nothing.
      TodayOverview(:final progress) => switch (progress) {
        (
          :final goal,
          :final finished,
          drawn: _,
          cards: _,
          due: _,
          reviews: _,
          head: _,
          met: _,
          minutes: _,
          time: _,
          studyMinutes: _,
        )
            when finished >= goal =>
          // With no goal the cards studied are the count, and the line under
          // it names them unless the words over it have to.
          goal == 0
              ? count(
                  finished,
                  MascotExpression.happy,
                  timeLabel(progress) ?? l10n.homeStudied,
                  progress.studyMinutes == null ? ' ' : l10n.homeStudied,
                  onOver: opens(progress),
                )
              : count(
                  goal,
                  MascotExpression.happy,
                  l10n.homeGoal,
                  l10n.homeFinished(finished),
                  onOver: opens(progress),
                ),
        (
          :final goal,
          finished: 0,
          drawn: _,
          cards: _,
          due: _,
          reviews: _,
          head: _,
          met: _,
          :final minutes,
          :final time,
          studyMinutes: _,
        ) =>
          count(goal, MascotExpression.thinking, l10n.homeGoal, switch ((
            minutes,
            time,
          )) {
            (null, _) => ' ',
            (final minutes?, null) => l10n.homeAbout(minutes),
            (final minutes?, DayTime(stretched: true)) => l10n.homeStretched(
              studyTimeWords(l10n, minutes),
            ),
            (final minutes?, _) => l10n.homeAboutTime(
              studyTimeWords(l10n, minutes),
            ),
          }, onOver: opens(progress)),
        (
          :final goal,
          :final finished,
          drawn: _,
          cards: _,
          due: _,
          reviews: _,
          head: _,
          met: _,
          minutes: _,
          time: _,
          studyMinutes: _,
        ) =>
          count(
            goal,
            MascotExpression.thinking,
            l10n.homeGoal,
            l10n.homeFinished(finished),
            onOver: opens(progress),
          ),
      },
      OverviewUnavailable() => _Face(
        mascot: MascotExpression.thinking,
        actions: actions,
      ),
      OverviewPending() => null,
    };
  }

  /// While no deck holds a card: add cards to the one deck, or, with more,
  /// show the 노트 tab to choose one.
  _Face _cardless(BuildContext context, List<Deck> decks) {
    final l10n = AppLocalizations.of(context);
    final (action, onAction) = switch (decks) {
      [final deck] => (l10n.newCard, () => onOpenDeck(deck, addingCard: true)),
      _ => (l10n.addCardsInDecks, onNotes),
    };
    return _Face(
      mascot: MascotExpression.thinking,
      title: l10n.noCardsTitle,
      actions: [
        AppButton(label: action, size: AppButtonSize.cta, onPressed: onAction),
      ],
    );
  }
}

/// 말랑이's way in from 홈: [onOpen] opens the chat, and [ready] is how many
/// cards it has ready, 0 for none.
final class _Assistant {
  const _Assistant({required this.onOpen, required this.ready});

  final VoidCallback onOpen;
  final int ready;
}

/// What 홈 says: the [mascot], and in the sky [eyebrow] over [title] in
/// [titleStyle], over [line]; on the ground the [actions]. The
/// chat bubble says [invite], or its plain line where that is null.
final class _Face {
  const _Face({
    required this.mascot,
    this.eyebrow,
    this.onEyebrow,
    this.title,
    this.invite,
    this.titleStyle = AppType.title,
    this.line,
    this.exam,
    required this.actions,
  });

  final MascotExpression mascot;
  final String? eyebrow;

  /// What [eyebrow] opens; null where it is words alone.
  final VoidCallback? onEyebrow;
  final String? title;
  final String? invite;
  final TextStyle titleStyle;
  final String? line;

  /// How far off the exam is, under [line], or on it on a short screen; null
  /// with no exam on.
  final String? exam;
  final List<Widget> actions;
}

/// Whether 홈 on a screen [height] high has to close its gaps to stay one
/// screen: a button among [face]'s words is taller than the words it stands
/// for.
bool _tight(_Face? face, double height) =>
    height < AppSize.shortScreen && face?.onEyebrow != null;

/// The app's name, read as the screen's heading.
class _AppName extends StatelessWidget {
  const _AppName({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      AppLocalizations.of(context).appTitle,
      style: AppType.title.copyWith(color: color),
    ),
  );
}

/// 홈's one screen: the sky, up behind the status bar, about [SkyOverGround.skyShare] of
/// the screen, its foot a hill on the ground with the mascot on its crest;
/// on the ground [ground], the streak or why the day cannot be read, over
/// the [face]'s actions. Where the words need more than the screen, at a
/// large text size, the page scrolls rather than cut a word.
class _Home extends StatelessWidget {
  const _Home({
    required this.face,
    required this.assistant,
    this.ground,
    this.grass = 0,
    this.growing,
    required this.onSettings,
  });

  final _Face? face;

  /// 말랑이's way in, or null where the app offers no chat.
  final _Assistant? assistant;

  final Widget? ground;

  /// How many days have grown the grass on the ground.
  final int grass;

  /// How far the last of [grass] has grown, while it grows.
  final Animation<double>? growing;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final face = this.face;
    final sky = _Sky(
      face: face,
      assistant: assistant,
      grass: grass,
      growing: growing,
      onSettings: onSettings,
    );
    // The tab bar's height, which the ground goes on behind.
    final bar = MediaQuery.paddingOf(context).bottom;
    // A small screen has no room for the wider gaps, and a short one with a
    // button among the words none for what it would leave otherwise.
    final height = MediaQuery.sizeOf(context).height;
    final small = height <= AppSize.smallScreen;
    final tight = _tight(face, height);
    final gap = switch ((small, tight)) {
      (true, true) => AppSpace.s4,
      (true, false) || (false, true) => AppSpace.s8,
      (false, false) => AppSpace.s16,
    };
    final below = HomeGrass(
      days: grass,
      growing: growing,
      below: bar,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpace.gutter,
          tight ? 0 : AppSpace.s4,
          AppSpace.gutter,
          // The action's raised edge keeps its room.
          max(gap, AppSpace.s8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: gap,
          children: [
            Expanded(child: Center(child: ground)),
            ...?face?.actions,
          ],
        ),
      ),
    );
    // The sky is drawn under the status bar, whose glyphs are light on it.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppStatusBar.over(Brightness.dark),
      child: Scaffold(
        backgroundColor: colors.ground,
        body: Padding(
          padding: EdgeInsets.only(bottom: bar),
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              clipBehavior: Clip.none,
              child: SkyOverGround(
                viewport: constraints.maxHeight,
                sky: MediaQuery.sizeOf(context).height * SkyOverGround.skyShare,
                children: [sky, below],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The sky, over 홈's scene ([HomeScene]): the app's name and the profile
/// button under the status bar, then the [face]'s words centred
/// in what the mascot leaves, the mascot on the crest of the hill at its foot.
class _Sky extends StatefulWidget {
  const _Sky({
    required this.face,
    required this.assistant,
    required this.grass,
    required this.growing,
    required this.onSettings,
  });

  final _Face? face;
  final _Assistant? assistant;
  final int grass;
  final Animation<double>? growing;
  final VoidCallback onSettings;

  @override
  State<_Sky> createState() => _SkyState();
}

class _SkyState extends State<_Sky> {
  final _clearance = SceneClearance();

  @override
  void dispose() {
    _clearance.dispose();
    super.dispose();
  }

  Widget _clear(Widget child) => KeepClear(clearance: _clearance, child: child);

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final _Sky(:face, :assistant, :onSettings) = widget;
    final eyebrow = face?.eyebrow;
    final title = face?.title;
    var line = face?.line;
    var exam = face?.exam;
    final height = MediaQuery.sizeOf(context).height;
    final small = height <= AppSize.smallScreen;
    final tight = _tight(face, height);
    final mascotSize = small ? AppSize.mascotSmall : AppSize.mascotHero;
    // A short screen has no room for a line of its own over the button.
    if (exam != null && height < AppSize.shortScreen) {
      line = line == null || line.trim().isEmpty ? exam : '$line · $exam';
      exam = null;
    }
    final mascot = _clear(
      Mascot(
        plays: true,
        expression: face?.mascot ?? MascotExpression.thinking,
        size: mascotSize,
      ),
    );
    // Under the button, a figure is drawn as far from it as from the line
    // under it, both drawn nearer each other in a layout no taller.
    final figure = face?.titleStyle == AppType.heroFigure;
    final spread = figure && face?.onEyebrow != null;
    Widget nudged(double down, Widget child) => spread
        ? Transform.translate(offset: Offset(0, down), child: child)
        : child;
    final lineUp = small || tight ? 0.0 : -AppSpace.s4;
    Widget words(String text, TextStyle style, {bool header = false}) => _clear(
      Semantics(
        header: header,
        child: ClauseLine(text, style: style.copyWith(color: colors.onHero)),
      ),
    );
    return ColoredBox(
      color: colors.hero,
      child: Stack(
        children: [
          Positioned.fill(
            child: HomeScene(
              clearance: _clearance,
              grass: widget.grass,
              growing: widget.growing,
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpace.gutter,
              MediaQuery.paddingOf(context).top +
                  (small ? AppSpace.s4 : AppSpace.s12),
              AppSpace.gutter,
              mascotSize + homeMascotFoot,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  spacing: AppSpace.s8,
                  children: [
                    Expanded(
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: _clear(_AppName(color: colors.onHero)),
                      ),
                    ),
                    _clear(ProfileButton(onPressed: onSettings, onHero: true)),
                  ],
                ),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      top: switch ((tight, small)) {
                        (true, _) => 0,
                        (false, true) => AppSize.smallScreenWordsTop,
                        (false, false) => AppSpace.s4,
                      },
                      bottom: small || tight ? 0 : AppSpace.s4,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      spacing: small || tight ? 0 : AppSpace.s4,
                      children: [
                        if (eyebrow != null)
                          switch (face!.onEyebrow) {
                            null => words(eyebrow, AppType.label),
                            // Raised further over a sentence, whose line box
                            // holds less of the gap under the button than a
                            // figure's, and on a short screen.
                            final open => _clear(
                              GoalChip(
                                label: eyebrow,
                                onPressed: open,
                                rise: figure
                                    ? (tight ? 0.5 : 0)
                                    : (tight ? 1 : 0.75),
                              ),
                            ),
                          },
                        if (title != null)
                          // A count and its unit are one line at every text
                          // size, drawn smaller where the sky is narrower.
                          figure
                              ? nudged(
                                  AppSpace.s4,
                                  _clear(
                                    Semantics(
                                      header: true,
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          title,
                                          style: AppType.heroFigure.copyWith(
                                            color: colors.onHero,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                )
                              : words(title, face!.titleStyle, header: true),
                        if (line != null)
                          nudged(lineUp, words(line, AppType.bodyStrong)),
                        if (exam != null)
                          nudged(lineUp, words(exam, AppType.body)),
                      ],
                    ),
                  ),
                ),
                if (assistant != null && assistant.ready > 0)
                  _SpeechBubble(
                    text: AppLocalizations.of(context)
                        .assistantReady(assistant.ready),
                    onTap: assistant.onOpen,
                  ),
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: homeMascotFoot,
            child: Center(
              child: assistant == null
                  ? mascot
                  : _AssistantEntry(
                      ready: assistant.ready,
                      onTap: assistant.onOpen,
                      child: mascot,
                    ),
            ),
          ),
          // Over the mascot, where the ready bubble stands, and never while
          // that shows.
          if (assistant != null && assistant.ready == 0 && face != null)
            Positioned(
              left: 0,
              right: 0,
              bottom: homeMascotFoot + mascotSize,
              child: Center(
                heightFactor: 1,
                child: _ChatInvite(
                  text:
                      face.invite ??
                      AppLocalizations.of(context).assistantInvite,
                  onTap: assistant.onOpen,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The mascot as 말랑이's way in: a button named "말랑이와 대화하기", with
/// what is ready after its name.
class _AssistantEntry extends StatelessWidget {
  const _AssistantEntry({
    required this.ready,
    required this.onTap,
    required this.child,
  });

  final int ready;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Semantics(
      button: true,
      label: ready > 0
          ? '${l10n.assistantOpen}, ${l10n.assistantReady(ready)}'
          : l10n.assistantOpen,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: child,
      ),
    );
  }
}

/// How long after 홈 shows its chat bubble comes, how long it stays and how
/// long it takes to fade.
const _inviteDelay = Duration(milliseconds: 1500);
const _inviteStay = Duration(seconds: 6);
const _inviteFade = Duration(milliseconds: 300);

/// 홈's chat bubble: [text] over the mascot, once per local day
/// ([ChatInvite]), a moment after 홈 is first visible with its route on top
/// that day, faded after a few seconds; a tap opens the chat. Under reduce
/// motion it appears and goes without a fade. It waits while another tab is
/// selected or a screen is open over 홈.
class _ChatInvite extends ConsumerStatefulWidget {
  const _ChatInvite({required this.text, required this.onTap});

  final String text;
  final VoidCallback onTap;

  @override
  ConsumerState<_ChatInvite> createState() => _ChatInviteState();
}

enum _InvitePhase { waiting, shown, fading, gone }

class _ChatInviteState extends ConsumerState<_ChatInvite> {
  var _phase = _InvitePhase.waiting;
  var _opaque = false;
  Timer? _timer;

  bool get _still => MediaQuery.disableAnimationsOf(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_phase != _InvitePhase.waiting) return;
    final visible =
        Visibility.of(context) && (ModalRoute.isCurrentOf(context) ?? true);
    if (!visible) {
      _timer?.cancel();
      _timer = null;
    } else if (_timer == null && ref.read(assistantInviteProvider).due()) {
      _timer = Timer(_inviteDelay, _show);
    }
  }

  void _show() {
    if (!mounted) return;
    ref.read(assistantInviteProvider).spend();
    setState(() {
      _phase = _InvitePhase.shown;
      _opaque = _still;
    });
    if (!_opaque) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _phase == _InvitePhase.shown) {
          setState(() => _opaque = true);
        }
      });
    }
    _timer = Timer(_inviteStay, _fade);
  }

  void _fade() {
    if (!mounted) return;
    if (_still) {
      setState(() => _phase = _InvitePhase.gone);
      return;
    }
    setState(() {
      _phase = _InvitePhase.fading;
      _opaque = false;
    });
    _timer = Timer(_inviteFade, () {
      if (mounted) setState(() => _phase = _InvitePhase.gone);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => switch (_phase) {
    _InvitePhase.waiting || _InvitePhase.gone => const SizedBox.shrink(),
    _ => IgnorePointer(
      ignoring: _phase == _InvitePhase.fading,
      child: AnimatedOpacity(
        opacity: _opaque ? 1 : 0,
        duration: _still ? Duration.zero : _inviteFade,
        child: _SpeechBubble(text: widget.text, onTap: widget.onTap),
      ),
    ),
  };
}

/// A speech bubble over the mascot's head, which opens the chat as the
/// mascot does; its words are read with the mascot's name. It says "카드 n장
/// 만들어 뒀어요" while 말랑이 has cards ready, and else [_ChatInvite]'s line.
class _SpeechBubble extends StatelessWidget {
  const _SpeechBubble({required this.text, required this.onTap});

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return ExcludeSemantics(
      child: GestureDetector(
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(AppRadius.row),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.s16,
                  vertical: AppSpace.s8,
                ),
                child: Text(
                  keepWords(text),
                  textAlign: TextAlign.center,
                  style: AppType.label.copyWith(color: colors.ink),
                ),
              ),
            ),
            CustomPaint(
              size: const Size(AppSpace.s16, AppSpace.s8),
              painter: _BubbleTail(colors.surface),
            ),
          ],
        ),
      ),
    );
  }
}

/// The small triangle under a speech bubble, pointing down at its speaker.
class _BubbleTail extends CustomPainter {
  const _BubbleTail(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close(),
    Paint()..color = color,
  );

  @override
  bool shouldRepaint(_BubbleTail oldDelegate) => oldDelegate.color != color;
}

/// Why today's count cannot be read, in the streak's place.
class _ProblemRow extends StatelessWidget {
  const _ProblemRow({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppRadius.row),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.s16),
        child: Row(
          spacing: AppSpace.s12,
          children: [
            AppIcon(AppGlyph.alert, color: colors.ink2),
            Expanded(
              child: Text(
                message,
                style: AppType.body.copyWith(color: colors.ink),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
