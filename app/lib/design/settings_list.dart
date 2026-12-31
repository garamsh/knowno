/// The pieces 설정 and the screens it opens are drawn in: the screen, its
/// groups and their rows, as a phone's own settings draw them (ADR 0369,
/// `docs/architecture/design/frames.md` §Settings).
library;

import 'package:flutter/material.dart';

import 'app_icon.dart';
import 'theme.dart';
import 'word_break.dart';

/// The most a title grows with the text size: it is large already, and the
/// rows under it take the whole size.
const _titleScale = 1.3;

/// A screen of 설정, in [settingsTheme] by the app's brightness. The first
/// ([large]) has its [title] under the back bar, at the start; a screen it
/// opens has it in the middle of the bar.
class SettingsPage extends StatelessWidget {
  const SettingsPage({
    super.key,
    required this.title,
    required this.children,
    this.large = false,
  });

  final String title;
  final List<Widget> children;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final theme = settingsTheme(Theme.of(context).brightness);
    final ink = theme.colorScheme.onSurface;
    Widget name(TextStyle style, {int? maxLines}) =>
        MediaQuery.withClampedTextScaling(
          maxScaleFactor: _titleScale,
          child: Semantics(
            header: true,
            child: Text(
              keepWords(title),
              semanticsLabel: title,
              maxLines: maxLines,
              style: style.copyWith(color: ink),
            ),
          ),
        );
    return Theme(
      data: theme,
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: AppSize.bar,
          centerTitle: true,
          title: large ? null : name(AppType.settingsBar, maxLines: 1),
        ),
        // Built whole, so that every row is there to a screen reader's swipe.
        body: SingleChildScrollView(
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.s24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (large)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpace.s20,
                        AppSpace.s4,
                        AppSpace.s20,
                        AppSpace.s16,
                      ),
                      child: name(AppType.settingsTitle),
                    )
                  else
                    const SizedBox(height: AppSpace.s12),
                  ...children,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A group of rows on one surface, split by hairlines, with its [header]
/// over it and its [note] under it.
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({
    super.key,
    required this.children,
    this.header,
    this.note,
    this.icons = false,
  });

  final List<Widget> children;
  final String? header;
  final String? note;

  /// Whether the rows lead with an icon, past which their hairlines start.
  final bool icons;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final header = this.header;
    final note = this.note;
    Widget quiet(String text) => Text(
      keepWords(text),
      semanticsLabel: text,
      style: AppType.settingsNote.copyWith(color: colors.muted),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.s16,
        0,
        AppSpace.s16,
        AppSpace.s20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (header != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.s16,
                0,
                AppSpace.s16,
                AppSpace.s8,
              ),
              child: Semantics(header: true, child: quiet(header)),
            ),
          Material(
            color: colors.surface,
            clipBehavior: Clip.antiAlias,
            borderRadius: BorderRadius.circular(AppRadius.settingsGroup),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (index, child) in children.indexed) ...[
                  if (index > 0)
                    Divider(
                      height: 1,
                      thickness: 1,
                      indent: icons
                          ? AppSpace.s16 + AppSize.settingsIcon + AppSpace.s16
                          : AppSpace.s16,
                      color: colors.hairline,
                    ),
                  child,
                ],
              ],
            ),
          ),
          if (note != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.s16,
                AppSpace.s12,
                AppSpace.s16,
                0,
              ),
              child: quiet(note),
            ),
        ],
      ),
    );
  }
}

/// A row of 설정, read as one node: an [icon], the [title] with the current
/// [value] at its end, a [subtitle] under them, and a [trailing] mark. The
/// value goes under the title where one line does not hold both.
class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.title,
    this.icon,
    this.value,
    this.subtitle,
    this.trailing,
    this.destructive = false,
    this.selected,
    this.onTap,
  });

  final String title;
  final AppGlyph? icon;
  final String? value;
  final String? subtitle;
  final Widget? trailing;

  /// Whether the row starts an action that deletes something.
  final bool destructive;

  /// Whether the row is the chosen one, or null where rows are not chosen.
  final bool? selected;

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final icon = this.icon;
    final value = this.value;
    final subtitle = this.subtitle;
    final trailing = this.trailing;
    final ink = destructive ? colors.dontKnowText : colors.ink;
    Widget text(String words, TextStyle style, Color color) => Text(
      keepWords(words),
      semanticsLabel: words,
      style: style.copyWith(color: color),
    );
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSize.settingsRow),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.s16,
          vertical: AppSpace.s12,
        ),
        child: Row(
          children: [
            if (icon != null) ...[
              AppIcon(icon, size: AppSize.settingsIcon, color: ink),
              const SizedBox(width: AppSpace.s16),
            ],
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: AppSpace.s12,
                    children: [
                      text(title, AppType.settingsRow, ink),
                      if (value != null)
                        text(value, AppType.settingsRow, colors.muted),
                    ],
                  ),
                  if (subtitle != null)
                    text(subtitle, AppType.settingsNote, colors.muted),
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: AppSpace.s12),
              trailing,
            ],
          ],
        ),
      ),
    );
    return MergeSemantics(
      child: Semantics(
        selected: selected,
        button: onTap != null,
        child: onTap == null ? row : InkWell(onTap: onTap, child: row),
      ),
    );
  }
}

/// The mark at the end of a row that opens something.
class SettingsChevron extends StatelessWidget {
  const SettingsChevron({super.key});

  @override
  Widget build(BuildContext context) => AppIcon(
    AppGlyph.chevronRight,
    size: AppSize.settingsChevron,
    color: AppColors.of(context).settingsChevron,
  );
}

/// The progress shown at the end of a row whose action is under way.
class SettingsProgress extends StatelessWidget {
  const SettingsProgress(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: AppSize.settingsIcon,
    child: CircularProgressIndicator(semanticsLabel: label),
  );
}
