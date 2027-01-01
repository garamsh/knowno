import '../../account/account.dart';
import '../../database/database.dart';
import 'failure.dart';

/// A row as the server holds it, with the revision the server stamped on it.
typedef Pulled<R> = ({R row, int revision});

/// What a run reads from the server before it pulls.
typedef Horizon = ({
  /// The revision at or below which tombstones may have been purged; 0 until
  /// a purge has run.
  int horizon,

  /// A revision no row of the session's account at or below which is still
  /// uncommitted, so a pull started after reading it and completed has
  /// returned every such row.
  int watermark,
});

/// The server's copy of the synced tables, for one signed-in account.
///
/// Every method throws a [SyncFailure] on an expected failure. Rows pass as
/// the local database's row classes; their `dirty` flag is not sent, and a
/// pulled row's is false.
abstract interface class SyncServer {
  /// The signed-in account's horizon and watermark.
  Future<Horizon> horizon();

  /// Up to [limit] of [owner]'s rows of each table with a revision above
  /// [after], lowest revision first. Rows of other accounts the session may
  /// read, such as their public decks, are never pulled.
  Future<List<Pulled<DeckRow>>> pullDecks(UserId owner, int after, int limit);
  Future<List<Pulled<CardRow>>> pullCards(UserId owner, int after, int limit);
  Future<List<Pulled<ReviewRow>>> pullReviews(
    UserId owner,
    int after,
    int limit,
  );

  /// The models [owner] has run, all of them; none means FSRS-7.
  Future<List<ScheduleModelRow>> pullScheduleModels(UserId owner);

  /// Inserts or replaces [rows] as [owner]'s. A request the server does not
  /// take for what it holds is refused as [SyncRefused].
  Future<void> pushDecks(UserId owner, List<DeckRow> rows);
  Future<void> pushCards(UserId owner, List<CardRow> rows);
  Future<void> pushCardMemories(UserId owner, List<CardMemoryRow> rows);

  Future<List<Pulled<StudyGoalRow>>> pullStudyGoals(
    UserId owner,
    int after,
    int limit,
  );

  /// Merges [rows] into [owner]'s study goals, and answers the days the server
  /// took: one that has begun in no time zone is left out, and refuses none.
  Future<Set<String>> pushStudyGoals(UserId owner, List<StudyGoalRow> rows);

  /// [owner]'s study settings, or null while [owner] has set none.
  Future<StudySettingsRow?> pullStudySettings(UserId owner);

  /// Stores [row] as [owner]'s study settings where the server's are older or
  /// absent; the later edit wins, as a review's rating does.
  Future<void> pushStudySettings(UserId owner, StudySettingsRow row);

  /// [owner]'s picked study time, or null while [owner] has picked none.
  Future<StudyTimeChoiceRow?> pullStudyTimeChoice(UserId owner);

  /// Stores [row] as [owner]'s picked study time where the server's is older or
  /// absent; the later pick wins. A pick the server does not allow, such as one
  /// made before it opens to the account, is refused as [SyncRefused].
  Future<void> pushStudyTimeChoice(UserId owner, StudyTimeChoiceRow row);

  /// Whether exam mode is open to [owner].
  Future<bool> examModeOpen(UserId owner);

  /// [owner]'s exam, or null while [owner] has saved none.
  Future<ExamRow?> pullExam(UserId owner);

  /// Stores [row] as [owner]'s exam where the server's is older or absent; the
  /// later edit wins. A change the server does not allow, such as turning it
  /// on without a paid plan, is refused as [SyncRefused].
  Future<void> pushExam(UserId owner, ExamRow row);

  /// Inserts [rows] as [owner]'s. A review the server already holds keeps
  /// every column but its rating and edit time, which take the pushed ones
  /// when the pushed edit time is later. A review whose card the server does
  /// not hold is refused as the other pushes refuse such a row.
  Future<void> pushReviews(UserId owner, List<ReviewRow> rows);
}
