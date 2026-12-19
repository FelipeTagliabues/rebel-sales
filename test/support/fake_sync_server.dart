import 'package:rebel_sales/core/sync/sync_gateway.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

/// Servidor falso do envio, em memória. Reproduz o que importa do servidor
/// real: gravação pelo id (reenviar não duplica), pedido com itens tudo ou
/// nada, `conflict` para pedido já editado e chave estrangeira do cliente.
class FakeSyncServer implements SyncGateway {
  final clients = <String, Map<String, Object?>>{};
  final orders = <String, Map<String, Object?>>{};
  final items = <String, Map<String, Object?>>{};

  /// Pedidos que a administradora já editou.
  final adminEdited = <String>{};

  /// Chamadas recebidas, na ordem: `client:<id>` ou `order:<id>`.
  final calls = <String>[];

  /// Erro lançado antes de gravar, uma vez por item da lista.
  final failBefore = <Object>[];

  /// Quantas respostas perder: grava e depois lança erro de rede.
  int loseResponses = 0;

  /// Roda no meio da chamada (já recebida, ainda sem gravar). Serve para
  /// simular o vendedor mexendo no registro durante o envio.
  Future<void> Function(String call)? onReceive;

  Exception get networkDown => Exception('sem rede');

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
  Future<void> upsertClient(Map<String, Object?> row) async {
    await _receive('client:${row['id']}');
    clients[row['id']! as String] = Map.of(row);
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
    orders[id] = Map.of(order);
    for (final item in orderItems) {
      items[item['id']! as String] = Map.of(item);
    }
    _maybeLoseResponse();
    return SubmitOutcome.applied;
  }
}
