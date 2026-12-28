import 'package:rebel_sales/core/sync/sync_gateway.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

/// Servidor falso do envio e do download, em memória. Reproduz o que importa
/// do servidor real: gravação pelo id (reenviar não duplica), pedido com
/// itens tudo ou nada, `conflict` para pedido já editado, chave estrangeira do
/// cliente e `synced_at` do relógio do servidor a cada gravação.
class FakeSyncServer implements SyncGateway {
  final tables = <String, Map<String, Map<String, Object?>>>{
    'categories': {},
    'products': {},
    'clients': {},
    'orders': {},
    'order_items': {},
    'routes': {},
    'route_stops': {},
  };

  Map<String, Map<String, Object?>> get clients => tables['clients']!;
  Map<String, Map<String, Object?>> get orders => tables['orders']!;
  Map<String, Map<String, Object?>> get items => tables['order_items']!;

  /// Relógio do servidor. Cada gravação o avança 1 segundo, a não ser que o
  /// teste o mexa.
  DateTime now = DateTime.utc(2026, 12, 19, 10);

  /// Pedidos que a administradora já editou.
  final adminEdited = <String>{};

  /// Chamadas recebidas, na ordem: `client:<id>` ou `order:<id>`.
  final calls = <String>[];

  /// Consultas de download recebidas: `<tabela>`.
  final fetches = <String>[];

  /// Erro lançado antes de gravar, uma vez por item da lista.
  final failBefore = <Object>[];

  /// Erro lançado nos downloads, enquanto não for nulo.
  Object? failFetch;

  /// Quantas respostas perder: grava e depois lança erro de rede.
  int loseResponses = 0;

  /// Roda no meio da chamada (já recebida, ainda sem gravar). Serve para
  /// simular o vendedor mexendo no registro durante o envio.
  Future<void> Function(String call)? onReceive;

  Exception get networkDown => Exception('sem rede');

  /// Grava a linha como o servidor: com `synced_at` novo.
  void put(String table, Map<String, Object?> row, {DateTime? syncedAt}) {
    final stamp = syncedAt ?? (now = now.add(const Duration(seconds: 1)));
    tables[table]![row['id']! as String] = {
      ...row,
      'synced_at': stamp.toUtc().toIso8601String(),
    };
  }

  /// A administradora edita o pedido: sobe a revisão e muda os campos.
  void adminEdit(
    String orderId, {
    Map<String, Object?> order = const {},
    List<Map<String, Object?>> itemChanges = const [],
  }) {
    final current = orders[orderId]!;
    put('orders', {
      ...current,
      ...order,
      'revision': (current['revision']! as int) + 1,
      'last_edited_by': 'admin-1',
    });
    for (final change in itemChanges) {
      put('order_items', {...items[change['id']]!, ...change});
    }
    adminEdited.add(orderId);
  }

  Future<void> _receive(String call) async {
    calls.add(call);
    await onReceive?.call(call);
    if (failBefore.isNotEmpty) throw failBefore.removeAt(0);
  }

  void _maybeLoseResponse() {
    if (loseResponses > 0) {
      loseResponses--;
      throw networkDown;
    }
  }

  @override
  Future<void> upsertRow(String table, Map<String, Object?> row) async {
    final id = row['id']! as String;
    final prefix = switch (table) {
      'clients' => 'client',
      'routes' => 'route',
      'route_stops' => 'stop',
      _ => table,
    };
    await _receive('$prefix:$id');
    if (table == 'clients') {
      // Como o gatilho do servidor: o vendedor não decide o status.
      final current = clients[id];
      put('clients', {
        ...row,
        'status': current?['status'] ?? 'pending',
        'merged_into': current?['merged_into'],
      });
    } else {
      if (table == 'route_stops' &&
          (!tables['routes']!.containsKey(row['route_id']) ||
              !clients.containsKey(row['client_id']))) {
        throw const PostgrestException(
          message: 'rota ou cliente não encontrado',
          code: '23503',
        );
      }
      put(table, row);
    }
    _maybeLoseResponse();
  }

  @override
  Future<SubmitOutcome> submitOrder(
    Map<String, Object?> order,
    List<Map<String, Object?>> orderItems,
  ) async {
    final id = order['id']! as String;
    await _receive('order:$id');
    if (!clients.containsKey(order['client_id'])) {
      throw const PostgrestException(
        message: 'cliente não encontrado',
        code: '23503',
      );
    }
    if (adminEdited.contains(id)) return SubmitOutcome.conflict;
    final active = orderItems.where((i) => i['deleted_at'] == null);
    final total = active.fold<int>(
      0,
      (sum, i) => sum + (i['quantity']! as int) * (i['price_cents']! as int),
    );
    if (total != order['total_cents']) {
      throw const PostgrestException(message: 'total errado', code: '23514');
    }
    // Tudo ou nada: só chega aqui depois de conferir.
    put('orders', {'revision': 0, 'last_edited_by': null, ...order});
    for (final item in orderItems) {
      put('order_items', item);
    }
    _maybeLoseResponse();
    return SubmitOutcome.applied;
  }

  @override
  Future<List<Map<String, Object?>>> fetchChanges(
    String table, {
    String? since,
    ({String syncedAt, String id})? after,
    int limit = 500,
    String? sellerId,
  }) async {
    fetches.add(table);
    if (failFetch != null) throw failFetch!;
    final from = since == null ? null : DateTime.parse(since);
    final cursor = after == null ? null : DateTime.parse(after.syncedAt);
    final rows =
        tables[table]!.values.where((row) {
          if (sellerId != null && row['seller_id'] != sellerId) return false;
          final at = DateTime.parse(row['synced_at']! as String);
          if (from != null && at.isBefore(from)) return false;
          if (cursor != null) {
            final id = row['id']! as String;
            if (at.isBefore(cursor)) return false;
            if (at.isAtSameMomentAs(cursor) && id.compareTo(after!.id) <= 0) {
              return false;
            }
          }
          return true;
        }).toList()..sort((a, b) {
          final byTime = DateTime.parse(a['synced_at']! as String)
              .compareTo(DateTime.parse(b['synced_at']! as String));
          return byTime != 0
              ? byTime
              : (a['id']! as String).compareTo(b['id']! as String);
        });
    return rows.take(limit).map(Map.of).toList();
  }

  @override
  Future<List<Map<String, Object?>>> fetchWhereIn(
    String table,
    String column,
    List<String> values,
  ) async {
    fetches.add('$table:ids');
    if (failFetch != null) throw failFetch!;
    return [
      for (final row in tables[table]!.values)
        if (values.contains(row[column])) Map.of(row),
    ];
  }
}
