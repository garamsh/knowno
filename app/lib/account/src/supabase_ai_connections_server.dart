import 'package:supabase_flutter/supabase_flutter.dart';

import 'ai_connections.dart';

/// [AiConnectionsServer] over Supabase Auth's OAuth grants.
final class SupabaseAiConnectionsServer implements AiConnectionsServer {
  const SupabaseAiConnectionsServer(this._auth);

  SupabaseAiConnectionsServer.of(SupabaseClient client) : _auth = client.auth;

  final GoTrueClient _auth;

  @override
  Future<List<AiConnection>> list() async => [
    for (final grant in await _auth.oauth.listGrants())
      (
        clientId: grant.client.clientId,
        name: grant.client.clientName ?? grant.client.clientId,
        grantedAt: grant.grantedAt.toLocal(),
      ),
  ];

  @override
  Future<void> revoke(String clientId) => _auth.oauth.revokeGrant(clientId);
}
