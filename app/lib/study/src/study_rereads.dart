import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../deck/deck.dart' show DeckId, DeckSelection;
import 'providers.dart';
import 'queue.dart' show studyDayEnd, studyDayStart;
import 'study_changes.dart';

/// Has a widget that shows a read over [decks] read it again when [decks]
/// changes, whenever the route that shows it comes back on top and, while it
/// is on top, once the cards, their states or the reviews have stopped
/// changing ([StudyChanges]) and once another study day has started, whether the
/// app was open then or comes back after it.
///
/// The widget's state starts its first read as it builds and [read]s again by
/// replacing the future it shows.
mixin StudyRereads<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  /// The selection the widget reads.
  DeckSelection get decks;

  /// Starts the read again, keeping its future for the build.
  void read();

  late final _changes = StudyChanges(ref.read(studyRepositoryProvider), () {
    if (_onTop) _readAgain();
  });
  late final AppLifecycleListener _lifecycle;

  /// When the study day the clock was last seen in ends, and the timer to it.
  late DateTime _dayEnd;
  Timer? _dayTimer;
  late Set<DeckId> _ids;
  bool _onTop = true;

  @override
  void initState() {
    super.initState();
    _ids = decks.ids;
    _changes.start();
    _awaitDayEnd();
    // A timer may not have run while the app was away.
    _lifecycle = AppLifecycleListener(onResume: _checkDay);
  }

  void _readAgain() => setState(() {
    read();
  });

  void _awaitDayEnd() {
    final now = ref.read(studyClockProvider)();
    final zone = ref.read(studyZoneProvider);
    _dayEnd = studyDayEnd(studyDayStart(now, zone), zone);
    _dayTimer?.cancel();
    _dayTimer = Timer(_dayEnd.difference(now), _checkDay);
  }

  void _checkDay() {
    final over = !ref.read(studyClockProvider)().isBefore(_dayEnd);
    _awaitDayEnd();
    if (over && _onTop) _readAgain();
  }

  @override
  void dispose() {
    _changes.cancel();
    _dayTimer?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final onTop = ModalRoute.isCurrentOf(context) ?? true;
    if (onTop && !_onTop) read();
    _onTop = onTop;
  }

  @override
  void didUpdateWidget(T oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!setEquals(_ids, decks.ids)) read();
    _ids = decks.ids;
  }
}
