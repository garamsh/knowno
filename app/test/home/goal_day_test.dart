import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/home/src/goal_day.dart';
import 'package:knowno/study/study.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

final _today = DateTime.utc(2026, 10, 15);
const _met = DayMet();
const _partly = DayPartly(finished: 2, goal: 5);

TodayOverview _overview(DayState state, {DateTime? date, bool grew = true}) =>
    TodayOverview(
      progress: (
        goal: 5,
        finished: state is DayMet ? 5 : 2,
        drawn: state is DayMet ? 5 : 2,
        cards: 20,
        due: 0,
        reviews: 0,
        head: (reviews: 0, fresh: 0),
        met: state is DayMet,
        minutes: null,
        time: null,
        studyMinutes: null,
      ),
      streak: 4,
      week: [(date: date ?? _today, state: state)],
      grass: 4,
      grew: grew,
    );

late SharedPreferencesWithCache _storage;
late GoalDayMoving _moving;

Future<void> _pump(
  WidgetTester tester,
  TodayOverview? overview, {
  String owner = 'a',
  DateTime? now,
  bool visible = true,
  bool still = false,
}) => tester.pumpWidget(
  ProviderScope(
    // A new scope for each account, as signing out and in builds 홈 again.
    key: ValueKey(owner),
    overrides: [
      studyStorageProvider.overrideWithValue(_storage),
      goalDayOwnerProvider.overrideWithValue(owner),
      studyClockProvider.overrideWithValue(
        () => now ?? _today.add(const Duration(hours: 9)),
      ),
      studyZoneProvider.overrideWithValue((_) => Duration.zero),
    ],
    child: MediaQuery(
      data: MediaQueryData(disableAnimations: still),
      child: Visibility(
        visible: visible,
        maintainState: true,
        child: GoalDayMotion(
          overview: overview,
          builder: (context, moving) {
            _moving = moving;
            return const SizedBox.shrink();
          },
        ),
      ),
    ),
  ),
);

Future<void> _at(WidgetTester tester, int milliseconds) async {
  await tester.pump(Duration(milliseconds: milliseconds));
}

void main() {
  setUp(() async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    _storage = await SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(
        allowList: studyStorageKeys,
      ),
    );
  });

  testWidgets('fills from where 홈 last showed today, then checks, and ends '
      'within 2 s', (tester) async {
    await _pump(tester, _overview(_partly));
    expect(_moving.meeting, isNull);
    await _pump(tester, _overview(_met));
    expect(_moving.meeting, (share: 0.4, check: 0.0));
    expect(_moving.growing?.value, 0);
    await tester.pump();
    await _at(tester, 300);
    expect(_moving.meeting?.share, 0.4, reason: 'held while 홈 comes');
    await _at(tester, 500);
    expect(_moving.meeting?.share, closeTo(1, 1e-9));
    expect(_moving.meeting?.check, closeTo(0, 1e-9));
    await _at(tester, 200);
    expect(_moving.meeting?.check, closeTo(1, 1e-9));
    await _at(tester, 801);
    expect(_moving.meeting, isNull);
    expect(_moving.growing?.value ?? 1, 1);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('moves once a day, not again after more study or a new 홈', (
    tester,
  ) async {
    await _pump(tester, _overview(_met));
    await tester.pumpAndSettle();
    await _pump(tester, _overview(_met));
    expect(_moving.meeting, isNull);
    expect(tester.hasRunningAnimations, isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
    await _pump(tester, _overview(_met));
    expect(_moving.meeting, isNull);
    expect(_moving.growing, isNull);
  });

  testWidgets('waits, drawn as it starts, until 홈 is seen', (tester) async {
    await _pump(tester, _overview(_met), visible: false);
    await _at(tester, 3000);
    expect(_moving.meeting, (share: 0.0, check: 0.0));
    await _pump(tester, _overview(_met));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
    expect(_moving.meeting, isNull);
  });

  testWidgets('drops what it waited with once the day has gone by', (
    tester,
  ) async {
    await _pump(tester, _overview(_met), visible: false);
    await _pump(
      tester,
      _overview(_met),
      now: _today.add(const Duration(days: 1, hours: 9)),
    );
    expect(_moving.meeting, isNull);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('is drawn as it ends once 홈 is left', (tester) async {
    await _pump(tester, _overview(_met));
    await tester.pump();
    await _at(tester, 400);
    await _pump(tester, _overview(_met), visible: false);
    expect(_moving.meeting, isNull);
    await _pump(tester, _overview(_met));
    expect(_moving.meeting, isNull);
  });

  testWidgets('under reduce motion is drawn as it ends, and counts as seen', (
    tester,
  ) async {
    await _pump(tester, _overview(_met), still: true);
    expect(_moving.meeting, isNull);
    expect(tester.hasRunningAnimations, isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
    await _pump(tester, _overview(_met));
    expect(_moving.meeting, isNull);
  });

  testWidgets('grows no grass where the day added none', (tester) async {
    await _pump(tester, _overview(_met, grew: false));
    expect(_moving.meeting, isNotNull);
    expect(_moving.growing, isNull);
    await tester.pumpAndSettle();
  });

  testWidgets('keeps each account\'s day apart', (tester) async {
    await _pump(tester, _overview(_partly));
    await _pump(tester, _overview(_met), owner: 'b');
    expect(_moving.meeting?.share, 0, reason: 'not from another\'s circle');
    await tester.pumpAndSettle();
    await _pump(tester, _overview(_met));
    expect(_moving.meeting?.share, 0.4, reason: 'another\'s did not spend it');
    await tester.pumpAndSettle();
    await _pump(tester, _overview(_met), owner: 'b');
    expect(_moving.meeting, isNull);
  });

  testWidgets('takes nothing from the day before', (tester) async {
    await _pump(tester, _overview(_partly));
    final next = _today.add(const Duration(days: 1));
    await _pump(
      tester,
      _overview(_met, date: next),
      now: next.add(const Duration(hours: 9)),
    );
    expect(_moving.meeting?.share, 0);
    await tester.pumpAndSettle();
  });
}
