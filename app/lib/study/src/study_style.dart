import 'package:flutter/material.dart';

import '../../design/theme.dart';

/// The sizes and timings of the study screen, in one place; its colours are
/// the app theme's [AppColors].
abstract final class StudyStyle {
  /// Space between the current card and the screen's left and right edges.
  static const cardMargin = AppSpace.gutter;
  static const cardRadius = AppRadius.card;
  static const previousRadius = AppRadius.previous;
  static const cardPadding = AppSpace.s16;

  /// Space above the previous card.
  static const topGap = AppSpace.s12;

  /// Space between the previous card and the current card.
  static const cardGap = AppSpace.s20;

  /// The space kept below the guide's row, whose 20 high label then ends 20
  /// above the screen's safe area.
  static const currentBottomGap = 6.0;

  /// The current card's own height in what [StudyScreen]'s layout asks of it,
  /// which it keeps as the previous card gives up height to what is under it.
  static const currentMinHeight = 96.0;

  /// Space between the current card and the guide's row under it, over what
  /// shows of the next card.
  static const guideGap = 42.0;

  /// Space between the current card and the coach in the guide's row's place.
  static const coachGap = AppSpace.s24;

  /// The heights of the previous and the current card where the screen is as
  /// tall as the design's, and so their shares of any other height.
  static const previousHeight = 250.0;
  static const currentHeight = 270.0;

  /// How much narrower than the current card the next one shows behind it, on
  /// each side, and how far it sticks out under it.
  static const nextInset = 18.0;
  static const nextDrop = 13.0;

  /// The guide's row under the current card, with the space above it: its
  /// one button's tap target is padded to Material's least interactive size.
  static const guideRow = guideGap + kMinInteractiveDimension;

  /// A previous card's line around it, in its grade's colour (ADR 0151).
  static const previousLine = 2.5;

  /// The mark of a previous card's grade at its top right corner: its side,
  /// its place and its line's width (ADR 0339).
  static const mark = 18.0;
  static const markTop = 21.0;
  static const markRight = 22.0;
  static const markLine = 3.2;

  /// Space at the sides of a previous card's text, clear of its mark.
  static const markedPadding = 44.0;

  /// Space between a previous card's front and back.
  static const previousGap = AppSpace.s4;

  /// A previous card's front, over its back: user text, so Pretendard.
  static const previousFront = AppType.previousFront;
  static const previousBack = AppType.previousBack;

  /// The largest size the current card's front starts at, by how long it
  /// reads (`faceLength`): the first step whose length it is within, else
  /// [AppType.cardBody]. From there it steps down until it fits (#635).
  static const frontSteps = [
    (length: 12, style: AppType.front),
    (length: 40, style: AppType.deckName),
    (length: 100, style: AppType.back),
  ];

  /// The size the current card's front of [length] characters starts at.
  static TextStyle frontStart(int length) =>
      frontSteps.where((step) => length <= step.length).firstOrNull?.style ??
      AppType.cardBody;

  /// The size the previous card's front of [length] characters starts at
  /// over its back: the current card's, never above [previousFront] (#635).
  static TextStyle previousFrontStart(int length) {
    final start = frontStart(length);
    return start.fontSize! > AppType.back.fontSize! ? previousFront : start;
  }

  static const topBarHeight = 64.0;
  static const progressHeight = 12.0;

  /// The top bar's space before the close button's 24 icon and after the
  /// count, and between its parts.
  static const topBarLeft = 18.0;
  static const topBarRight = AppSpace.s20;
  static const topBarGap = 14.0;
  static const closeIcon = 24.0;

  /// The width of the empty previous card's place's dashed outline.
  static const placeholderOutline = 1.5;

  /// The length of each dash of that outline, and of each gap.
  static const placeholderDash = 6.0;

  /// The drag after which the answer chip and tint appear.
  static const dragFeedbackDistance = 40.0;

  /// The drag past which a release commits the answer.
  static const commitDistance = 100.0;

  /// The release speed, in logical pixels per second, that commits an answer
  /// in its direction whatever the distance.
  static const commitVelocity = 700.0;

  /// The card's tilt, in radians, per logical pixel of drag.
  static const tiltPerPixel = 0.0006;

  /// How far a previous card follows a drag toward the answer it already has.
  static const sameAnswerResistance = 0.25;

