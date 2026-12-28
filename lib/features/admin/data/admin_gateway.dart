import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../routes/domain/route_models.dart';
import '../domain/admin_models.dart';

/// Erro com a mensagem pronta para a tela.
class AdminFailure implements Exception {
  const AdminFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Texto do erro de uma chamada ao servidor, para a administradora.
String describeAdminError(Object error) {
  if (error is AdminFailure) return error.message;
  if (error is PostgrestException) {
    final code = error.code ?? '';
    if (code == '42501') {
      return 'O servidor recusou: sem permissão para esta ação.';
    }
    if (code == '23505') return 'Já existe um registro com esses dados.';
    if (code.startsWith('23') || code == 'P0001' || code == '22023') {
      return 'O servidor recusou os dados: ${error.message}';
    }
    return 'Erro do servidor ($code): ${error.message}';
  }
  if (error is FunctionException) {
    final details = error.details;
    if (details is Map && details['error'] is String) {
      return details['error'] as String;
    }
    if (error.status == 404) {
      return 'A função do servidor ainda não foi publicada (veja '
          'supabase/README.md). Enquanto isso, crie o vendedor pelo painel '
          'do Supabase (plano B).';
    }
    return 'A função do servidor falhou (${error.status}).';
  }
  if (error is AuthException) return 'Sessão inválida. Entre de novo.';
  return 'Sem conexão com o servidor. Confira a internet.';
}

/// Filtro da lista de pedidos.
class OrderFilter {
  const OrderFilter({this.sellerId, this.clientId, this.from, this.to});

  final String? sellerId;
  final String? clientId;

  /// Dias inteiros, hora local, inclusive.
  final DateTime? from;
  final DateTime? to;

  @override
  bool operator ==(Object other) =>
      other is OrderFilter &&
      other.sellerId == sellerId &&
      other.clientId == clientId &&
      other.from == from &&
      other.to == to;

  @override
  int get hashCode => Object.hash(sellerId, clientId, from, to);
}

/// Tudo o que a área da administradora lê e grava no servidor. Online: toda
/// falha vira exceção, mostrada com [describeAdminError].
abstract interface class AdminGateway {
  Future<List<TeamMember>> team();
  Future<void> updateSeller(
    String id, {
    required String name,
    required bool active,
  });

  /// Cria o usuário e o perfil de vendedor (Edge Function `create-seller`).
  Future<String> createSeller({
    required String name,
    required String email,
    required String password,
  });

  /// Pedidos não excluídos, do mais novo para o mais antigo.
  Future<List<AdminOrder>> orders(OrderFilter filter);
  Future<AdminOrder> order(String id);

  /// Itens ativos do pedido, na ordem em que foram incluídos.
  Future<List<AdminOrderItem>> orderItems(String orderId);

  /// Pedido e itens numa transação (`admin_save_order`); sobe a revisão.
  Future<void> saveOrder(AdminOrder order, List<AdminOrderItem> items);

  /// Troca o cliente do pedido (do mesmo vendedor); sobe a revisão.
  Future<void> reassignOrder(String orderId, String clientId);

  /// Clientes não excluídos.
  Future<List<AdminClient>> clients();
  Future<void> createClient(AdminClient client);
  Future<void> updateClient(AdminClient client);
  Future<void> setClientStatus(String id, ClientStatus status);
  Future<void> mergeClients(String sourceId, String targetId);

  Future<List<AdminCategory>> categories();
  Future<void> saveCategory(AdminCategory category);
  Future<List<AdminProduct>> products();
  Future<void> saveProduct(AdminProduct product);

  /// Rotas e paradas não excluídas do vendedor.
  Future<List<SalesRoute>> routes(String sellerId);
  Future<List<RouteStop>> routeStops(String sellerId);
  Future<void> saveRoute(SalesRoute route);

  /// Grava várias paradas numa só chamada.
  Future<void> saveStops(List<RouteStop> stops);

  /// Histórico das rotas do vendedor, do mais novo para o mais antigo.
  Future<List<RouteChange>> routeChanges(String sellerId);

  Future<List<SellerGoal>> goals();
  Future<void> saveGoal(SellerGoal goal);
}

/// Usado quando o app foi gerado sem `config/supabase.json`.
class UnconfiguredAdminGateway implements AdminGateway {
  const UnconfiguredAdminGateway();

  static Future<T> _fail<T>() => Future.error(
    const AdminFailure('O app foi gerado sem a configuração do servidor.'),
  );

