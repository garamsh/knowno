import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_icon.dart';
import 'app_raised.dart';
import 'theme.dart';
import 'word_break.dart';

/// What a button does, which decides how prominent it is.
enum AppButtonVariant {
  /// The screen's or the sheet's one primary action: the primary fill on its
  /// edge.
  primary,

  /// The primary action of a screen on [AppColors.plain], and its other one:
  /// the primary fill, and a line around ink words, neither on an edge
  /// (ADR 0361).
  plainPrimary,
  plainOutline,

  /// An action on the hero surface, such as 홈's hero's "시작": the
  /// [AppColors.heroButton] fill on its edge.
  onHero,

  /// An action beside the primary one: the surface on its edge.
  secondary,

  /// A list screen's own action beside its title, which is not the screen's
  /// primary, or an action on the surface, where [secondary] does not show:
  /// the [AppColors.brandTint] fill under an [AppColors.accent] label on its
  /// [AppColors.edge].
  tonal,

  /// A quiet action on the ground with no edge, where the screen's one
  /// raised button is another: ink on the surface.
  flat,

  /// A small action inside a panel or over a list, with no edge: accent on the
  /// brand tint.
  flatTonal,

  /// An action beside the [flatTonal] ones and quieter: accent words alone, as
  /// wide as they are.
  accentText,

  /// A destructive action that is not yet the final step: red text.
  destructive,

  /// The final step of a destructive action: a red fill.
  destructiveFinal,

  /// A quiet action, such as one in a top bar: ink text.
  text,

  /// An action the screen offers in passing, quieter than the content around
  /// it, such as "안내 다시 보기" under study's card: [AppColors.muted] text
  /// in [AppType.offer], on one line, ellipsized, so its row keeps its
  /// height.
  faint,

  /// The quiet way out under a stop card's primary button, such as "오늘은
  /// 여기까지": [AppColors.ink2] words in [AppType.body] at w600, on one line,
  /// ellipsized.
  aside,

  /// A link to a document outside the app, such as the terms of service:
  /// underlined [AppType.caption] at w600 in [AppColors.ink2], inset
  /// [AppSpace.s4] at its sides so it sits in a line of text.
  link,

  /// A link at the end of a panel's heading or line, such as "공부하기" on
  /// 분석: an [AppColors.accent] label in [AppType.label] with a chevron
  /// after it, touched over a tap target.
  onward,
}

/// How tall a button is.
enum AppButtonSize {
  /// [AppSize.button], for buttons inside content.
  regular,

  /// [AppSize.cta], for the actions at the bottom of a screen or a sheet.
  cta,

  /// [AppSize.tapTarget], in [AppType.label], for the action beside a
  /// screen's title.
  header,

  /// [AppSize.tapTarget], in [AppType.note] at w600, for an action in a group
  /// of a page 설정 opens: a filled one has the group's
  /// [AppRadius.settingsGroup] corners.
  settings,
}