  static const flyDuration = Duration(milliseconds: 200);
  static const settleDuration = Duration(milliseconds: 300);
  static const springBackDuration = Duration(milliseconds: 250);

  /// The cross-fade that replaces every motion under reduce motion.
  static const fadeDuration = Duration(milliseconds: 150);

  /// How far below its place, and how much smaller, the next card starts.
  static const emergeOffset = 40.0;
  static const emergeScale = 0.92;

  /// The tint over a dragged card at full drag.
  static const tintOpacity = 0.12;

  /// How far the coach drags the current card to show an answer.
  static const coachCurrentPeek = 96.0;

  /// How far the coach drags the sample previous card to show a change: far
  /// enough that the change's name shows whole behind it.
  static const coachPreviousPeek = 140.0;

  /// How far the coach's touch sits in from the card's side it pushes from.
  static const coachTouchInset = 70.0;

  /// How far above the sample previous card's bottom the coach's touch sits,
  /// below its sides.
  static const coachTouchLift = 32.0;

  /// How far below the current card's centre the coach's touch rests.
  static const coachTouchDrop = 56.0;

  /// The opacity of what is above the current card while the coach shows its
  /// answers.
  static const coachDim = 0.45;

  /// The coach's touch: a ring this wide, its line, its centre dot, the edge
  /// under it, and its dashed trail's thickness, dashes and gaps.
  static const coachTouch = 40.0;
  static const coachTouchLine = 4.0;
  static const coachTouchDot = 12.0;
  static const coachTouchEdge = 4.0;
  static const coachTrail = 6.0;
  static const coachTrailDash = 10.0;
  static const coachTrailGap = 8.0;

  /// The coach's hand, this wide; its drawing is `CoachHandDrawing`'s.
  static const coachHand = 44.0;

  /// The mascot that presents the coach, beside its bubble.
  static const coachMascot = 56.0;

  /// Half the bubble's tail toward the mascot, and the gap between them.
  static const coachTail = 9.0;

  /// How far below its place the coach's mascot and bubble rise in from.
  static const coachRise = 16.0;

  /// Where in its cycle the coach holds under reduce motion: the card out.
  static const coachStill = 0.54;

  /// The card of a session's moment rising into the next card's place, and the
  /// mascot after it: the whole time, and each one's part of it.
  static const momentDuration = Duration(milliseconds: 820);
  static const momentCardRise = Interval(
    60 / 820,
    520 / 820,
    curve: Cubic(0.2, 0.85, 0.25, 1),
  );
  static const momentMascotRise = Interval(
    momentPeekStart,
    1,
    curve: Cubic(0.25, 1.2, 0.45, 1),
  );
  static const momentPeekStart = 400 / 820;

  /// How far below its place the mascot starts to rise.
  static const momentPeek = 92.0;

  /// The screen height under which the moment takes its small sizes.
  static const momentSmallScreen = 700.0;

  /// What a title written on two lines is drawn at, of its style's size, where
  /// the screen is small, and where its text is large too: either keeps the
  /// longer line within the card of the narrowest screen.
  static const momentTwoLineScale = 0.8;
  static const momentTwoLineScaleLarge = 0.7;

  /// The room kept above a title and under the words below it, on a small
  /// screen where the title is on two lines or the text is large.
  static const momentTightRoom = AppSpace.s20;

  /// The mascot's size, its top from the card's, and the room above the card,
  /// for the screen, a small one and a large text size.
  static const momentMascot = (148.0, -86.0, 72.0);
  static const momentMascotSmall = (112.0, -65.0, 50.0);
  static const momentMascotLarge = (120.0, -70.0, 56.0);

  /// The edge of a card that is pressed or swiped.
  static List<BoxShadow> currentShadow(AppColors colors) =>
      AppShadow.edge(colors.edge, AppSize.edgeRow);

  /// The heights of the two cards in a body [body] high under the top bar:
  /// what the gaps and the guide's row leave, shared as [previousHeight] to
  /// [currentHeight].
  static ({double previous, double current}) cardHeights(double body) {
    final left = body - topGap - cardGap - guideRow - currentBottomGap;
    if (left <= 0) return (previous: 0, current: 0);
    final previous = left * previousHeight / (previousHeight + currentHeight);
    return (previous: previous, current: left - previous);
  }
}
