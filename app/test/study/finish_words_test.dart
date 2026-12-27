import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/deck/deck.dart';
import 'package:knowno/design/theme.dart';
import 'package:knowno/l10n/app_localizations.dart';
import 'package:knowno/study/src/finish_view.dart';
import 'package:knowno/study/src/session.dart';
import 'package:knowno/study/src/study_repository.dart';
import 'package:knowno/study/study.dart'
    show studyClockProvider, studyRepositoryProvider, studyZoneProvider;

import '../word_breaks.dart';

/// Never read, so the goal's finish says nothing of tomorrow.
final class _Decks extends Fake implements DeckRepository {
  @override
  Stream<List<Deck>> watchDecks() =>
      Stream.fromFuture(Completer<List<Deck>>().future);
}

final class _Study extends Fake implements StudyRepository {}

Future<void> _show(
  WidgetTester tester, {
  FinishKind kind = FinishKind.extra,
  Duration spent = Duration.zero,
  bool grew = false,
}) => tester.pumpWidget(
  ProviderScope(
    overrides: [
      deckRepositoryProvider.overrideWithValue(_Decks()),
      studyRepositoryProvider.overrideWithValue(_Study()),
      studyClockProvider.overrideWithValue(() => DateTime.utc(2027)),
      studyZoneProvider.overrideWithValue((_) => Duration.zero),
    ],
    child: MaterialApp(
      theme: lightTheme,
      locale: const Locale('ko'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: FinishView(
        finish: SessionFinish(
          kind: kind,
          cards: 2,
          timeSpent: spent,
          streak: 0,
          week: const [],
          grass: 0,
          grew: grew,
          left: (cards: 0, minutes: 0),
          metFrom: null,
        ),
        onDone: () {},
        onGoOn: () {},
      ),
    ),
  ),
);

void main() {
  for (final (spent, line) in [
    (Duration.zero, '2장, 1분도 안 걸렸어요'),
    (const Duration(milliseconds: 59999), '2장, 1분도 안 걸렸어요'),
    (const Duration(minutes: 1), '2장, 1분 걸렸어요'),
    (const Duration(milliseconds: 60001), '2장, 2분 걸렸어요'),
  ]) {
    testWidgets(
      'after ${spent.inMilliseconds} ms the finished screen reads $line',
      (tester) async {
        await _show(tester, spent: spent);
        expect(shownText(line), findsOneWidget);
      },
    );
  }

  for (final (kind, grew, says) in [
    (FinishKind.goal, true, true),
    // A full grass grows no more.
    (FinishKind.goal, false, false),
    (FinishKind.extra, true, false),
    (FinishKind.decks, true, false),
  ]) {
    testWidgets(
      'after ${kind.name}, the grass ${grew ? 'grown' : 'not grown'}, it '
      '${says ? 'says' : 'does not say'} so',
      (tester) async {
        await _show(tester, kind: kind, grew: grew);
        expect(shownText('오늘만큼 풀이 자랐어요'), says ? findsOneWidget : findsNothing);
      },
    );
  }
}
