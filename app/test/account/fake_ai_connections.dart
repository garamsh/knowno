import 'dart:async';

import 'package:knowno/account/account.dart';

/// An OAuth grant list a test holds: [connections] until [revoke] takes one.
final class FakeAiConnections implements AiConnectionsServer {
  FakeAiConnections([List<AiConnection> connections = const []])
    : connections = [...connections];

  List<AiConnection> connections;
  var reads = 0;
  var listFails = false;
  var revokeFails = false;
  final revoked = <String>[];

  /// Holds a revoke until it completes.
  Completer<void>? revoking;

  @override
  Future<List<AiConnection>> list() async {
    reads++;
    if (listFails) throw Exception('offline');
    return [...connections];
  }

  @override
  Future<void> revoke(String clientId) async {
    await revoking?.future;
    if (revokeFails) throw Exception('offline');
    revoked.add(clientId);
    connections.removeWhere((one) => one.clientId == clientId);
  }
}

AiConnection connection(String clientId, String name) =>
    (clientId: clientId, name: name, grantedAt: DateTime(2027, 1, 1));
