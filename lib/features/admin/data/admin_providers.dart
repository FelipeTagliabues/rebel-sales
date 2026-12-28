import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../routes/domain/route_models.dart';
import '../domain/admin_models.dart';
import 'admin_gateway.dart';

// Leituras do servidor para a área da administradora. Depois de gravar, a
// tela chama `ref.invalidate(...)` para ler de novo.

final teamProvider = FutureProvider<List<TeamMember>>(
  (ref) => ref.watch(adminGatewayProvider).team(),
);

/// Só os vendedores, ativos primeiro.
final sellersProvider = FutureProvider<List<TeamMember>>((ref) async {
  final team = await ref.watch(teamProvider.future);
  return team.where((m) => m.isSeller).toList()..sort((a, b) {
    if (a.active != b.active) return a.active ? -1 : 1;
    return a.name.compareTo(b.name);
  });
});

final adminClientsProvider = FutureProvider<List<AdminClient>>(
  (ref) => ref.watch(adminGatewayProvider).clients(),
);

final adminOrdersProvider =
    FutureProvider.family<List<AdminOrder>, OrderFilter>(
      (ref, filter) => ref.watch(adminGatewayProvider).orders(filter),
    );

final adminOrderProvider = FutureProvider.family<AdminOrder, String>(
  (ref, id) => ref.watch(adminGatewayProvider).order(id),
);

final adminOrderItemsProvider =
    FutureProvider.family<List<AdminOrderItem>, String>(
      (ref, id) => ref.watch(adminGatewayProvider).orderItems(id),
    );

final adminCategoriesProvider = FutureProvider<List<AdminCategory>>(
  (ref) => ref.watch(adminGatewayProvider).categories(),
);

final adminProductsProvider = FutureProvider<List<AdminProduct>>(
  (ref) => ref.watch(adminGatewayProvider).products(),
);

final adminRoutesProvider = FutureProvider.family<List<SalesRoute>, String>(
  (ref, sellerId) => ref.watch(adminGatewayProvider).routes(sellerId),
);

final adminRouteStopsProvider = FutureProvider.family<List<RouteStop>, String>(
  (ref, sellerId) => ref.watch(adminGatewayProvider).routeStops(sellerId),
);

final adminRouteChangesProvider =
    FutureProvider.family<List<RouteChange>, String>(
      (ref, sellerId) => ref.watch(adminGatewayProvider).routeChanges(sellerId),
    );

final adminGoalsProvider = FutureProvider<List<SellerGoal>>(
  (ref) => ref.watch(adminGatewayProvider).goals(),
);

/// Nome de cada perfil pelo id (vendedor, quem editou).
final memberNamesProvider = FutureProvider<Map<String, String>>((ref) async {
  final team = await ref.watch(teamProvider.future);
  return {for (final m in team) m.id: m.name};
});
