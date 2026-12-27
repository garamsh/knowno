import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../design/app_button.dart';
import '../../design/app_icon.dart';
import '../../design/app_menu.dart';
import '../../design/raised_icon_button.dart';
import '../../design/theme.dart';

/// A ⋯ menu named [tooltip] for a screen reader, holding [items].
typedef HeaderMenu = ({String tooltip, List<Widget> items});

/// The actions at the right of a list screen's title, the 노트 tab's and a
/// deck screen's: the screen's own action, named [label], and, with a
/// [menu], its ⋯ holding the screen's other actions. The action is [icon]
/// alone, or without one "+" and [label] in the tonal fill. With no [label]
/// there is no own action, and the ⋯ stands alone.
class ListHeaderActions extends StatelessWidget {
  const ListHeaderActions({
    super.key,
    this.label,
    this.icon,
    this.onPressed,
    this.menu,
  });

  final String? label;
  final AppGlyph? icon;
  final VoidCallback? onPressed;
  final HeaderMenu? menu;

  @override
  Widget build(BuildContext context) {
    final menu = this.menu;
    final label = this.label;
    final icon = this.icon;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpace.s12,
      children: [
        if (label != null && icon != null)
          RaisedIconButton(tooltip: label, icon: icon, onPressed: onPressed)
        else if (label != null)
          AppButton(
            label: label,
            icon: LucideIcons.plus,
            variant: AppButtonVariant.tonal,
            size: AppButtonSize.header,
            onPressed: onPressed,
          ),
        if (menu != null)
          AppMenu(
            items: menu.items,
            builder: (context, controller, _) => RaisedIconButton(
              tooltip: menu.tooltip,
              icon: AppGlyph.more,
              onPressed: () =>
                  controller.isOpen ? controller.close() : controller.open(),
            ),
          ),
      ],
    );
  }
}
