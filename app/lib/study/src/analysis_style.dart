import 'package:flutter/material.dart';

import '../../design/theme.dart';

/// The sizes of the 분석 screen's panels and charts, and the shades they take
/// from the app theme's [AppColors] (ADR 0319).
abstract final class AnalysisStyle {
  /// A panel: its corner, the space inside it and between two.
  static const panelRadius = 26.0;
  static const panelPadding = AppSpace.s20;
  static const panelGap = 14.0;

  /// A panel's title, the lines beside it and a streak or week figure, in
  /// the app's sizes below the titles.
  static const title = AppType.bodyStrong;
  static const small = AppType.caption;
  static const line = AppType.secondary;
  static const number = AppType.bodyStrong;

  /// How many cards are remembered now.
  static const remembered = AppType.figure;

  /// A panel's heading, as tall as its link's touch target, and the room that
  /// leaves over and under a one-line title.
  static const headingHeight = kMinInteractiveDimension;
  static const titleRoom = (headingHeight - 24) / 2;

  static const titleIcon = 24.0;
  static const titleIconGap = 9.0;
  static const mascot = 92.0;

  /// How far below the suggestion's panel its mascot is cut off.
  static const mascotCut = 9.0;

  /// The suggestion's least height.
  static const suggestionMin = 96.0;

  /// A stuck note's cover, and its bar's height.
  static const cover = 44.0;
  static const bar = 10.0;

  /// A missed card's row: the front's width, the row's least height and the
  /// lines that part it.
  static const frontWidth = 120.0;
  static const rowMin = 50.0;
  static const rule = 1.5;

  /// The text scale past which a missed card's columns stack.
  static const stackedScale = 1.5;

  /// The remembered bar's height, the gap between its pieces and the corners
  /// of its ends and of the pieces within it.
  static const rememberedBar = 14.0;
  static const pieceGap = 2.0;
  static const barEnd = 7.0;
  static const barInner = 3.0;

  /// The days ahead: the tallest bar, the gap between two and their corners.
  static const upcomingHeight = 82.0;
  static const upcomingGap = AppSpace.s8;
  static const upcomingTop = 9.0;
  static const upcomingBottom = 5.0;

  /// The study days: a cell's gap and corner, the first week's, today's ring,
  /// the space inside it, and a legend swatch.
  static const cellGap = AppSpace.s4;
  static const cellRadius = 7.0;
  static const weekGap = AppSpace.s8;
  static const todayRing = 2.0;
  static const swatch = 12.0;

  /// The least width of a week's column, its gap included.
  static const weekColumn = 24.0;

  /// A heatmap cell at each level, from a day without a card to the busiest
  /// third (ADR 0151).
  static List<Color> heat(AppColors colors) => [
    colors.heat0,
    colors.heat1,
    colors.heat2,
    colors.heat3,
  ];
}
