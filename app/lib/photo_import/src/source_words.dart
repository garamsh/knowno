import '../../l10n/app_localizations.dart';
import 'import_job.dart';

/// What an import's photos are called: a photo by its place among them, a page
/// of a PDF by the number it has in the file.
final class SourceWords {
  /// The words for photos picked or taken.
  const SourceWords.photos(this._l10n) : _pages = const [], _places = const [];

  /// The words for [photos], by their places in it.
  /// Where [photos] are some of those picked, [among] is all of them, so each
  /// is called by its place there.
  SourceWords.of(this._l10n, List<JobPhoto> photos, {List<JobPhoto>? among})
    : _pages = [for (final photo in photos) ?photo.page],
      _places = [
        if (among != null)
          for (final photo in photos) among.indexOf(photo),
      ];

  final AppLocalizations _l10n;

  /// The page each is; empty for photos.
  final List<int> _pages;

  /// The place of each among all those picked; empty where they are all.
  final List<int> _places;

  bool get pdf => _pages.isNotEmpty;

  /// The number the one at [place], from 0, goes by.
  int number(int place) =>
      pdf ? _pages[place] : (_places.isEmpty ? place : _places[place]) + 1;

  String name(int place) =>
      pdf ? _l10n.pageNumber(number(place)) : _l10n.photoNumber(number(place));

  /// What opening the one at [place] full screen is called.
  String view(int place) =>
      pdf ? _l10n.pageView(number(place)) : _l10n.photoView(number(place));

  /// The way to them all, full screen.
  String get source => pdf ? _l10n.sourcePdf : _l10n.sourcePhotos;

  /// Heads the one at [place] of [total] full screen.
  String viewed(int place, int total) => total == 1
      ? source
      : pdf
      ? _l10n.pageViewerTitle(number(place))
      : _l10n.photoViewerTitle(place + 1, total);

  /// What they are used for.
  String get note => pdf ? _l10n.pdfNote : _l10n.extractingNote;

  /// The one at [place] being read.
  String reading(int place) =>
      pdf ? _l10n.pageBeingRead(number(place)) : _l10n.photoBeingRead;

  String readOf(int read, int total) => pdf
      ? _l10n.pagesReadingTitle(read, total)
      : _l10n.readingTitle(read, total);

  /// That these, all of them, were not read.
  String notRead(int count) => switch (_pages) {
    [] => _l10n.readingFailed(count),
    [final page] => _l10n.pageFailed(page),
    _ => _l10n.pagesFailed(count),
  };

  /// That the ones at [places] gave no card, the first three named by number
  /// and the rest counted.
  String noCardsFrom(List<int> places) {
    final numbers = places.take(3).map(number).join(', ');
    final more = places.length - 3;
    if (more <= 0) {
      return pdf
          ? _l10n.noCardsFromPages(numbers)
          : _l10n.noCardsFromPhotos(numbers);
    }
    return pdf
        ? _l10n.noCardsFromPagesMore(numbers, more)
        : _l10n.noCardsFromPhotosMore(numbers, more);
  }

  /// That the ones at [places] have writing not read, the first [named] by
  /// number and the rest counted.
  String unreadOn(List<int> places, int named) {
    final numbers = places.take(named).map(number).join(', ');
    final more = places.length - named;
    if (more == 0) {
      return pdf ? _l10n.unreadOnPages(numbers) : _l10n.unreadOnPhotos(numbers);
    }
    return pdf
        ? _l10n.unreadOnPagesMore(numbers, more)
        : _l10n.unreadOnPhotosMore(numbers, more);
  }

  /// That one of them is being read again.
  String get rereading => pdf ? _l10n.rereadingPdf : _l10n.rereading;

  /// Over the button that reads one of them again.
  String get rereadBody => pdf ? _l10n.rereadBodyPdf : _l10n.rereadBody;

  /// Where one of them that was read again would be read again.
  String get rereadAlready =>
      pdf ? _l10n.rereadAlreadyPdf : _l10n.rereadAlready;

  /// The menu of what is done with them.
  String get actions => pdf ? _l10n.pdfActions : _l10n.importActions;

  /// Asks which to make more cards of.
  String get moreFrom => pdf ? _l10n.refineMoreFromPage : _l10n.refineMoreFrom;

  /// The field for what one of them says.
  String get written => pdf ? _l10n.unreadFieldPdf : _l10n.unreadField;
}
