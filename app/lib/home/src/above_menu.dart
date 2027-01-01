import 'package:flutter/widgets.dart';

/// The context whose navigator opens a screen or a sheet over the menu, from
/// anywhere inside 노트's own navigator, which keeps the menu under what it
/// shows.
BuildContext aboveMenu(BuildContext context) =>
    Navigator.of(context, rootNavigator: true).context;
