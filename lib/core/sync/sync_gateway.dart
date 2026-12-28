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
  /// Grava a linha de [table] pelo id (upsert): reenviar nunca duplica.
  /// Usado para clientes, rotas e paradas de rota.
  Future<void> upsertRow(String table, Map<String, Object?> row);

  /// Envia o pedido com todos os itens numa única chamada, tudo ou nada.
  Future<SubmitOutcome> submitOrder(
    Map<String, Object?> order,
    List<Map<String, Object?>> items,
  );

  /// Linhas de [table] gravadas desde [since] (`synced_at`, inclusive), em
  /// ordem de (`synced_at`, `id`), incluindo as excluídas. [after] continua
  /// depois da última linha da página anterior. Com [sellerId], só as linhas
  /// desse vendedor.
  Future<List<Map<String, Object?>>> fetchChanges(
    String table, {
    String? since,
    ({String syncedAt, String id})? after,
    int limit = 500,
    String? sellerId,
  });

  /// Linhas de [table] cujo [column] está em [values] (sem olhar `synced_at`).
  Future<List<Map<String, Object?>>> fetchWhereIn(
    String table,
    String column,
    List<String> values,
  );
}

/// Usado quando o app foi gerado sem `config/supabase.json`.
class UnconfiguredSyncGateway implements SyncGateway {
  const UnconfiguredSyncGateway();

  @override
  Future<void> upsertRow(String table, Map<String, Object?> row) =>
      Future.error(StateError('Servidor não configurado.'));

  @override
  Future<SubmitOutcome> submitOrder(
    Map<String, Object?> order,
    List<Map<String, Object?>> items,
  ) => Future.error(StateError('Servidor não configurado.'));

  @override
  Future<List<Map<String, Object?>>> fetchChanges(
    String table, {
    String? since,
    ({String syncedAt, String id})? after,
    int limit = 500,
    String? sellerId,
  }) => Future.error(StateError('Servidor não configurado.'));

  @override
  Future<List<Map<String, Object?>>> fetchWhereIn(
    String table,
    String column,
    List<String> values,
  ) => Future.error(StateError('Servidor não configurado.'));
}

/// [SyncGateway] sobre o Supabase.
class SupabaseSyncGateway implements SyncGateway {
  SupabaseSyncGateway(this._client);

  final SupabaseClient _client;

  static const _timeout = Duration(seconds: 30);

  @override
  Future<void> upsertRow(String table, Map<String, Object?> row) async {
    await _client
        .from(table)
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

  @override
  Future<List<Map<String, Object?>>> fetchChanges(
    String table, {
    String? since,
    ({String syncedAt, String id})? after,
    int limit = 500,
    String? sellerId,
  }) async {
    var query = _client.from(table).select();
    if (sellerId != null) query = query.eq('seller_id', sellerId);
    if (since != null) query = query.gte('synced_at', since);
    if (after != null) {
      final t = after.syncedAt;
      query = query.or(
        'synced_at.gt.$t,and(synced_at.eq.$t,id.gt.${after.id})',
      );
    }
    final rows = await query
        .order('synced_at', ascending: true)
        .order('id', ascending: true)
        .limit(limit)
        .timeout(_timeout);
    return rows.cast<Map<String, Object?>>();
  }

  @override
  Future<List<Map<String, Object?>>> fetchWhereIn(
    String table,
    String column,
    List<String> values,
  ) async {
    if (values.isEmpty) return const [];
    final rows = await _client
        .from(table)
        .select()
        .inFilter(column, values)
        .timeout(_timeout);
    return rows.cast<Map<String, Object?>>();
  }
}
