import 'dart:async';

import 'package:knowno/account/account.dart';
import 'package:knowno/deck/deck.dart';
import 'package:knowno/sharing/sharing.dart';

/// Stands in for the device's network state, online unless given false;
/// [online] changes it.
class FakeReachability implements Reachability {
  FakeReachability([this._online = true]);

  bool _online;
  final _changes = StreamController<bool>.broadcast();

  bool get online => _online;
  set online(bool online) {
    _online = online;
    _changes.add(online);
  }

  @override
  Stream<bool> watchOnline() async* {
    yield _online;
    yield* _changes.stream;
  }
}

/// A visibility write the server received.
typedef VisibilityWrite = ({
  Deck deck,
  DeckVisibility visibility,
  String? description,
  DeckSubject? subject,
});

/// Stands in for the sharing tables at the network boundary, with the rules
/// the server enforces: the listing leaves out blocked users' decks, filters
/// by name, description ignoring case and subject, and sorts; a copy counts only on a
/// deck still public; a second report changes nothing.
///
/// Set [failure] to fail every request with it.
class FakeSharingServer implements SharingServer {
  FakeSharingServer({this.decks = const [], this.cards = const {}, this.name});

  /// The public decks, as the listing would return them before filtering.
  List<PublicDeckSummary> decks;

  /// Each public deck's cards, oldest first.
  Map<DeckId, List<PublicCard>> cards;

  /// The user's display name.
  DisplayName? name;

  SharingFailure? failure;

  /// While set, a publish waits for it, as the screening takes seconds.
  Completer<void>? hold;

  /// What the screening answers to a publish.
  Screening screening = const Screening(DeckPublication.public);

  /// What an AI did to the user's deck; null while none hides it.
  AiHidden? hidden;

  /// Every appeal asked of the server.
  final appeals = <DeckId>[];

  final blocked = <UserId>{};
  final reports = <(DeckId, ReportReason)>[];
  final imports = <DeckId>[];
  final writes = <VisibilityWrite>[];

  /// Every listing request.
  final listings =
      <({String search, BrowseSort sort, DeckSubject? subject, int offset})>[];

  /// Whether the server is of migration 098000 on: before it, it keeps no
  /// subject and refuses a listing that asks for one or for the most used.
  bool narrows = true;

  /// The subjects the user's own decks hold.
  final subjects = <DeckId, DeckSubject>{};

  void _answer() {
    if (failure case final failure?) throw failure;
  }

  @override
  Future<PublicDeckPage> listDecks({
    required String search,
    required BrowseSort sort,
    required DeckSubject? subject,
    required int offset,
    required int limit,
  }) async {
    _answer();
    listings.add((
      search: search,
      sort: sort,
      subject: subject,
      offset: offset,
    ));
    if (!narrows && (subject != null || sort != BrowseSort.newest)) {
      throw SharingFailed(Exception('PGRST202'));
    }
    final query = search.toLowerCase();
    final listed =
        [
          for (final deck in decks)
            if (!blocked.contains(deck.owner) &&
                (subject == null || deck.subject == subject) &&
                (deck.name.toLowerCase().contains(query) ||
                    (deck.description ?? '').toLowerCase().contains(query)))
              deck,
        ]..sort(
          (a, b) => switch ((b.users ?? 0).compareTo(a.users ?? 0)) {
            final by when by != 0 && sort == BrowseSort.mostUsed => by,
            _ => b.publishedAt.compareTo(a.publishedAt),
          },
        );
    return PublicDeckPage(
      listed.skip(offset).take(limit).toList(),
      narrows: narrows,
    );
  }

  @override
  Future<List<PublicCard>> listCards(DeckId deck, {int? limit}) async {
    _answer();
    final all = cards[deck] ?? const [];
    return limit == null ? all : all.take(limit).toList();
  }

  @override
  Future<bool> recordCopy(DeckId deck) async {
    _answer();
    if (!decks.any((summary) => summary.id == deck)) return false;
    imports.add(deck);
    return true;
  }

  @override
  Future<ReportOutcome> report(DeckId deck, ReportReason reason) async {
    _answer();
    if (reports.any((report) => report.$1 == deck)) {
      return ReportOutcome.alreadyReported;
    }
    reports.add((deck, reason));
    return ReportOutcome.reported;
  }

  /// The made cards reported, as the reason and each side's words.
  final cardReports = <(ReportReason, String, String)>[];

  @override
  Future<void> reportCard(
    ReportReason reason, {
    required List<Content> front,
    required List<Content> back,
  }) async {
    _answer();
    cardReports.add((reason, plainText(front), plainText(back)));
  }

  @override
  Future<AiHidden?> aiHidden(DeckId deck) async {
    _answer();
    return hidden;
  }

  @override
  Future<AppealOutcome> appeal(DeckId deck) async {
    _answer();
    appeals.add(deck);
    final standing = hidden;
    if (standing == null) return AppealOutcome.notHiddenByAi;
    if (standing.appeal != AppealState.open) return AppealOutcome.already;
    hidden = AiHidden(appeal: AppealState.pending, category: standing.category);
    return AppealOutcome.appealed;
  }

  @override
  Future<void> block(UserId user) async {
    _answer();
    blocked.add(user);
  }

  @override
  Future<DisplayName?> displayName() async {
    _answer();
    return name;
  }

  @override
  Future<void> setDisplayName(DisplayName name) async {
    _answer();
    if (reserved == name) throw const NameReserved();
    this.name = name;
  }

  /// The name the service keeps for itself.
  DisplayName? reserved;

  @override
  Future<({DeckSubject? subject})?> subjectOf(DeckId deck) async {
    _answer();
    return narrows ? (subject: subjects[deck]) : null;
  }

  @override
  Future<void> setSubject(DeckId deck, DeckSubject subject) async {
    _answer();
    subjects[deck] = subject;
  }

  @override
  Future<Screening> writeVisibility(
    Deck deck,
    DeckVisibility visibility, {
    String? description,
    DeckSubject? subject,
    required DateTime at,
  }) async {
    _answer();
    writes.add((
      deck: deck,
      visibility: visibility,
      description: description,
      subject: subject,
    ));
    if (subject != null) subjects[deck.id] = subject;
    await hold?.future;
    return switch (visibility) {
      PublicDeck() => screening,
      PrivateDeck() => const Screening(DeckPublication.private),
      CheckingDeck() ||
      HeldDeck() ||
      RefusedDeck() => throw ArgumentError('a state is no request'),
    };
  }
}
