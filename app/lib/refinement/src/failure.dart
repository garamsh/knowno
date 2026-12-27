/// Why cards were not refined, one case for each refusal a caller may answer
/// in its own way.
sealed class RefineFailure implements Exception {
  const RefineFailure();
}

/// The service could not be reached.
final class RefineOffline extends RefineFailure {
  const RefineOffline(this.cause);

  final Exception cause;

  @override
  String toString() => 'RefineOffline: $cause';
}

/// No answer came in the time a refinement may take; the service may still
/// have counted it.
final class RefineTimedOut extends RefineFailure {
  const RefineTimedOut();

  @override
  String toString() => 'RefineTimedOut';
}

/// No session, or one the service does not accept (`401`).
final class RefineSignInRequired extends RefineFailure {
  const RefineSignInRequired();

  @override
  String toString() => 'RefineSignInRequired';
}

/// An admin suspended the account (`403`, `suspended`).
final class RefineSuspended extends RefineFailure {
  const RefineSuspended();

  @override
  String toString() => 'RefineSuspended';
}

/// Refining is not open to the user (`403`, `not_open`).
final class RefineNotOpen extends RefineFailure {
  const RefineNotOpen();

  @override
  String toString() => 'RefineNotOpen';
}

/// The user's plan refines newly made cards but not a note's (`403`,
/// `plan_required`).
final class RefineNeedsPlan extends RefineFailure {
  const RefineNeedsPlan();

  @override
  String toString() => 'RefineNeedsPlan';
}

/// The cards' sets are not the user's, or too old to refine (`404`).
final class RefineSetExpired extends RefineFailure {
  const RefineSetExpired();

  @override
  String toString() => 'RefineSetExpired';
}

/// What a request may hold too much of.
enum RefinePart { cards, cardText, ask, material }

/// The request held more than the service takes (`413`): more than [max] of
/// [part], both null when the request as a whole was too large.
final class RefineTooLarge extends RefineFailure {
  const RefineTooLarge({this.part, this.max});

  final RefinePart? part;
  final int? max;

  @override
  String toString() => 'RefineTooLarge(${part?.name}, $max)';
}

/// The model found nothing to change (`422`); it is not counted.
final class NothingToRefine extends RefineFailure {
  const NothingToRefine();

  @override
  String toString() => 'NothingToRefine';
}

/// The sets were refined as often as the plan lets them (`429`,
/// `refine_limit`).
final class RefineLimitReached extends RefineFailure {
  const RefineLimitReached({required this.limit, required this.used});

  final int limit;
  final int used;

  @override
  String toString() => 'RefineLimitReached($used of $limit)';
}

/// The user's day of the assistant is used up (`429`, `rate_limited`).
final class RefineRateLimited extends RefineFailure {
  const RefineRateLimited();

  @override
  String toString() => 'RefineRateLimited';
}

/// The user's month of what models cost is used up (`429`, `month_limit`).
final class RefineMonthLimitReached extends RefineFailure {
  const RefineMonthLimitReached();

  @override
  String toString() => 'RefineMonthLimitReached';
}

/// An earlier refinement of the user is still under way (`429`, `busy`).
final class RefineBusy extends RefineFailure {
  const RefineBusy();

  @override
  String toString() => 'RefineBusy';
}

/// The model failed (`502`); it is not counted.
final class RefineModelFailed extends RefineFailure {
  const RefineModelFailed();

  @override
  String toString() => 'RefineModelFailed';
}

/// No model can refine cards now (`503`).
final class RefineUnavailable extends RefineFailure {
  const RefineUnavailable();

  @override
  String toString() => 'RefineUnavailable';
}

/// The service answered with a status or body the contract does not give
/// this request.
final class RefineServiceFailed extends RefineFailure {
  const RefineServiceFailed(this.reason);

  final String reason;

  @override
  String toString() => 'RefineServiceFailed: $reason';
}
