import 'package:supabase_flutter/supabase_flutter.dart';

/// Resposta de `submit_order`.
enum SubmitOutcome {
  /// O pedido do servidor agora é igual ao enviado.
  applied,

  /// A administradora já mexeu no pedido: nada foi gravado, vale a versão do
  /// servidor.
  conflict,
}

/// Conversa com o servidor no envio. Qualquer erro de requisição sobe como
/// exceção; quem classifica é `classifySendError`.
abstract interface class SyncGateway {
  /// Grava o cliente pelo id (upsert): reenviar nunca duplica.
  Future<void> upsertClient(Map<String, Object?> row);

  /// Envia o pedido com todos os itens numa única chamada, tudo ou nada.
  Future<SubmitOutcome> submitOrder(
    Map<String, Object?> order,
    List<Map<String, Object?>> items,
  );
}

/// Usado quando o app foi gerado sem `config/supabase.json`.
class UnconfiguredSyncGateway implements SyncGateway {
  const UnconfiguredSyncGateway();

  @override
  Future<void> upsertClient(Map<String, Object?> row) =>
      Future.error(StateError('Servidor não configurado.'));

  @override
  Future<SubmitOutcome> submitOrder(
    Map<String, Object?> order,
    List<Map<String, Object?>> items,
  ) => Future.error(StateError('Servidor não configurado.'));
}

/// [SyncGateway] sobre o Supabase.
class SupabaseSyncGateway implements SyncGateway {
  SupabaseSyncGateway(this._client);

  final SupabaseClient _client;

  static const _timeout = Duration(seconds: 30);

  @override
  Future<void> upsertClient(Map<String, Object?> row) async {
    await _client
        .from('clients')
        .upsert(row, onConflict: 'id')
        .timeout(_timeout);
  }

  @override
  Future<SubmitOutcome> submitOrder(
    Map<String, Object?> order,
    List<Map<String, Object?>> items,
  ) async {
    final result = await _client
        .rpc<String>(
          'submit_order',
          params: {'p_order': order, 'p_items': items},
        )
        .timeout(_timeout);
    return switch (result) {
      'applied' => SubmitOutcome.applied,
      'conflict' => SubmitOutcome.conflict,
      _ => throw StateError('Resposta inesperada do servidor: $result'),
    };
  }
}
