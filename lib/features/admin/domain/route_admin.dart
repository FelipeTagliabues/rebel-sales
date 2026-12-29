import 'package:uuid/uuid.dart';

import '../../routes/domain/route_models.dart';

// Mudanças nas rotas feitas pela administradora, como listas de paradas a
// gravar (o servidor escreve o histórico de cada uma).

/// Parada nova no fim da rota, ou nada se o cliente já está nela.
List<RouteStop> addStopChanges(
  SalesRoute route,
  List<RouteStop> routeStops,
  String clientId, {
  String? id,
}) {
  final ordered = orderedStops(routeStops);
  if (ordered.any((s) => s.clientId == clientId)) return const [];
  return [
    RouteStop(
      id: id ?? const Uuid().v4(),
      routeId: route.id,
      sellerId: route.sellerId,
      clientId: clientId,
      position: positionAtEnd(ordered),
    ),
  ];
}

/// Passa a parada para o fim de outra rota. Se o cliente já está lá, só tira
/// desta.
List<RouteStop> moveToRouteChanges(
  RouteStop stop,
  List<RouteStop> targetStops,
  String targetRouteId,
  DateTime now,
) {
  final target = orderedStops(targetStops);
  if (target.any((s) => s.clientId == stop.clientId)) {
    return [stop.copyWith(deletedAt: now)];
  }
  return [
    stop.copyWith(routeId: targetRouteId, position: positionAtEnd(target)),
  ];
}

/// Excluir a rota tira também as paradas dela (exclusão lógica).
({SalesRoute route, List<RouteStop> stops}) removeRouteChanges(
  SalesRoute route,
  List<RouteStop> routeStops,
  DateTime now,
) => (
  route: SalesRoute(
    id: route.id,
    sellerId: route.sellerId,
    weekday: route.weekday,
    name: route.name,
    deletedAt: now,
  ),
  stops: [for (final s in orderedStops(routeStops)) s.copyWith(deletedAt: now)],
);
