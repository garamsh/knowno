import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:knowno/account/account.dart';
import 'package:knowno/assistant/assistant.dart';
import 'package:knowno/assistant/src/assistant_controller.dart';
import 'package:knowno/assistant/src/conversation.dart';
import 'package:knowno/assistant/src/protocol.dart';
import 'package:knowno/assistant/src/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../account/fake_account_data.dart';
import '../account/fake_account_service.dart';
import 'fakes.dart';

const _bob = UserId('00000000-0000-4000-8000-00000000000b');

final _stored = {
  'assistant.conversation': Conversation(
    turns: [
      const UserTurn(id: 'u1', text: '영단어 만들어 줘'),
      AssistantTurn(
        id: 'a1',
        ending: Ending.ok,
        proposals: [
          ShownProposal.of(
            proposalOf(
              groups: [
                ('Unit 1', CardForm.senses, [('apple', '사과')]),
              ],
            ),
          ),
        ],
      ),
    ],
  ).encode(),
  'assistant.draft': '다음엔',
};

ProviderContainer _open(
  FakeAccountService account,
  SharedPreferencesWithCache storage, [
  FakeAssistantClient? client,
]) {
  final container = ProviderContainer(
    overrides: [
      accountServiceProvider.overrideWithValue(account),
      assistantClientProvider.overrideWithValue(
        client ?? FakeAssistantClient(),
      ),
      assistantStorageProvider.overrideWithValue(storage),
    ],
  );
  addTearDown(container.dispose);
  // 홈 listens to the cards ready, whoever is signed in.
  container.listen(assistantReadyCardsProvider, (_, _) {});
  return container;
}

/// What the device itself keeps of a conversation, past [storage]'s cache.
Future<Set<String>> _kept(SharedPreferencesWithCache storage) async {
  await storage.reloadCache();
  return storage.keys.where((key) => key != 'assistant.owner').toSet();
}

Conversation _shown(ProviderContainer container) =>
    container.read(assistantProvider).conversation;