/// The app's button. A filled one sits on its edge and, pressed, moves down
/// onto it; any press dims under its label's colour, with no splash and no
/// haptic of its own. While [loading] it shows progress in place of its label
/// and cannot be pressed again.
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.size = AppButtonSize.regular,
    this.loading = false,
    this.loadingLabel,
    this.working = false,
    this.dense = false,
    this.glyph,
  });

  final String label;

  /// An icon before the label, in the label's colour on a filled button and on
  /// one that cannot be pressed.
  final AppGlyph? glyph;

  /// Null disables the button.
  final VoidCallback? onPressed;

  final AppButtonVariant variant;
  final AppButtonSize size;
  final bool loading;

  /// What the progress is read as while [loading]; the [label] when null.
  final String? loadingLabel;

  /// Whether what a [AppButtonVariant.flatTonal] button started is under way:
  /// it turns beside the label, and the button cannot be pressed again.
  final bool working;

  /// Whether a [AppButtonVariant.flatTonal] button's sides are drawn in, for a
  /// row that has no room for them.
  final bool dense;

  /// The height of a top bar holding a header or quiet button: the bar's
  /// own, or, at a text size whose label is taller, that label's line with a
  /// filled button's inset around it and the bar's around that, so the label
  /// is never cut.
  static double barHeight(BuildContext context) {
    final line =
        MediaQuery.textScalerOf(context).scale(AppType.label.fontSize!) *
        AppType.label.height!;
    return math.max(kToolbarHeight, line + 4 * AppSpace.s8);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final height = switch ((variant, size)) {
      (_, AppButtonSize.settings) => AppSize.tapTarget,
      (
        AppButtonVariant.flat ||
            AppButtonVariant.plainPrimary ||
            AppButtonVariant.plainOutline,
        _,
      ) =>
        AppSize.flatButton,
      (AppButtonVariant.flatTonal, _) => AppSize.tapTarget,
      (_, AppButtonSize.cta) => AppSize.cta,
      (_, AppButtonSize.header) => AppSize.tapTarget,
      (
        AppButtonVariant.text ||
            AppButtonVariant.accentText ||
            AppButtonVariant.faint ||
            AppButtonVariant.aside ||
            AppButtonVariant.link ||
            AppButtonVariant.onward ||
            AppButtonVariant.destructive,
        _,
      ) =>
        AppSize.tapTarget,
      (_, AppButtonSize.regular) => AppSize.button,
    };
    final minimumSize = Size(AppSize.tapTarget, height);
    // Even leading, as text outside a button has, so a label stands on one line
    // with the text and the icon beside it.
    final small = AppType.note.copyWith(
      fontWeight: FontWeight.w600,
      leadingDistribution: TextLeadingDistribution.even,
    );
    final (textStyle, padding) = switch ((variant, size)) {
      (_, AppButtonSize.header) => (
        AppType.label,
        const EdgeInsets.symmetric(horizontal: AppSpace.s16),
      ),
      (_, AppButtonSize.settings) => (
        small,
        const EdgeInsets.symmetric(horizontal: AppSpace.s16),
      ),
      (AppButtonVariant.flat, _) => (
        AppType.body.copyWith(fontWeight: FontWeight.w600),
        null,
      ),
      (AppButtonVariant.flatTonal, _) => (
        small,
        EdgeInsets.symmetric(
          horizontal:
              (dense ? AppSpace.s8 : AppSpace.s12) -
              (working ? AppSpace.s4 : 0),
        ),
      ),
      (AppButtonVariant.accentText, _) => (small, EdgeInsets.zero),
      (AppButtonVariant.faint, _) => (AppType.offer, null),
      (AppButtonVariant.aside, _) => (
        AppType.body.copyWith(fontWeight: FontWeight.w600),
        null,
      ),
      (AppButtonVariant.onward, _) => (AppType.label, EdgeInsets.zero),
      (AppButtonVariant.link, _) => (
        AppType.caption.copyWith(
          fontWeight: FontWeight.w600,
          decoration: TextDecoration.underline,
        ),
        const EdgeInsets.symmetric(horizontal: AppSpace.s4),
      ),
      _ => (null, null),
    };
    final pressed = loading || working ? null : onPressed;
    final (fill, onFill) = switch (variant) {
      AppButtonVariant.primary ||
      AppButtonVariant.plainPrimary => (colors.primary, colors.onPrimary),
      AppButtonVariant.onHero => (colors.heroButton, colors.onHeroButton),
      AppButtonVariant.tonal ||
      AppButtonVariant.flatTonal => (colors.brandTint, colors.accent),
      AppButtonVariant.destructiveFinal => (
        colors.dontKnowText,
        colors.onDontKnowText,
      ),
      AppButtonVariant.secondary ||
      AppButtonVariant.flat ||
      AppButtonVariant.plainOutline ||
      AppButtonVariant.text => (colors.surface, colors.ink),
      AppButtonVariant.accentText => (colors.surface, colors.accent),
      AppButtonVariant.destructive => (colors.surface, colors.dontKnowText),
      AppButtonVariant.faint => (colors.surface, colors.muted),
      AppButtonVariant.aside ||
      AppButtonVariant.link => (colors.surface, colors.ink2),
      AppButtonVariant.onward => (colors.surface, colors.accent),
    };
    // An accent button that cannot be pressed keeps its colours, faint unless
    // what it started is under way. So does a link's label, and a plain
    // primary button only while what it started is.
    final waiting = switch (variant) {
      AppButtonVariant.flatTonal || AppButtonVariant.accentText =>
        working
            ? (fill, onFill)
            : (
                fill.withValues(alpha: AppFade.held),
                onFill.withValues(alpha: AppFade.heldLabel),
              ),
      AppButtonVariant.plainPrimary when loading => (fill, onFill),
      AppButtonVariant.link => (
        fill,
        onFill.withValues(alpha: AppFade.heldLabel),
      ),
      _ => null,
    };
    final quiet = switch (variant) {
      AppButtonVariant.text ||
      AppButtonVariant.accentText ||
      AppButtonVariant.faint ||
      AppButtonVariant.aside ||
      AppButtonVariant.link ||
      AppButtonVariant.onward ||
      AppButtonVariant.destructive => true,
      _ => false,
    };
    final filled = switch (variant) {
      AppButtonVariant.primary ||
      AppButtonVariant.plainPrimary ||
      AppButtonVariant.onHero ||
      AppButtonVariant.destructiveFinal => true,
      _ => false,
    };
    final mark = working
        ? ExcludeSemantics(
            child: SizedBox.square(
              dimension: AppSize.checkIcon,
              child: CircularProgressIndicator(strokeWidth: 2, color: onFill),
            ),
          )
        : switch (glyph) {
            null => null,
            final glyph => Builder(
              builder: (context) => AppIcon(
                glyph,
                size: AppSize.smallIcon,
                color: pressed == null || filled
                    ? IconTheme.of(context).color
                    : null,
              ),
            ),
          };
    // A faint or aside button's row keeps one tap target's height.
    final oneLine =
        variant == AppButtonVariant.faint || variant == AppButtonVariant.aside;
    final text = Text(
      keepWords(label),
      semanticsLabel: label,
      textAlign: TextAlign.center,
      maxLines: oneLine ? 1 : null,
      overflow: oneLine ? TextOverflow.ellipsis : null,
    );
    final child = loading
        ? SizedBox.square(
            dimension: AppSpace.s20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: onFill,
              semanticsLabel: loadingLabel ?? label,
            ),
          )
        // Inset from a filled or outlined button's top and bottom, which
        // Material pads at the sides alone, so a label a large text size
        // makes taller than the button grows it and is never cut.
        : Padding(
            padding: EdgeInsets.symmetric(vertical: quiet ? 0 : AppSpace.s8),
            child: switch (mark) {
              null when variant == AppButtonVariant.onward => Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(child: text),
                  AppIcon(AppGlyph.chevronRight, size: 16, color: onFill),
                ],
              ),
              null => text,
              final mark => Row(
                mainAxisSize: MainAxisSize.min,
                spacing: working ? AppSpace.s4 : AppSpace.s8,
                children: [
                  mark,
                  Flexible(child: text),
                ],
              ),
            },
          );
    final edge = switch (variant) {
      _ when pressed == null => null,
      AppButtonVariant.primary => colors.primaryEdge,
      AppButtonVariant.onHero => colors.onHeroEdge,
      AppButtonVariant.destructiveFinal => colors.dontKnowEdge,
      AppButtonVariant.secondary || AppButtonVariant.tonal => colors.edge,
      _ => null,
    };
    final edgeHeight = switch (variant) {
      AppButtonVariant.secondary || AppButtonVariant.tonal => AppSize.edgeCard,
      _ => AppSize.edgeButton,
    };
    return AppRaised(
      edge: edge,
      height: edgeHeight,
      radius: AppRadius.button,
      builder: (context, states) => switch (variant) {
        AppButtonVariant.primary ||
        AppButtonVariant.plainPrimary ||
        AppButtonVariant.onHero ||
        AppButtonVariant.tonal ||
        AppButtonVariant.flat ||
        AppButtonVariant.flatTonal ||
        AppButtonVariant.destructiveFinal => FilledButton(
          statesController: states,
          style: FilledButton.styleFrom(
            minimumSize: minimumSize,
            textStyle: textStyle,
            padding: padding,
            shape: switch ((variant, size)) {
              (_, AppButtonSize.settings) => RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.settingsGroup),
              ),
              (AppButtonVariant.flatTonal, _) => RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.chip),
              ),
              _ => null,
            },
            backgroundColor: fill,
            foregroundColor: onFill,
            disabledBackgroundColor: waiting?.$1 ?? colors.brandTint,
            disabledForegroundColor: waiting?.$2 ?? colors.muted,
          ),
          onPressed: pressed,
          child: child,
        ),
        AppButtonVariant.secondary ||
        AppButtonVariant.plainOutline => OutlinedButton(
          statesController: states,
          style: OutlinedButton.styleFrom(
            minimumSize: minimumSize,
            textStyle: textStyle,
            padding: padding,
            side: variant == AppButtonVariant.plainOutline
                ? BorderSide(color: colors.outline, width: AppSize.planLine)
                : null,
          ),
          onPressed: pressed,
          child: child,
        ),
        AppButtonVariant.destructive ||
        AppButtonVariant.text ||
        AppButtonVariant.accentText ||
        AppButtonVariant.faint ||
        AppButtonVariant.aside ||
        AppButtonVariant.link ||
        AppButtonVariant.onward => TextButton(
          style: TextButton.styleFrom(
            minimumSize: minimumSize,
            textStyle: textStyle,
            padding: padding,
            foregroundColor: onFill,
            disabledForegroundColor: waiting?.$2,
          ),
          onPressed: pressed,
          child: child,
        ),
      },
    );
  }
}
