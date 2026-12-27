import 'package:flutter/material.dart';

import 'theme.dart';
import 'word_break.dart';

/// A pull-down menu of [items], opened from the anchor [builder] draws and
/// hanging [AppSpace.s4] under it, its end on the anchor's end: from an
/// anchor on the screen's gutter, as a header's ⋯ is, the menu keeps
/// [AppSpace.gutter] from the screen's side as the screen's content does. An
/// item too long for that width wraps.
class AppMenu extends StatelessWidget {
  const AppMenu({
    super.key,
    required this.items,
    required this.builder,
    this.onClose,
  });

  final List<Widget> items;

  /// Called once the menu has closed.
  final VoidCallback? onClose;
  final MenuAnchorChildBuilder builder;

  @override
  Widget build(BuildContext context) {
    final direction = Directionality.of(context);
    // MenuAnchor hangs a menu from the anchor's start in its direction, and
    // past the screen's side it moves the menu only as far as the side, not
    // to the gutter. Laid out in the other direction, its start is the
    // anchor's end; the anchor and the items keep the screen's direction.
    return Directionality(
      textDirection: switch (direction) {
        TextDirection.ltr => TextDirection.rtl,
        TextDirection.rtl => TextDirection.ltr,
      },
      child: MenuAnchor(
        // Otherwise the panel is cut at its greatest width, not laid out in it.
        crossAxisUnconstrained: false,
        style: MenuStyle(
          maximumSize: WidgetStatePropertyAll(
            Size(
              MediaQuery.widthOf(context) - 2 * AppSpace.gutter,
              double.infinity,
            ),
          ),
        ),
        onClose: onClose,
        alignmentOffset: const Offset(0, AppSpace.s4),
        menuChildren: [
          for (final item in items)
            Directionality(textDirection: direction, child: item),
        ],
        builder: (context, controller, child) => Directionality(
          textDirection: direction,
          child: builder(context, controller, child),
        ),
      ),
    );
  }
}

/// What an item of an [AppMenu] says, in its own [color] where it has one,
/// breaking a line only between words.
class AppMenuLabel extends StatelessWidget {
  const AppMenuLabel(this.label, {super.key, this.color});

  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) => Text(
    keepWords(label),
    semanticsLabel: label,
    style: TextStyle(color: color),
  );
}