void main() {
  testWidgets('forgets the conversation when the account signs in is another', (
    tester,
  ) async {
    final account = FakeAccountService(ada);
    final storage = await openAssistantStorage(tester, _stored);
    final container = _open(account, storage);
    expect(container.read(assistantReadyCardsProvider), 1);

    await account.signOut();
    await tester.pump();
    expect(_shown(container).turns, isEmpty);
    expect(container.read(assistantReadyCardsProvider), 0);

    account.userId = _bob;
    await account.signInWithGoogle();
    await tester.pump();
    expect(_shown(container).turns, isEmpty);
    expect(_shown(container).draft, isEmpty);
    expect(await _kept(storage), isEmpty);
    expect(storage.getString('assistant.owner'), _bob.value);
  });

  testWidgets(
    'keeps the conversation over a session that ended for the same account',
    (tester) async {
      final account = FakeAccountService(ada);
      final storage = await openAssistantStorage(tester, _stored);
      final container = _open(account, storage);

      await account.signOut();
      await tester.pump();
      expect(_shown(container).turns, isEmpty);
      expect(await _kept(storage), _stored.keys.toSet());

      await account.signInWithGoogle();
      await tester.pump();
      expect(_shown(container).turns, hasLength(2));
      expect(_shown(container).draft, '다음엔');
      expect(container.read(assistantReadyCardsProvider), 1);
    },
  );

  group('a conversation kept with no account named', () {
    Future<SharedPreferencesWithCache> unnamed(WidgetTester tester) async {
      final storage = await openAssistantStorage(tester, _stored);
      await storage.remove('assistant.owner');
      return storage;
    }

    /// The turns and the draft [storage] sets aside; null when it does not.
    Map<String, Object?>? aside(SharedPreferencesWithCache storage) =>
        switch (storage.getString('assistant.unclaimed')) {
          final text? => jsonDecode(text) as Map<String, Object?>,
          null => null,
        };
    final whole = {
      'conversation': _stored['assistant.conversation'],
      'draft': _stored['assistant.draft'],
    };

    testWidgets('is read as no one\'s, then as its account\'s', (tester) async {
      final storage = await unnamed(tester);
      final container = _open(FakeAccountService(ada), storage);
      expect(_shown(container).turns, isEmpty);
      final chat = container.read(assistantProvider.notifier);
      expect(chat.unnamedDecks, isEmpty);

      chat.settleUnnamed(own: true);
      expect(_shown(container).turns, hasLength(2));
      expect(_shown(container).draft, '다음엔');
      expect(storage.getString('assistant.owner'), ada.userId.value);
      expect(chat.unnamedDecks, isNull);
    });

    testWidgets('is set aside whole where it is another\'s, or once a new '
        'conversation begins', (tester) async {
      for (final settle in <void Function(AssistantController)>[
        (chat) => chat.settleUnnamed(own: false),
        (chat) => chat.setDraft('새 말'),
      ]) {
        final storage = await unnamed(tester);
        final container = _open(FakeAccountService(ada), storage);
        final chat = container.read(assistantProvider.notifier);
        // Control: an empty draft begins none.
        chat.setDraft('');
        expect(aside(storage), isNull);

        settle(chat);
        await tester.pump();
        expect(aside(storage), whole);
        expect(_shown(container).turns, isEmpty);
        expect(storage.getString('assistant.owner'), ada.userId.value);
      }
    });

    testWidgets('is set aside by a sign-out, not deleted, and is not the next '
        'account\'s', (tester) async {
      for (final signedOut
          in <Future<void> Function(SharedPreferencesWithCache)>[
            setAsideUnnamedConversation,
            (storage) =>
                AccountDataWithConversation(FakeAccountData(), storage).clear(),
          ]) {
        final storage = await unnamed(tester);
        await signedOut(storage);
        expect(aside(storage), whole);
        final container = _open(FakeAccountService(ada), storage);
        expect(_shown(container).turns, isEmpty);
        expect(container.read(assistantProvider.notifier).unnamedDecks, isNull);
      }
    });
  });

  testWidgets(
    'clears the conversation with the account\'s rows, and a reply under way '
    'writes none back',
    (tester) async {
      final feed = StreamController<AssistantEvent>();
      final account = FakeAccountService(ada);
      final storage = await openAssistantStorage(tester, _stored);
      final container = _open(
        account,
        storage,
        FakeAssistantClient(scripts: [streaming(feed)]),
      );
      final chat = container.read(assistantProvider.notifier);
      expect(await chat.send('더 만들어 줘'), isTrue);
      await tester.pump();
      feed.add(const TextDelta('좋아요'));
      await tester.pump();

      final synced = FakeAccountData();
      final data = AccountDataWithConversation(synced, storage);
      expect(await data.push(), isTrue);
      await account.signOut();
      await data.clear();
      chat.setDraft('쓰던 말');
      await tester.pumpAndSettle();

      expect(synced.clears, 1);
      expect(await _kept(storage), isEmpty);

      // The same account's return finds nothing either.
      await account.signInWithGoogle();
      await tester.pump();
      expect(_shown(container).turns, isEmpty);
      expect(_shown(container).draft, isEmpty);
    },
  );

  testWidgets('clears the conversation when the rows cannot be cleared', (
    tester,
  ) async {
    final storage = await openAssistantStorage(tester, _stored);
    final synced = FakeAccountData()
      ..clearFailure = AccountDataNotCleared(Exception('disk'));
    await expectLater(
      AccountDataWithConversation(synced, storage).clear(),
      throwsA(isA<AccountDataNotCleared>()),
    );
    expect(await _kept(storage), isEmpty);
  });

  testWidgets(
    'a message whose photos were uploading joins no other account\'s chat',
    (tester) async {
      final uploading = Completer<void>();
      final account = FakeAccountService(ada);
      final storage = await openAssistantStorage(tester);
      final client = _HeldUpload(uploading.future);
      final container = _open(account, storage, client);
      final sent = container
          .read(assistantProvider.notifier)
          .send('사진', photos: [Uint8List(1)]);
      await tester.pump();

      await account.signOut();
      account.userId = _bob;
      await account.signInWithGoogle();
      await tester.pump();
      expect(_shown(container).turns, isEmpty);
      uploading.complete();
      expect(await sent, isFalse);
      expect(client.uploaded, hasLength(1));
      expect(_shown(container).turns, isEmpty);
      expect(client.sent, isEmpty);
    },
  );
}

/// An assistant whose photo uploads wait for [held].
final class _HeldUpload extends FakeAssistantClient {
  _HeldUpload(this.held);

  final Future<void> held;

  @override
  Future<bool> uploadPhoto(String photoId, Uint8List bytes) async {
    await held;
    return super.uploadPhoto(photoId, bytes);
  }
}
