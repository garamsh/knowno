import '../../l10n/app_localizations.dart';
import 'failure.dart';

/// The message a user reads for [failure], of a page of a PDF where [pdf].
String describePhotoImportFailure(
  AppLocalizations l10n,
  PhotoImportFailure failure, {
  bool pdf = false,
}) => switch (failure) {
  PhotoRefused() when pdf => l10n.pageRefused,
  NoCardsFound() when pdf => l10n.nothingToLearnPdf,
  ExtractionUnavailable() when pdf => l10n.pdfUnavailable,
  ExtractionBusy() || ServiceFailed() when pdf => l10n.pdfServiceFailed,
  PhotoNotKept() when pdf => l10n.pageNotKept,
  ExtractionOffline() => l10n.extractionOffline,
  PhotoRefused() => l10n.photoRefused,
  NoCardsFound() => l10n.noCardsFound,
  AccountSuspendedFailure() => l10n.accountSuspended,
  ExtractionUnavailable() => l10n.extractionUnavailable,
  PhotoLimitReached(:final limit, period: LimitPeriod.day) =>
    l10n.dailyLimitReachedOf(limit),
  PhotoLimitReached(:final limit, period: LimitPeriod.month) =>
    l10n.monthlyLimitReachedOf(limit),
  ModelFailed() => l10n.modelFailed,
  SignInRequired() => l10n.signInRequired,
  ExtractionBusy() || ServiceFailed() => l10n.serviceFailed,
  PhotoUnreadable() => l10n.photoUnreadable,
  PhotoNotKept() => l10n.photoNotKept,
  PhotoAccessDenied() => l10n.photoAccessDenied,
  CameraUnavailable() => l10n.cameraUnavailable,
};

/// Whether sending the same photo again can succeed.
bool isRetryable(PhotoImportFailure failure) => switch (failure) {
  ExtractionOffline() ||
  ExtractionBusy() ||
  ModelFailed() ||
  ServiceFailed() => true,
  PhotoRefused() ||
  NoCardsFound() ||
  PhotoLimitReached() ||
  AccountSuspendedFailure() ||
  ExtractionUnavailable() ||
  SignInRequired() ||
  PhotoUnreadable() ||
  PhotoNotKept() ||
  PhotoAccessDenied() ||
  CameraUnavailable() => false,
};

/// Whether a new photo can succeed where this one failed.
bool isRetakeable(PhotoImportFailure failure) => switch (failure) {
  PhotoLimitReached() ||
  SignInRequired() ||
  AccountSuspendedFailure() ||
  ExtractionUnavailable() => false,
  ExtractionOffline() ||
  ExtractionBusy() ||
  ModelFailed() ||
  ServiceFailed() ||
  PhotoRefused() ||
  NoCardsFound() ||
  PhotoUnreadable() ||
  PhotoNotKept() ||
  PhotoAccessDenied() ||
  CameraUnavailable() => true,
};

/// Why no card was made, as a title and what to do: that a try cost nothing
/// goes with it where the user could think it did.
(String, String) describeNoCards(
  AppLocalizations l10n,
  PhotoImportFailure failure, {
  bool pdf = false,
}) => switch (failure) {
  NoCardsFound() => (
    l10n.nothingToLearnTitle,
    '${pdf ? l10n.nothingToLearnPdf : l10n.nothingToLearnBody}\n${l10n.photoNotCounted}',
  ),
  ExtractionBusy() || ModelFailed() || ServiceFailed() => (
    l10n.makingFailedTitle,
    '${l10n.makingFailedBody} ${l10n.photoNotCounted}',
  ),
  CameraUnavailable() || PhotoAccessDenied() || PhotoUnreadable() => (
    l10n.photoTakeFailedTitle,
    describePhotoImportFailure(l10n, failure),
  ),
  _ => (
    l10n.makingFailedTitle,
    describePhotoImportFailure(l10n, failure, pdf: pdf),
  ),
};

/// The one reason [failures] share, in the order the photos have; one that says
/// only that the reading failed where they differ.
PhotoImportFailure sharedFailure(List<PhotoImportFailure> failures) =>
    failures.map((failure) => failure.runtimeType).toSet().length == 1
    ? failures.first
    : const ModelFailed();
