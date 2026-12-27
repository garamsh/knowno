import 'package:flutter/material.dart';

import '../../deck/deck.dart';
import '../../design/screen_skeleton.dart';
import '../../l10n/app_localizations.dart';
import '../../study/study.dart';
import 'deck_screen.dart';

/// The 분석 tab: `study`'s [AnalysisView] over every deck, in the tab's
/// `ScreenSkeleton`.
class RecordTab extends StatelessWidget {
  const RecordTab({super.key, required this.decks});

  final List<Deck> decks;

  @override
  Widget build(BuildContext context) => ScreenSkeleton(
    topLevel: true,
    title: AppLocalizations.of(context).tabRecord,
    body: [
      if (decks.isEmpty)
        const SliverToBoxAdapter(child: AnalysisEmpty())
      else
        AnalysisView(
          all: decks,
          onOpenDeck: (deck) => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => DeckScreen(deck: deck)),
          ),
        ),
    ],
  );
}
