import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'theme.dart';
import 'word_break.dart';

/// The frame of a screen the user lands on (`docs/architecture/design/
/// frames.md` §Screen skeleton): the [ScreenHeader] of the [title] and the
/// screen's [actions], the [search] under it, the [body] slivers, and the
/// [bottom] where the screen has a primary. Every slot sits between
/// [AppSpace.gutter]s.
///
/// A [topLevel] screen, a tab's first, has no way back, and its header scrolls
/// with the content. Any other screen's header has the back arrow and stays.
/// The two are otherwise one, so the title, the buttons and the search stand
/// at one height on both.
class ScreenSkeleton extends StatelessWidget {
  const ScreenSkeleton({
    super.key,
    required this.title,
    required this.body,
    this.topLevel = false,
    this.userTitle = false,
    this.actions,
    this.search,
    this.bottom,
  });

  /// The screen's name, a header to a screen reader.
  final String title;

  /// Whether [title] is a name the user wrote: drawn in `deckName`, at most
  /// two lines, and kept whole at its words. Otherwise `deckTitle`.
  final bool userTitle;

  /// Whether this is a tab's first screen.
  final bool topLevel;

  /// At the title's end: the screen's own action and its ⋯.
  final Widget? actions;

  /// Under the title, `AppSize.search` high.
  final Widget? search;

  /// The content, as slivers, `AppSpace.s16` under what is above it.
  final List<Widget> body;

  /// The screen's primary, in `BottomActions`.
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    final search = this.search;
    final header = ScreenHeader(
      title: title,
      userTitle: userTitle,
      leading: topLevel ? null : const BackButton(),
      actions: actions,
    );
    final scroll = CustomScrollView(
      slivers: [
        if (topLevel) SliverToBoxAdapter(child: header),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.gutter,
            0,
            AppSpace.gutter,
            AppSpace.s24,
          ),
          sliver: SliverMainAxisGroup(
            slivers: [
              if (search != null)
                SliverPadding(
                  padding: const EdgeInsets.only(top: AppSpace.s12),
                  sliver: SliverToBoxAdapter(child: search),
                ),
              SliverPadding(
                padding: EdgeInsets.only(
                  top: search == null ? AppSpace.s12 : AppSpace.s16,
                ),
                sliver: SliverMainAxisGroup(slivers: body),
              ),
            ],
          ),
        ),
      ],
    );
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: topLevel
            ? scroll
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  header,
                  Expanded(child: scroll),
                ],
              ),
      ),
      bottomNavigationBar: bottom,
    );
  }
}

/// A screen's top row: the [leading] way back, the [title] and the [actions]
/// at the end. A title of two lines grows downwards: the [leading] and the
/// [actions] stay level with its first.
class ScreenHeader extends StatelessWidget {
  const ScreenHeader({
    super.key,
    required this.title,
    this.userTitle = false,
    this.leading,
    this.actions,
  });

  final String title;
  final bool userTitle;
  final Widget? leading;
  final Widget? actions;

  /// The most the title grows with the text size: past it a word no longer
  /// fits between the way back and the buttons, and would break inside.
  static const _maxTitleScale = 2.0;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context)
        .clamp(maxScaleFactor: _maxTitleScale);
    // Both title styles stand on one line height.
    final line =
        scaler.scale(AppType.deckTitle.fontSize!) * AppType.deckTitle.height!;
    const button = AppSize.headerButton;
    final buttons = EdgeInsets.only(top: math.max(0, (line - button) / 2));
    final leading = this.leading;
    final actions = this.actions;
    return Padding(
      // The arrow's own room around it brings it to the gutter. With one row
      // of buttons the whole is as high as a top bar.
      padding: EdgeInsetsDirectional.fromSTEB(
        leading == null ? AppSpace.gutter : AppSpace.gutter - AppSpace.s12,
        AppSpace.s4,
        AppSpace.gutter,
        AppSpace.s4,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: button),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (leading != null) Padding(padding: buttons, child: leading),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(top: math.max(0, (button - line) / 2)),
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: _maxTitleScale,
                  child: ScreenTitle(title, userTitle: userTitle),
                ),
              ),
            ),
            if (actions != null) ...[
              const SizedBox(width: AppSpace.s8),
              Padding(padding: buttons, child: actions),
            ],
          ],
        ),
      ),
    );
  }
}

/// A screen's [title], a header to a screen reader. [ScreenHeader] draws it
/// beside the ✕ or ‹; a screen with no header row puts it first on the gutter
/// of its body. A [userTitle], a name the user wrote, is in `deckName`, at
/// most two lines, and read whole.
class ScreenTitle extends StatelessWidget {
  const ScreenTitle(this.title, {super.key, this.userTitle = false});

  final String title;
  final bool userTitle;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      userTitle ? keepWords(title) : title,
      semanticsLabel: userTitle ? title : null,
      maxLines: userTitle ? 2 : null,
      overflow: userTitle ? TextOverflow.ellipsis : null,
      style: (userTitle ? AppType.deckName : AppType.deckTitle).copyWith(
        color: AppColors.of(context).ink,
      ),
    ),
  );
}
