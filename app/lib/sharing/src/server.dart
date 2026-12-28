import '../../account/account.dart';
import '../../deck/deck.dart';
import 'model.dart';

/// The server's public decks, profiles, reports and blocks, for the signed-in
/// user.
///
/// Every method throws a [SharingFailure] on an expected failure.
abstract interface class SharingServer {
  /// The public decks the user may browse whose name or description holds
  /// [search], ignoring case, and that are of [subject] when it is given, in
  /// [sort] order, up to [limit] after the first [offset]. Decks of users the
  /// user blocked are absent.
  Future<PublicDeckPage> listDecks({
    required String search,
    required BrowseSort sort,
    required DeckSubject? subject,
    required int offset,
    required int limit,
  });

  /// The live cards of the public deck [deck], oldest first, up to [limit];
  /// all of them without one.
  Future<List<PublicCard>> listCards(DeckId deck, {int? limit});

  /// Records a copy of [deck]; false when it is no longer public.
  Future<bool> recordCopy(DeckId deck);

  Future<ReportOutcome> report(DeckId deck, ReportReason reason);

  /// Reports a card a model made, sending what its two sides hold: the card
  /// need not be saved anywhere.
  Future<void> reportCard(
    ReportReason reason, {
    required List<Content> front,
    required List<Content> back,
  });

  /// What an AI did to the user's own [deck]: [AiHidden] while its action
  /// hides the note, null when none does.
  Future<AiHidden?> aiHidden(DeckId deck);

  /// Appeals the AI's hiding of the user's own [deck], once per action.
  Future<AppealOutcome> appeal(DeckId deck);

  /// Leaves [user]'s decks out of the user's listing from now on.
  Future<void> block(UserId user);

  /// The user's display name, or null before the first publish.
  Future<DisplayName?> displayName();

  /// Throws [NameReserved] for the service's own name.
  Future<void> setDisplayName(DisplayName name);

  /// The subject the user's own [deck] holds; null itself where the server
  /// keeps none, being of before migration 098000.
  Future<({DeckSubject? subject})?> subjectOf(DeckId deck);

  /// Writes the subject alone, which leaves a public deck public.
  Future<void> setSubject(DeckId deck, DeckSubject subject);

  /// Writes [deck]'s visibility to the server as an edit made [at], creating
  /// the deck's row there when sync has not pushed it yet. A [PublicDeck]
  /// takes [description] and [subject], a null one leaving the deck's as it
  /// is, and is asked of the server's screening, which
  /// answers before this returns with where it has the note: public,
  /// checking, held or refused. A private one keeps the description it had
  /// and answers [DeckPublication.private]. A state the server answers
  /// ([CheckingDeck], [HeldDeck], [RefusedDeck]) is no request.
  Future<Screening> writeVisibility(
    Deck deck,
    DeckVisibility visibility, {
    String? description,
    DeckSubject? subject,
    required DateTime at,
  });
}