  @override
  Future<List<TeamMember>> team() => _fail();
  @override
  Future<void> updateSeller(
    String id, {
    required String name,
    required bool active,
  }) => _fail();
  @override
  Future<String> createSeller({
    required String name,
    required String email,
    required String password,
  }) => _fail();
  @override
  Future<List<AdminOrder>> orders(OrderFilter filter) => _fail();
  @override
  Future<AdminOrder> order(String id) => _fail();
  @override
  Future<List<AdminOrderItem>> orderItems(String orderId) => _fail();
  @override
  Future<void> saveOrder(AdminOrder order, List<AdminOrderItem> items) =>
      _fail();
  @override
  Future<void> reassignOrder(String orderId, String clientId) => _fail();
  @override
  Future<List<AdminClient>> clients() => _fail();
  @override
  Future<void> createClient(AdminClient client) => _fail();
  @override
  Future<void> updateClient(AdminClient client) => _fail();
  @override
  Future<void> setClientStatus(String id, ClientStatus status) => _fail();
  @override
  Future<void> mergeClients(String sourceId, String targetId) => _fail();
  @override
  Future<List<AdminCategory>> categories() => _fail();
  @override
  Future<void> saveCategory(AdminCategory category) => _fail();
  @override
  Future<List<AdminProduct>> products() => _fail();
  @override
  Future<void> saveProduct(AdminProduct product) => _fail();
  @override
  Future<List<SalesRoute>> routes(String sellerId) => _fail();
  @override
  Future<List<RouteStop>> routeStops(String sellerId) => _fail();
  @override
  Future<void> saveRoute(SalesRoute route) => _fail();
  @override
  Future<void> saveStops(List<RouteStop> stops) => _fail();
  @override
  Future<List<RouteChange>> routeChanges(String sellerId) => _fail();
  @override
  Future<List<SellerGoal>> goals() => _fail();
  @override
  Future<void> saveGoal(SellerGoal goal) => _fail();
}

/// [AdminGateway] sobre o Supabase. O RLS do servidor decide o que passa.
class SupabaseAdminGateway implements AdminGateway {
  SupabaseAdminGateway(this._client);

  final SupabaseClient _client;

  static const _timeout = Duration(seconds: 30);
  static const _page = 1000;

  List<Map<String, Object?>> _rows(List<dynamic> rows) =>
      rows.cast<Map<String, Object?>>();

  /// Lê todas as páginas de uma consulta (o servidor devolve até 1000).
  Future<List<Map<String, Object?>>> _all(
    PostgrestTransformBuilder<List<Map<String, dynamic>>> Function() query,
  ) async {
    final all = <Map<String, Object?>>[];
    for (var from = 0; ; from += _page) {
      final rows = await query()
          .range(from, from + _page - 1)
          .timeout(_timeout);
      all.addAll(_rows(rows));
      if (rows.length < _page) return all;
    }
  }

  @override
  Future<List<TeamMember>> team() async {
    final rows = await _client
        .from('profiles')
        .select('id, name, role, active, email, avatar_path, updated_at')
        .isFilter('deleted_at', null)
        .order('name')
        .timeout(_timeout);
    return _rows(rows).map(TeamMember.fromRow).toList();
  }

  @override
  Future<void> updateSeller(
    String id, {
    required String name,
    required bool active,
  }) async {
    await _client
        .rpc<void>(
          'admin_update_seller',
          params: {'p_id': id, 'p_name': name, 'p_active': active},
        )
        .timeout(_timeout);
  }

  @override
  Future<String> createSeller({
    required String name,
    required String email,
    required String password,
  }) async {
    final response = await _client.functions
        .invoke(
          'create-seller',
          body: {'name': name, 'email': email, 'password': password},
        )
        .timeout(_timeout);
    final data = response.data;
    if (data is Map && data['id'] is String) return data['id'] as String;
    throw const AdminFailure('Resposta inesperada da função create-seller.');
  }

  @override
  Future<List<AdminOrder>> orders(OrderFilter filter) async {
    final rows = await _all(() {
      var query = _client.from('orders').select().isFilter('deleted_at', null);
      if (filter.sellerId != null) {
        query = query.eq('seller_id', filter.sellerId!);
      }
      if (filter.clientId != null) {
        query = query.eq('client_id', filter.clientId!);
      }
      final from = filter.from;
      if (from != null) {
        query = query.gte(
          'ordered_at',
          DateTime(from.year, from.month, from.day).toUtc().toIso8601String(),
        );
      }
      final to = filter.to;
      if (to != null) {
        query = query.lt(
          'ordered_at',
          DateTime(to.year, to.month, to.day + 1).toUtc().toIso8601String(),
        );
      }
      return query
          .order('ordered_at', ascending: false)
          .order('number', ascending: false);
    });
    return rows.map(AdminOrder.fromRow).toList();
  }

  @override
  Future<AdminOrder> order(String id) async {
    final row = await _client
        .from('orders')
        .select()
        .eq('id', id)
        .single()
        .timeout(_timeout);
    return AdminOrder.fromRow(row);
  }

  @override
  Future<List<AdminOrderItem>> orderItems(String orderId) async {
    final rows = await _client
        .from('order_items')
        .select()
        .eq('order_id', orderId)
        .isFilter('deleted_at', null)
        .order('created_at')
        .order('id')
        .timeout(_timeout);
    return _rows(rows).map(AdminOrderItem.fromRow).toList();
  }

