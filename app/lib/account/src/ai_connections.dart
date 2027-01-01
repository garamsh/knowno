import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The `mcp` Edge Function on the project's custom domain, which Claude and
/// ChatGPT connect to.
const mcpServerUrl = 'https://api.knowno.app/functions/v1/mcp';

/// The name Claude's add-connector window is filled in with.
const mcpConnectorName = '알아몰라';

/// Claude's add-connector window, filled in with the name and [mcpServerUrl].
final claudeConnectUrl = Uri.parse(
  'https://claude.ai/customize/connectors?modal=add-custom-connector'
  '&connectorName=${Uri.encodeComponent(mcpConnectorName)}'
  '&connectorUrl=${Uri.encodeComponent(mcpServerUrl)}',
);

/// Claude's connectors, where one is added by hand.
final claudeConnectorsUrl = Uri.parse('https://claude.ai/customize/connectors');

/// Where a computer opens AI 연결 for ChatGPT.
const webAppUrl = 'https://knowno.app';

/// An app the user allowed to use the account, by the name it registered.
typedef AiConnection = ({String clientId, String name, DateTime grantedAt});

extension AiConnectionKind on AiConnection {
  bool get isClaude => name.toLowerCase().contains('claude');

  bool get isChatGpt => name.toLowerCase().contains('chatgpt');
}

/// The sign-in server's list of the account's OAuth grants. Both calls throw
/// where the server does not answer.
abstract interface class AiConnectionsServer {
  Future<List<AiConnection>> list();

  Future<void> revoke(String clientId);
}

/// The server of a build with no account server: nothing is read.
final class UnavailableAiConnectionsServer implements AiConnectionsServer {
  const UnavailableAiConnectionsServer();

  @override
  Future<List<AiConnection>> list() =>
      Future.error(const AiConnectionsUnread());

  @override
  Future<void> revoke(String clientId) =>
      Future.error(const AiConnectionsUnread());
}

/// There is no account server to ask.
final class AiConnectionsUnread implements Exception {
  const AiConnectionsUnread();
}

/// The composition site overrides it with the server it connects.
final aiConnectionsServerProvider = Provider<AiConnectionsServer>(
  (ref) => const UnavailableAiConnectionsServer(),
);

/// The account's connections, read again each time a screen starts watching.
/// A failed read stays failed until the user asks again.
final aiConnectionsProvider = FutureProvider.autoDispose<List<AiConnection>>(
  (ref) => ref.watch(aiConnectionsServerProvider).list(),
  retry: (_, _) => null,
);

/// The names of the user's notes, which the things to say are made with. The
/// composition site overrides it with the decks' names.
final aiNoteNamesProvider = Provider.autoDispose<List<String>>(
  (ref) => const [],
);
