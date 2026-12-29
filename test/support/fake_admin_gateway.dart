import 'package:rebel_sales/features/admin/data/admin_gateway.dart';
import 'package:rebel_sales/features/admin/domain/admin_models.dart';
import 'package:rebel_sales/features/routes/domain/route_models.dart';

/// Servidor falso da área da administradora, em memória. Reproduz as regras
/// que importam: revisão sobe a cada edição, pedido precisa de item ativo,
/// total confere, troca de cliente só dentro do mesmo vendedor, mesclagem
/// move pedidos e paradas, protocolo `A-0001` para cliente da administradora.
class FakeAdminGateway implements AdminGateway {
  final members = <TeamMember>[];
  final clientRows = <AdminClient>[];
  final orderRows = <AdminOrder>[];
  final itemRows = <AdminOrderItem>[];
  final categoryRows = <AdminCategory>[];
  final productRows = <AdminProduct>[];
  final routeRows = <SalesRoute>[];
  final stopRows = <RouteStop>[];
  final changeRows = <RouteChange>[];
  final goalRows = <SellerGoal>[];

  /// Chamadas de gravação recebidas, na ordem.
  final calls = <String>[];

  /// Erro lançado na próxima chamada (leitura ou gravação).
  Object? failNext;

  /// Sem internet: toda chamada falha enquanto for true.
  bool offline = false;

  int _adminProtocol = 0;

  Future<T> _run<T>(String? call, T Function() body) async {
    if (call != null) calls.add(call);
    if (offline) throw Exception('sem rede');
    final fail = failNext;
    if (fail != null) {
      failNext = null;
      throw fail;
    }
    return body();
  }

  void _replace<T>(List<T> list, bool Function(T) test, T value) {
    final index = list.indexWhere(test);
    index < 0 ? list.add(value) : list[index] = value;
  }

  @override
  Future<List<TeamMember>> team() => _run(null, () => [...members]);

  @override
  Future<void> updateSeller(
    String id, {
    required String name,
    required bool active,
  }) => _run('updateSeller:$id', () {
    final m = members.firstWhere((m) => m.id == id);
    if (!m.isSeller) throw const AdminFailure('Só vendedores.');
    _replace(
      members,
      (x) => x.id == id,
      TeamMember(
        id: id,
        name: name,
        role: m.role,
        active: active,
        email: m.email,
        avatarPath: m.avatarPath,
      ),
    );
  });

  @override
  Future<String> createSeller({
    required String name,
    required String email,
    required String password,
  }) => _run('createSeller:$email', () {
    if (members.any((m) => m.email == email)) {
      throw const AdminFailure('Já existe um usuário com esse e-mail.');
    }
    final id = 'seller-${members.length + 1}';
    members.add(TeamMember(id: id, name: name, role: 'seller', email: email));
    return id;
  });

  @override
  Future<List<AdminOrder>> orders(OrderFilter filter) => _run(null, () {
    final list = orderRows.where((o) {
      if (filter.sellerId != null && o.sellerId != filter.sellerId) {
        return false;
      }
      if (filter.clientId != null && o.clientId != filter.clientId) {
        return false;
      }
      final local = o.orderedAt.toLocal();
      final from = filter.from;
      if (from != null &&
          local.isBefore(DateTime(from.year, from.month, from.day))) {
        return false;
      }
      final to = filter.to;
      if (to != null &&
          !local.isBefore(DateTime(to.year, to.month, to.day + 1))) {
        return false;
      }
      return true;
    }).toList()..sort((a, b) => b.orderedAt.compareTo(a.orderedAt));
    return list;
  });

  @override
  Future<AdminOrder> order(String id) =>
      _run(null, () => orderRows.firstWhere((o) => o.id == id));

  @override
  Future<List<AdminOrderItem>> orderItems(String orderId) => _run(
    null,
    () => [
      for (final i in itemRows)
        if (i.orderId == orderId && i.deletedAt == null) i,
    ],
  );

  @override
  Future<void> saveOrder(AdminOrder order, List<AdminOrderItem> items) =>
      _run('saveOrder:${order.id}', () {
        final current = orderRows.firstWhere((o) => o.id == order.id);
        final active = items.where((i) => i.deletedAt == null).toList();
        if (active.isEmpty) {
          throw const AdminFailure('pedido sem itens');
        }
        final total = active.fold(0, (s, i) => s + i.totalCents);
        if (total != order.totalCents) {
          throw const AdminFailure('total não confere');
        }
        _checkSameSeller(current.sellerId, order.clientId);
        for (final item in items) {
          _replace(itemRows, (x) => x.id == item.id, item);
        }
        _replace(
          orderRows,
          (o) => o.id == order.id,
          AdminOrder(
            id: order.id,
            sellerId: current.sellerId,
            clientId: order.clientId,
            number: current.number,
            status: order.status,
            totalCents: order.totalCents,
            orderedAt: current.orderedAt,
            paymentMethod: order.paymentMethod,
            notes: order.notes,
            revision: current.revision + 1,
            lastEditedBy: 'admin-1',
          ),
        );
      });

  void _checkSameSeller(String sellerId, String clientId) {
    final client = clientRows.firstWhere((c) => c.id == clientId);
    if (client.sellerId != sellerId) {
      throw const AdminFailure('cliente de outro vendedor');
    }
  }