  @override
  Future<void> saveOrder(AdminOrder order, List<AdminOrderItem> items) async {
    await _client
        .rpc<void>(
          'admin_save_order',
          params: {
            'p_order': order.toEditRow(),
            'p_items': [for (final i in items) i.toRow()],
          },
        )
        .timeout(_timeout);
  }

  @override
  Future<void> reassignOrder(String orderId, String clientId) async {
    await _client
        .from('orders')
        .update({
          'client_id': clientId,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', orderId)
        .timeout(_timeout);
  }

  @override
  Future<List<AdminClient>> clients() async {
    final rows = await _all(
      () => _client
          .from('clients')
          .select()
          .isFilter('deleted_at', null)
          .order('business_name'),
    );
    return rows.map(AdminClient.fromRow).toList();
  }

  @override
  Future<void> createClient(AdminClient client) async {
    await _client.from('clients').insert(client.toRow()).timeout(_timeout);
  }

  @override
  Future<void> updateClient(AdminClient client) async {
    final row = client.toRow()..remove('protocol');
    await _client
        .from('clients')
        .update(row)
        .eq('id', client.id)
        .timeout(_timeout);
  }

  @override
  Future<void> setClientStatus(String id, ClientStatus status) async {
    await _client
        .from('clients')
        .update({
          'status': status.name,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', id)
        .timeout(_timeout);
  }

  @override
  Future<void> mergeClients(String sourceId, String targetId) async {
    await _client
        .rpc<void>(
          'merge_clients',
          params: {'p_source': sourceId, 'p_target': targetId},
        )
        .timeout(_timeout);
  }

  @override
  Future<List<AdminCategory>> categories() async {
    final rows = await _client
        .from('categories')
        .select()
        .order('sort_order')
        .order('name')
        .timeout(_timeout);
    return _rows(rows).map(AdminCategory.fromRow).toList();
  }

  @override
  Future<void> saveCategory(AdminCategory category) async {
    await _client
        .from('categories')
        .upsert(category.toRow(), onConflict: 'id')
        .timeout(_timeout);
  }

  @override
  Future<List<AdminProduct>> products() async {
    final rows = await _all(
      () => _client
          .from('products')
          .select()
          .isFilter('deleted_at', null)
          .order('name'),
    );
    return rows.map(AdminProduct.fromRow).toList();
  }

  @override
  Future<void> saveProduct(AdminProduct product) async {
    await _client
        .from('products')
        .upsert(product.toRow(), onConflict: 'id')
        .timeout(_timeout);
  }

  @override
  Future<List<SalesRoute>> routes(String sellerId) async {
    final rows = await _client
        .from('routes')
        .select()
        .eq('seller_id', sellerId)
        .isFilter('deleted_at', null)
        .order('weekday')
        .timeout(_timeout);
    return _rows(rows).map(SalesRoute.fromRow).toList();
  }

  @override
  Future<List<RouteStop>> routeStops(String sellerId) async {
    final rows = await _all(
      () => _client
          .from('route_stops')
          .select()
          .eq('seller_id', sellerId)
          .isFilter('deleted_at', null)
          .order('position'),
    );
    return rows.map(RouteStop.fromRow).toList();
  }

  @override
  Future<void> saveRoute(SalesRoute route) async {
    await _client
        .from('routes')
        .upsert(route.toRow(), onConflict: 'id')
        .timeout(_timeout);
  }

  @override
  Future<void> saveStops(List<RouteStop> stops) async {
    if (stops.isEmpty) return;
    await _client
        .from('route_stops')
        .upsert([for (final s in stops) s.toRow()], onConflict: 'id')
        .timeout(_timeout);
  }

  @override
  Future<List<RouteChange>> routeChanges(String sellerId) async {
    final rows = await _client
        .from('route_changes')
        .select()
        .eq('seller_id', sellerId)
        .order('created_at', ascending: false)
        .limit(200)
        .timeout(_timeout);
    return _rows(rows).map(RouteChange.fromRow).toList();
  }

  @override
  Future<List<SellerGoal>> goals() async {
    final rows = await _client
        .from('seller_goals')
        .select()
        .isFilter('deleted_at', null)
        .timeout(_timeout);
    return _rows(rows).map(SellerGoal.fromRow).toList();
  }

  @override
  Future<void> saveGoal(SellerGoal goal) async {
    await _client
        .from('seller_goals')
        .upsert(goal.toRow(), onConflict: 'id')
        .timeout(_timeout);
  }
}

/// Servidor da área da administradora. O `main` troca pelo Supabase quando há
/// configuração; os testes trocam por um falso.
final adminGatewayProvider = Provider<AdminGateway>(
  (ref) => const UnconfiguredAdminGateway(),
);
