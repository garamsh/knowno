import 'dart:async';
import 'dart:convert';
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../study/study.dart';

const _goalDayKey = 'homeGoalDay';

/// The keys [goalDayStorageProvider] must be opened to cache.
const goalDayStorageKeys = {_goalDayKey};

/// The device storage that keeps what 홈 has shown of today's goal; without
/// one nothing moves. The composition site overrides it.
final goalDayStorageProvider = Provider<SharedPreferencesWithCache?>(
  (ref) => null,
);

/// The id of the account whose day is shown; null while none is signed in.
/// The composition site overrides it.
final goalDayOwnerProvider = Provider<String?>((ref) => null);

/// What of today 홈 has shown an account: how far its goal was last seen done,
/// and whether it was seen met.
typedef _Seen = ({double share, bool met});

/// What moves on 홈 as today is first seen met.
final class GoalDayMoving {
  GoalDayMoving._(this._state);

  final _GoalDayMotionState _state;

  /// Notifies as [meeting] changes.
  Listenable get moves => _state._controller;

  /// Today's circle on its way to met; null where it is drawn as it ends.
  DayMeeting? get meeting => _state._meeting;

  /// The grass of today on its way, null where none grows.
  Animation<double>? get growing => _state._growing;
}

/// The first time 홈 is seen with today's goal met, today's circle fills from
/// where 홈 last showed it, its check comes with the new count and the grass
/// grows by the day (ADR 0380); once a study day for an account, on this
/// device. It waits while another tab is selected or a screen is over 홈, and
/// under reduce motion everything is drawn as it ends. [overview] is null
/// where 홈 shows no streak.
class GoalDayMotion extends ConsumerStatefulWidget {
  const GoalDayMotion({
    super.key,
    required this.overview,
    required this.builder,
  });

  final TodayOverview? overview;
  final Widget Function(BuildContext context, GoalDayMoving moving) builder;

  @override
  ConsumerState<GoalDayMotion> createState() => _GoalDayMotionState();
}

class _GoalDayMotionState extends ConsumerState<GoalDayMotion>
    with SingleTickerProviderStateMixin {
  /// The movement, with a moment before it for 홈 to come into view.
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );
  static const _fills = Interval(
    300 / 1800,
    800 / 1800,
    curve: Curves.easeInOut,
  );
  static const _checks = Interval(800 / 1800, 1000 / 1800);
  static const _grows = Interval(1000 / 1800, 1, curve: Curves.easeInOut);
  late final _growth = _controller.drive(CurveTween(curve: _grows));

  /// Where today's circle fills from, while it is to move or moving.
  double? _from;

  /// The study day [_from] is of.
  DateTime? _date;

  DayMeeting? get _meeting {
    final from = _from;
    if (from == null || _controller.isCompleted) return null;
    return (
      share: lerpDouble(from, 1, _fills.transform(_controller.value))!,
      check: _checks.transform(_controller.value),
    );
  }

  Animation<double>? get _growing =>
      _from != null && (widget.overview?.grew ?? false) ? _growth : null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _look();
  }

  @override
  void didUpdateWidget(GoalDayMotion old) {
    super.didUpdateWidget(old);
    _look();
  }

  /// Keeps what 홈 shows of today, and starts or stops the movement.
  void _look() {
    final seenNow =
        Visibility.of(context) && (ModalRoute.isCurrentOf(context) ?? true);
    final still = MediaQuery.disableAnimationsOf(context);
    final storage = ref.read(goalDayStorageProvider);
    final overview = widget.overview;
    if (storage == null || overview == null) return _rest();
    // Left, or asked to hold still, while it moves: drawn as it ends.
    if (_controller.isAnimating && (!seenNow || still)) _controller.value = 1;

    final (:date, :state) = overview.week.last;
    if (date != _date) _rest();
    final owner = ref.read(goalDayOwnerProvider) ?? '';
    final seen = _read(storage, owner, date);
    switch (state) {
      case DayPartly(:final share):
        _rest();
        if (seenNow) {
          _write(storage, owner, date, (share: share, met: false));
        }
      case DayMet() when seen?.met != true:
        _date = date;
        if (_from == null) {
          _from = seen?.share ?? 0;
          _controller.value = 0;
        }
        if (!seenNow) return;
        _write(storage, owner, date, (share: 1, met: true));
        // A day gone by since it was read is not told of.
        if (still || date != _today()) return _rest();
        unawaited(_controller.forward(from: 0));
      case DayMet() || DayRest() || DayMissed():
        if (!_controller.isAnimating) _rest();
    }
  }

  void _rest() {
    _controller.stop();
    _from = null;
  }

  DateTime _today() {
    final zone = ref.read(studyZoneProvider);
    return studyDateOf(
      studyDayStart(ref.read(studyClockProvider)(), zone),
      zone,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, GoalDayMoving._(this));
}

/// What is stored, by account; nothing where it cannot be read.
Map<String, Object?> _stored(SharedPreferencesWithCache storage) {
  try {
    return switch (jsonDecode(storage.getString(_goalDayKey) ?? '{}')) {
      final Map<String, Object?> byOwner => byOwner,
      _ => const {},
    };
  } on FormatException {
    return const {};
  }
}

_Seen? _read(SharedPreferencesWithCache storage, String owner, DateTime date) =>
    switch (_stored(storage)[owner]) {
      {
        'date': final String day,
        'share': final num share,
        'met': final bool met,
      }
          when day == date.toIso8601String() =>
        (share: share.toDouble(), met: met),
      _ => null,
    };

/// Keeps [seen] as [owner]'s of [date], beside what other accounts saw that
/// day; earlier days are dropped.
void _write(
  SharedPreferencesWithCache storage,
  String owner,
  DateTime date,
  _Seen seen,
) {
  final day = date.toIso8601String();
  final kept = {
    for (final MapEntry(:key, :value) in _stored(storage).entries)
      if (value case {'date': final String other} when other == day) key: value,
    owner: {'date': day, 'share': seen.share, 'met': seen.met},
  };
  unawaited(storage.setString(_goalDayKey, jsonEncode(kept)));
}
