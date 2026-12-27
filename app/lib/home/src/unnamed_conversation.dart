import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../assistant/assistant.dart';
import '../../deck/deck.dart';
import '../../sync/sync.dart';

/// Settles whose the conversation is that an older build kept with no account
/// named: the signed-in account's, unless it names a note this account never
/// had. A note not on the device is looked for once sync has run, and where
/// that fails the conversation waits, unread, for the next open.
Future<void> settleUnnamedConversation(WidgetRef ref) async {
  if (ref.read(assistantClientProvider) == null) return;
  final chat = ref.read(assistantProvider.notifier);
  final named = chat.unnamedDecks;
  if (named == null) return;
  final ids = {for (final id in named) DeckId(id)};
  final decks = ref.read(deckRepositoryProvider);
  final sync = ref.read(syncControllerProvider);
  try {
    var own = await decks.knowsDecks(ids);
    if (!own) {
      await sync.sync();
      if (sync.status.value is! Synced &&
          sync.status.value is! SyncIncomplete) {
        return;
      }
      own = await decks.knowsDecks(ids);
    }
    if (ref.context.mounted) chat.settleUnnamed(own: own);
  } on DeckFailure {
    return;
  }
}
