import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/l10n/app_localizations.dart';
import 'package:knowno/l10n/app_localizations_en.dart';
import 'package:knowno/l10n/app_localizations_ko.dart';

void main() {
  test('a count of cards past a thousand is written with a comma', () {
    List<String> counts(AppLocalizations l10n, int count) => [
      l10n.cardCount(count),
      l10n.deckRowCards(count),
      l10n.deckMastered(count, l10n.deckProgressCount(count)),
      l10n.deckLearning(count, l10n.deckProgressCount(count)),
      l10n.cardsHeading(count),
      l10n.deckMasteredShort(count),
      l10n.studyThisDeck(count),
      l10n.deleteDeckBody(count),
      l10n.copiedCards('A', count),
      l10n.homeCards(count),
      l10n.backlogBody(count),
      l10n.nextReview('A', count, 1),
      l10n.finishLeft(count),
      l10n.finishTomorrow(count, 1),
      l10n.resumeToast(count, 1),
      l10n.studyProgressSemantics(count, count),
      l10n.analysisCards(count),
      l10n.analysisOfReviewed(count),
      l10n.analysisSeeAll(count),
    ];
    for (final l10n in [AppLocalizationsKo(), AppLocalizationsEn()]) {
      for (final line in counts(l10n, 1200)) {
        expect(line, contains('1,200'));
        expect(line, isNot(contains('1200')));
      }
      // Control: a smaller count has none.
      for (final line in counts(l10n, 999)) {
        expect(line, contains('999'));
      }
    }
    expect(AppLocalizationsKo().deckRowCards(1200), '1,200장');
  });
}