  @override
  Future<void> reassignOrder(String orderId, String clientId) =>
      _run('reassignOrder:$orderId', () {
        final current = orderRows.firstWhere((o) => o.id == orderId);
        _checkSameSeller(current.sellerId, clientId);
        _replace(
          orderRows,
          (o) => o.id == orderId,
          AdminOrder(
            id: current.id,
            sellerId: current.sellerId,
            clientId: clientId,
            number: current.number,
            status: current.status,
            totalCents: current.totalCents,
            orderedAt: current.orderedAt,
            paymentMethod: current.paymentMethod,
            notes: current.notes,
            revision: current.revision + 1,
            lastEditedBy: 'admin-1',
          ),
        );
      });

  @override
  Future<List<AdminClient>> clients() => _run(
    null,
    () => [
      for (final c in clientRows)
        if (c.deletedAt == null) c,
    ],
  );

  AdminClient _copyClient(
    AdminClient c, {
    String? protocol,
    ClientStatus? status,
    String? mergedInto,
  }) => AdminClient(
    id: c.id,
    protocol: protocol ?? c.protocol,
    sellerId: c.sellerId,
    ownerName: c.ownerName,
    businessName: c.businessName,
    street: c.street,
    number: c.number,
    city: c.city,
    phone: c.phone,
    neighborhood: c.neighborhood,
    state: c.state,
    notes: c.notes,
    status: status ?? c.status,
    mergedInto: mergedInto ?? c.mergedInto,
    createdAt: c.createdAt,
  );

  @override
  Future<void> createClient(AdminClient client) => _run(
    'createClient:${client.id}',
    () {
      final protocol = client.protocol.isEmpty
          ? 'A-${'${++_adminProtocol}'.padLeft(4, '0')}'
          : client.protocol;
      clientRows.add(
        _copyClient(client, protocol: protocol, status: ClientStatus.approved),
      );
    },
  );

  @override
  Future<void> updateClient(AdminClient client) => _run(
    'updateClient:${client.id}',
    () {
      final current = clientRows.firstWhere((c) => c.id == client.id);
      if (current.sellerId != client.sellerId) {
        throw const AdminFailure('não troca o vendedor');
      }
      _replace(
        clientRows,
        (c) => c.id == client.id,
        _copyClient(client, protocol: current.protocol, status: current.status),
      );
    },
  );

  @override
  Future<void> setClientStatus(String id, ClientStatus status) =>
      _run('setClientStatus:$id:${status.name}', () {
        final current = clientRows.firstWhere((c) => c.id == id);
        _replace(
          clientRows,
          (c) => c.id == id,
          _copyClient(current, status: status),
        );
      });

  @override
  Future<void> mergeClients(
    String sourceId,
    String targetId,
  ) => _run('mergeClients:$sourceId:$targetId', () {
    final source = clientRows.firstWhere((c) => c.id == sourceId);
    final target = clientRows.firstWhere((c) => c.id == targetId);
    if (source.sellerId != target.sellerId || sourceId == targetId) {
      throw const AdminFailure('mesclagem inválida');
    }
    for (final o in [...orderRows.where((o) => o.clientId == sourceId)]) {
      _replace(orderRows, (x) => x.id == o.id, o.copyWith(clientId: targetId));
    }
    for (final s in [...stopRows.where((s) => s.clientId == sourceId)]) {
      _replace(stopRows, (x) => x.id == s.id, s.copyWith(clientId: targetId));
    }
    _replace(
      clientRows,
      (c) => c.id == sourceId,
      _copyClient(source, status: ClientStatus.merged, mergedInto: targetId),
    );
  });

  @override
  Future<List<AdminCategory>> categories() =>
      _run(null, () => [...categoryRows]);

  @override
  Future<void> saveCategory(AdminCategory category) =>
      _run('saveCategory:${category.id}', () {
        _replace(categoryRows, (c) => c.id == category.id, category);
      });

  @override
  Future<List<AdminProduct>> products() => _run(null, () => [...productRows]);

  @override
  Future<void> saveProduct(AdminProduct product) =>
      _run('saveProduct:${product.id}', () {
        _replace(productRows, (p) => p.id == product.id, product);
      });

  @override
  Future<List<SalesRoute>> routes(String sellerId) => _run(
    null,
    () => [
      for (final r in routeRows)
        if (r.sellerId == sellerId && r.deletedAt == null) r,
    ],
  );

  @override
  Future<List<RouteStop>> routeStops(String sellerId) => _run(
    null,
    () => [
      for (final s in stopRows)
        if (s.sellerId == sellerId && s.deletedAt == null) s,
    ],
  );

  @override
  Future<void> saveRoute(SalesRoute route) => _run('saveRoute:${route.id}', () {
    _replace(routeRows, (r) => r.id == route.id, route);
  });

  @override
  Future<void> saveStops(List<RouteStop> stops) =>
      _run('saveStops:${stops.length}', () {
        for (final stop in stops) {
          _replace(stopRows, (s) => s.id == stop.id, stop);
        }
      });

  @override
  Future<List<RouteChange>> routeChanges(String sellerId) => _run(null, () {
    final routeIds = {
      for (final r in routeRows)
        if (r.sellerId == sellerId) r.id,
    };
    return [
      for (final c in changeRows)
        if (routeIds.contains(c.routeId)) c,
    ]..sort((a, b) => b.changedAt.compareTo(a.changedAt));
  });

  @override
  Future<List<SellerGoal>> goals() => _run(null, () => [...goalRows]);

  @override
  Future<void> saveGoal(SellerGoal goal) =>
      _run('saveGoal:${goal.sellerId}', () {
        _replace(goalRows, (g) => g.sellerId == goal.sellerId, goal);
      });
}
