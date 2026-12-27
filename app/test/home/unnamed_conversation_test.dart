import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/account/account.dart';
import 'package:knowno/assistant/assistant.dart';
import 'package:knowno/assistant/src/conversation.dart';
import 'package:knowno/deck/deck.dart';
import 'package:knowno/home/src/unnamed_conversation.dart';
import 'package:knowno/sync/sync.dart';

import '../account/fake_account_service.dart';
import '../assistant/fakes.dart';

/// Decks whose rows the device holds: [known], and [pulled] once sync ran.
final class _Decks extends Fake implements DeckRepository {
  _Decks(this.known);

  final Set<String> known;

  @override
  Future<bool> knowsDecks(Set<DeckId> ids) async =>
      ids.every((id) => known.contains(id.value));
}

/// A sync that ends as [end], bringing [pulled] to [decks].
final class _Sync extends Fake implements SyncController {
  _Sync(this.decks, this.pulled, this.end);

  final _Decks decks;
  final Set<String> pulled;
  final SyncStatus end;
  var runs = 0;

  @override
  final status = ValueNotifier<SyncStatus>(const SyncIdle());

  @override
  Future<void> sync() async {
    runs++;
    decks.known.addAll(pulled);
    status.value = end;
  }
}

void main() {
  final offline = SyncInterrupted(SyncOffline(Exception('offline')));
  for (final (name, known, pulled, end, runs, shown, aside) in [
    (
      'is the account\'s where the device holds its notes',
      {'d1'},
      <String>{},
      const Synced(),
      0,
      1,
      false,
    ),
    (
      'is the account\'s where sync brings its notes',
      <String>{},
      {'d1'},
      const Synced(),
      1,
      1,
      false,
    ),
    (
      'is set aside where the account never had its note',
      <String>{},
      <String>{},
      const Synced(),
      1,
      0,
      true,
    ),
    (
      'waits where sync cannot tell',
      <String>{},
      <String>{},
      offline,
      1,
      0,
      false,
    ),
  ]) {
    testWidgets('a conversation kept with no account named $name', (
      tester,
    ) async {
      final storage = await openAssistantStorage(tester, {
        'assistant.conversation': const Conversation(
          turns: [ContextTurn(id: 'c1', deckId: 'd1', text: '영단어')],
        ).encode(),
      });
      await storage.remove('assistant.owner');
      final decks = _Decks({...known});
      final sync = _Sync(decks, pulled, end);
      late WidgetRef ref;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            accountServiceProvider.overrideWithValue(FakeAccountService(ada)),
            assistantClientProvider.overrideWithValue(FakeAssistantClient()),
            assistantStorageProvider.overrideWithValue(storage),
            deckRepositoryProvider.overrideWithValue(decks),
            syncControllerProvider.overrideWithValue(sync),
          ],
          child: Consumer(
            builder: (context, r, _) {
              ref = r;
              return const SizedBox();
            },
          ),
        ),
      );
      await settleUnnamedConversation(ref);
      expect(sync.runs, runs);
      expect(ref.read(assistantProvider).conversation.turns, hasLength(shown));
      expect(storage.containsKey('assistant.unclaimed'), aside);
      // Waiting, it is still kept where it was.
      expect(
        storage.containsKey('assistant.conversation'),
        shown == 1 || !aside,
      );
    });
  }
}
