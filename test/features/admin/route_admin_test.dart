import 'package:flutter_test/flutter_test.dart';
import 'package:rebel_sales/features/admin/domain/route_admin.dart';
import 'package:rebel_sales/features/routes/domain/route_models.dart';

const monday = SalesRoute(id: 'r1', sellerId: 's1', weekday: 1, name: 'Bauru');

RouteStop stop(String id, String client, int position, {String route = 'r1'}) =>
    RouteStop(
      id: id,
      routeId: route,
      sellerId: 's1',
      clientId: client,
      position: position,
    );

void main() {
  final now = DateTime.utc(2026, 12, 28);

  test('inclui no fim e não repete o cliente', () {
    final stops = [stop('a', 'c1', 1024), stop('b', 'c2', 2048)];
    final added = addStopChanges(monday, stops, 'c3', id: 'n').single;
    expect(added.position, 3072);
    expect(added.routeId, 'r1');
    expect(added.sellerId, 's1');
    expect(addStopChanges(monday, stops, 'c1'), isEmpty);
  });

  test('passa para outro dia no fim; se já está lá, só sai desta', () {
    final target = [stop('x', 'c9', 1024, route: 'r2')];
    final moved = moveToRouteChanges(stop('a', 'c1', 1024), target, 'r2', now);
    expect(moved.single.routeId, 'r2');
    expect(moved.single.position, 2048);
    expect(moved.single.deletedAt, isNull);

    final already = moveToRouteChanges(
      stop('a', 'c9', 1024),
      target,
      'r2',
      now,
    );
    expect(already.single.routeId, 'r1');
    expect(already.single.deletedAt, now);
  });

  test('excluir a rota tira as paradas, sem apagar', () {
    final changes = removeRouteChanges(monday, [
      stop('a', 'c1', 1024),
      stop('b', 'c2', 2048),
    ], now);
    expect(changes.route.deletedAt, now);
    expect(changes.stops.map((s) => s.deletedAt), everyElement(now));
  });
}
