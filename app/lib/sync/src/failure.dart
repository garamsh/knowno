/// A failure of a sync run. None blocks the user: sync retries it with
/// backoff, and the account screen shows it.
sealed class SyncFailure implements Exception {
  const SyncFailure();
}

/// The server could not be reached, or did not answer in time.
final class SyncOffline extends SyncFailure {
  const SyncOffline(this.cause);

  final Object cause;

  @override
  String toString() => 'SyncOffline: $cause';
}

/// The server refused the session, which is no longer valid.
final class SyncRejected extends SyncFailure {
  const SyncRejected(this.cause);

  final Exception cause;

  @override
  String toString() => 'SyncRejected: $cause';
}

/// The server answered with something sync cannot apply, or the local
/// database failed.
final class SyncFailed extends SyncFailure {
  const SyncFailed(this.cause);

  final Exception cause;

  @override
  String toString() => 'SyncFailed: $cause';
}

/// The server refused what a request holds, and would refuse it again however
/// often it is sent, where another request may still be taken.
final class SyncRefused extends SyncFailure {
  const SyncRefused(this.refusal, this.cause);

  final Refusal refusal;
  final Exception cause;

  @override
  String toString() => 'SyncRefused: ${refusal.name}: $cause';
}

/// Why the server refused a request.
enum Refusal {
  /// The request is too large, so fewer rows may be taken.
  tooLarge,

  /// The server does not hold the parent of a row.
  missingParent,

  /// A row breaks a constraint or a policy of the server, or a rule of the
  /// gateway before it.
  row,
}
