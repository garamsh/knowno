import '../../l10n/app_localizations.dart';
import 'failure.dart';

/// The message a user reads for [failure], of a page of a PDF where [pdf]; it
/// asks for a card to be written, or added another way, only where the screen
/// [writes] one.
String describePhotoImportFailure(
  AppLocalizations l10n,
  PhotoImportFailure failure, {
  bool pdf = false,
  bool writes = true,
}) => switch (failure) {
  PhotoRefused() when pdf => l10n.pageRefused,
  NoCardsFound(unread: [_, ...]) when pdf && !writes => l10n.unreadRetakePdf,
  NoCardsFound(unread: [_, ...]) when !writes => l10n.unreadRetake,
  NoCardsFound(unread: [_, ...]) when pdf => l10n.unreadNothingPdf,
  NoCardsFound(unread: [_, ...]) => l10n.unreadNothing,
  NoCardsFound() when pdf => l10n.nothingToLearnPdf,
  ExtractionUnavailable() when pdf && !writes => l10n.pdfUnavailableUnwritten,
  ExtractionUnavailable() when !writes => l10n.extractionUnavailableUnwritten,
  ExtractionUnavailable() when pdf => l10n.pdfUnavailable,
  ExtractionBusy() ||
  ServiceFailed() ||
  NoAnswerInTime() when pdf => l10n.pdfServiceFailed,
  PhotoNotKept() when pdf => l10n.pageNotKept,
  RereadRefused() when pdf => l10n.rereadRefusedPdf,
  ExtractionOffline() => l10n.extractionOffline,
  PhotoRefused() => l10n.photoRefused,
  NoCardsFound() => l10n.noCardsFound,
  AccountSuspendedFailure() => l10n.accountSuspended,
  ExtractionUnavailable() => l10n.extractionUnavailable,
  PhotoLimitReached(:final limit, period: LimitPeriod.day) =>
    l10n.dailyLimitReachedOf(limit),
  PhotoLimitReached(:final limit, period: LimitPeriod.month) =>
    l10n.monthlyLimitReachedOf(limit),
  RereadRefused() => l10n.rereadRefused,
  RereadLimitReached(period: LimitPeriod.day) => l10n.rereadUsedUpDay,
  RereadLimitReached(period: LimitPeriod.month) => l10n.rereadUsedUpMonth,
  ModelFailed() => l10n.modelFailed,
  SignInRequired() => l10n.signInRequired,
  ExtractionBusy() || ServiceFailed() || NoAnswerInTime() => l10n.serviceFailed,
  PhotoUnreadable() => l10n.photoUnreadable,
  PhotoNotKept() => l10n.photoNotKept,
  PhotoAccessDenied() => l10n.photoAccessDenied,
  CameraUnavailable() => l10n.cameraUnavailable,
};

/// Whether sending the same photo again can succeed. A session out of date is
/// renewed soon after the app is back in front; one that ends closes the import.
bool isRetryable(PhotoImportFailure failure) => switch (failure) {
  ExtractionOffline() ||
  ExtractionBusy() ||
  ModelFailed() ||
  SignInRequired() ||
  ServiceFailed() ||
  NoAnswerInTime() => true,
  PhotoRefused() ||
  NoCardsFound() ||
  PhotoLimitReached() ||
  AccountSuspendedFailure() ||
  ExtractionUnavailable() ||
  RereadRefused() ||
  RereadLimitReached() ||
  PhotoUnreadable() ||
  PhotoNotKept() ||
  PhotoAccessDenied() ||
  CameraUnavailable() => false,
};

/// Why a photo was not read again, its cards staying as they were.
String describeRereadFailure(
  AppLocalizations l10n,
  PhotoImportFailure failure, {
  bool pdf = false,
}) => switch (failure) {
  _ when isRetryable(failure) => l10n.rereadFailed,
  NoCardsFound() => l10n.rereadNothing,
  _ => describePhotoImportFailure(l10n, failure, pdf: pdf),
};

/// Whether a new photo can succeed where this one failed.
bool isRetakeable(PhotoImportFailure failure) => switch (failure) {
  PhotoLimitReached() ||
  AccountSuspendedFailure() ||
  RereadRefused() ||
  RereadLimitReached() ||
  ExtractionUnavailable() => false,
  ExtractionOffline() ||
  ExtractionBusy() ||
  ModelFailed() ||
  SignInRequired() ||
  ServiceFailed() ||
  NoAnswerInTime() ||
  PhotoRefused() ||
  NoCardsFound() ||
  PhotoUnreadable() ||
  PhotoNotKept() ||
  PhotoAccessDenied() ||
  CameraUnavailable() => true,
};

/// Why no card was made, as a title and what to do: that a try cost nothing
/// goes with it where the user could think it did. [unread], that the photo was
/// not read, is the title where that is the reason.
(String, String) describeNoCards(
  AppLocalizations l10n,
  PhotoImportFailure failure, {
  bool pdf = false,
  bool writes = true,
  String? unread,
}) => switch (failure) {
  // There was something to learn, so it is the photo that was not read.
  NoCardsFound(unread: [_, ...]) => (
    unread ?? l10n.photoUnread,
    '${describePhotoImportFailure(l10n, failure, pdf: pdf, writes: writes)}\n${l10n.photoNotCounted}',
  ),
  NoCardsFound() => (
    l10n.nothingToLearnTitle,
    '${pdf ? l10n.nothingToLearnPdf : l10n.nothingToLearnBody}\n${l10n.photoNotCounted}',
  ),
  ExtractionBusy() || ModelFailed() || ServiceFailed() => (
    unread ?? l10n.makingFailedTitle,
    '${l10n.makingFailedBody}\n${l10n.photoNotCounted}',
  ),
  NoAnswerInTime() => (unread ?? l10n.makingFailedTitle, l10n.makingFailedBody),
  ExtractionOffline() ||
  PhotoRefused() ||
  PhotoNotKept() ||
  SignInRequired() => (
    unread ?? l10n.makingFailedTitle,
    describePhotoImportFailure(l10n, failure, pdf: pdf),
  ),
  CameraUnavailable() || PhotoAccessDenied() || PhotoUnreadable() => (
    l10n.photoTakeFailedTitle,
    describePhotoImportFailure(l10n, failure),
  ),
  _ => (
    l10n.makingFailedTitle,
    describePhotoImportFailure(l10n, failure, pdf: pdf, writes: writes),
  ),
};

/// The one reason [failures] share, in the order the photos have; one that says
/// only that the reading failed where they differ, and that it cost nothing only
/// where that is known of each. Writing not read is the reason only where it is
/// each photo's.
PhotoImportFailure sharedFailure(List<PhotoImportFailure> failures) =>
    failures.map((failure) => failure.runtimeType).toSet().length == 1
    ? failures.firstWhere(
        (failure) => failure is NoCardsFound && failure.unread.isEmpty,
        orElse: () => failures.first,
      )
    : failures.any((failure) => failure is NoAnswerInTime)
    ? const NoAnswerInTime()
    : const ModelFailed();
