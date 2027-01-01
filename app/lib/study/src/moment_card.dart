import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design/app_button.dart';
import '../../design/mascot.dart';
import '../../design/theme.dart';
import '../../design/word_break.dart';
import '../../l10n/app_localizations.dart';
import 'study_style.dart';

/// What a session says in the next card's place, above its buttons (ADR 0366).
///
/// [onGoOn] is "이어서 학습하기", with [onDone] as the quiet "오늘은 여기까지"
/// under it; without [onGoOn], [onDone] is the one "완료". With [mascot], the
/// day's goal or every card seen, the mascot looks out from behind the card,
/// which shakes the device once as it comes.
///
/// The card rises into its place, and the mascot after it; under reduce motion
/// both are there at once. Its buttons take a press all the way.
class MomentCard extends StatefulWidget {
  const MomentCard({
    super.key,
    required this.title,
    required this.line,
    required this.onDone,
    this.onGoOn,
    this.mascot = false,
  });

  final String title;

  /// The words under the title, null while they are read.
  final String? line;

  final VoidCallback onDone;
  final VoidCallback? onGoOn;
  final bool mascot;

  @override
  State<MomentCard> createState() => _MomentCardState();
}

class _MomentCardState extends State<MomentCard>
    with SingleTickerProviderStateMixin {
  late final _rise = AnimationController(
    vsync: this,
    duration: StudyStyle.momentDuration,
  );

  @override
  void initState() {
    super.initState();
    if (widget.mascot) HapticFeedback.mediumImpact();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _rise.value = 1;
    } else if (_rise.isDismissed) {
      _rise.forward();
    }
  }

  @override
  void dispose() {
    _rise.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final l10n = AppLocalizations.of(context);
    final size = MediaQuery.sizeOf(context);
    final small = size.height < StudyStyle.momentSmallScreen;
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final (mascot, above, room) = switch ((small, large)) {
      (true, _) => StudyStyle.momentMascotSmall,
      (_, true) => StudyStyle.momentMascotLarge,
      _ => StudyStyle.momentMascot,
    };
    final goOn = widget.onGoOn;
    // On a small screen the mascot's card keeps room around its words where
    // its title is written on two lines, or the text is large. The text size
    // does not raise the title there, which is drawn to the card's width: so
    // the height the card asks for is the one its title takes.
    final twoLines = widget.title.contains('\n');
    final tight = small && widget.mascot && (twoLines || large);
    final titleScaler = !tight
        ? null
        : twoLines
        ? TextScaler.linear(
            large
                ? StudyStyle.momentTwoLineScaleLarge
                : StudyStyle.momentTwoLineScale,
          )
        : TextScaler.noScaling;
    final card = DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(StudyStyle.cardRadius),
        boxShadow: AppShadow.edge(colors.edge, AppSize.edgeCard),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Center(
                // Scrolls where a large text size leaves too little room.
                child: SingleChildScrollView(
                  padding: tight
                      ? const EdgeInsets.symmetric(
                          vertical: StudyStyle.momentTightRoom,
                        )
                      : null,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    spacing: AppSpace.s8,
                    children: [
                      Semantics(
                        header: true,
                        liveRegion: true,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            widget.title,
                            // The lines the title is written in, and no more,
                            // in the height the card asks for.
                            softWrap: false,
                            textAlign: TextAlign.center,
                            semanticsLabel: widget.title.replaceAll('\n', ' '),
                            textScaler: titleScaler,
                            style:
                                (widget.mascot
                                        ? AppType.heroTitle
                                        : AppType.title)
                                    .copyWith(color: colors.ink),
                          ),
                        ),
                      ),
                      Text(
                        keepWords(widget.line ?? ''),
                        semanticsLabel: widget.line,
                        textAlign: TextAlign.center,
                        style: AppType.lead.copyWith(color: colors.ink2),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            AppButton(
              label: goOn == null ? l10n.studyDone : l10n.studyKeepGoing,
              size: AppButtonSize.cta,
              onPressed: goOn ?? widget.onDone,
            ),
            if (goOn == null)
              const SizedBox(height: AppSpace.s20)
            else
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
                child: AppButton(
                  label: l10n.studyStopToday,
                  variant: AppButtonVariant.aside,
                  onPressed: widget.onDone,
                ),
              ),
          ],
        ),
      ),
    );
    final rise = _rise.drive(CurveTween(curve: StudyStyle.momentCardRise));
    final peek = _rise.drive(CurveTween(curve: StudyStyle.momentMascotRise));
    return Stack(
      clipBehavior: Clip.none,
      fit: StackFit.expand,
      children: [
        if (widget.mascot)
          Positioned(
            top: room + above,
            left: 0,
            right: 0,
            child: AnimatedBuilder(
              animation: peek,
              builder: (context, child) => Transform.translate(
                offset: Offset(0, StudyStyle.momentPeek * (1 - peek.value)),
                child: Opacity(
                  opacity: _rise.value < StudyStyle.momentPeekStart ? 0 : 1,
                  child: child,
                ),
              ),
              child: Center(
                child: Mascot(expression: MascotExpression.happy, size: mascot),
              ),
            ),
          ),
        Padding(
          padding: EdgeInsets.only(
            top: widget.mascot ? room : 0,
            bottom: widget.mascot ? AppSpace.s8 : 0,
          ),
          child: SlideTransition(
            position: rise.drive(
              Tween(begin: const Offset(0, 1.25), end: Offset.zero),
            ),
            child: card,
          ),
        ),
      ],
    );
  }
}
