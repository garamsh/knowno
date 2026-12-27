import '../../l10n/app_localizations.dart';
import '../../refinement/refinement.dart';
import 'import_refinement.dart';

/// What a refinement asking for [ask] is doing while it is under way.
String describeRefining(AppLocalizations l10n, RefineAsk ask) => switch (ask) {
  MakeEasier() => l10n.refiningEasier,
  MakeShorter() => l10n.refiningShorter,
  SplitUp() => l10n.refiningSplit,
  MakeMore() => l10n.refiningMore,
  InWords() => l10n.refining,
};

/// What [refinement] did to the list, a line for each thing; none where it did
/// nothing the user is told of.
List<String> describeRefinement(
  AppLocalizations l10n,
  ImportRefinement refinement,
) {
  final changed = refinement.changed.length;
  final added = refinement.added.length;
  final leftOut = refinement.leftOut.length;
  return [
    if (refinement.didChange)
      switch (refinement.ask) {
        MakeEasier() when changed > 0 => l10n.refinedEasier(changed),
        MakeShorter() when changed > 0 => l10n.refinedShorter(changed),
        SplitUp() when changed > 0 => l10n.refinedSplit(changed),
        InWords() when added + leftOut == 0 => l10n.refinedChanged(changed),
        InWords() when added + changed == 0 => l10n.refinedLeftOut(leftOut),
        InWords() => l10n.refinedAsAsked,
        _ => l10n.refinedMore(added),
      },
    if (refinement.overtaken > 0) l10n.refineOvertaken(refinement.overtaken),
    if (refinement.notDone > 0) l10n.refineNotDone(refinement.notDone),
  ];
}

/// Whether asking the same again can succeed soon.
bool canAskAgain(RefineFailure failure) => switch (failure) {
  RefineOffline() ||
  RefineTimedOut() ||
  RefineBusy() ||
  RefineModelFailed() ||
  RefineUnavailable() ||
  RefineServiceFailed() => true,
  RefineSignInRequired() ||
  RefineSuspended() ||
  RefineNotOpen() ||
  RefineNeedsPlan() ||
  RefineSetExpired() ||
  RefineTooLarge() ||
  NothingToRefine() ||
  RefineLimitReached() ||
  RefineMonthLimitReached() ||
  RefineRateLimited() => false,
};

/// What a user reads for [failure] of [ask], a line for each thing.
List<String> describeRefineFailure(
  AppLocalizations l10n,
  RefineFailure failure,
  RefineAsk ask,
) => [
  _refineFailureTitle(l10n, failure, ask),
  if (failure is RefineBusy) l10n.refineBusy,
];

String _refineFailureTitle(
  AppLocalizations l10n,
  RefineFailure failure,
  RefineAsk ask,
) => switch (failure) {
  _ when canAskAgain(failure) =>
    ask is MakeMore ? l10n.refineMoreFailed : l10n.refineFailed,
  RefineSignInRequired() => l10n.signInRequired,
  RefineSuspended() => l10n.accountSuspended,
  RefineSetExpired() => l10n.refineSetExpired,
  RefineTooLarge() => l10n.refineTooLong,
  NothingToRefine() => ask is MakeMore ? l10n.refineNoMore : l10n.refineNothing,
  RefineRateLimited() => l10n.refineRateLimited,
  _ => l10n.refineUnavailable,
};
