import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/database/device_state.dart';
import '../../../core/database/local_writes.dart';
import '../../../core/database/tables.dart' show utcNow;
import '../domain/route_models.dart' as domain;

/// Rotas do vendedor no aparelho. Toda mudança vai ao banco e à `outbox` na
/// mesma transação, e funciona sem internet. O histórico é escrito pelo
/// servidor quando a mudança chega.
class RouteRepository {
  RouteRepository(this._db);

  final AppDatabase _db;

  Stream<List<domain.SalesRoute>> watchRoutes() {
    final query = _db.select(_db.salesRoutes)
      ..where((r) => r.deletedAt.isNull())
      ..orderBy([
        (r) => OrderingTerm.asc(r.weekday),
        (r) => OrderingTerm.asc(r.name),
      ]);
    return query.watch().map((rows) => rows.map(_route).toList());
  }

  Stream<List<domain.RouteStop>> watchStops() {
    final query = _db.select(_db.routeStops)
      ..where((s) => s.deletedAt.isNull());
    return query.watch().map((rows) => rows.map(_stop).toList());
  }

  Future<String> _sellerId() async {
    final owner = await _db.readState(StateKeys.ownerId);
    if (owner == null) throw StateError('Entre como vendedor antes.');
    return owner;
  }

  Future<domain.SalesRoute> createRoute(int weekday, String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw ArgumentError('Informe a cidade ou região.');
    return _db.transaction(() async {
      final row = await _db
          .into(_db.salesRoutes)
          .insertReturning(
            SalesRoutesCompanion.insert(
              sellerId: await _sellerId(),
              weekday: weekday,
              name: trimmed,
            ),
          );
      await _db.enqueue('routes', row.id, row);
      return _route(row);
    });
  }

  Future<void> renameRoute(String routeId, String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw ArgumentError('Informe a cidade ou região.');
    return _db.transaction(() async {
      final rows =
          await (_db.update(
            _db.salesRoutes,
          )..where((r) => r.id.equals(routeId))).writeReturning(
            SalesRoutesCompanion(
              name: Value(trimmed),
              updatedAt: Value(utcNow()),
            ),
          );
      await _db.enqueue('routes', routeId, rows.single);
    });
  }

  /// Inclui o cliente no fim da rota. Já estando nela, não faz nada.
  Future<void> addStop(String routeId, String clientId) {
    return _db.transaction(() async {
      final stops = await _activeStops(routeId);
      if (stops.any((s) => s.clientId == clientId)) return;
      final row = await _db
          .into(_db.routeStops)
          .insertReturning(
            RouteStopsCompanion.insert(
              routeId: routeId,
              sellerId: await _sellerId(),
              clientId: clientId,
              position: domain.positionAtEnd(stops),
            ),
          );
      await _db.enqueue('route_stops', row.id, row);
    });
  }

  /// Tira o cliente da rota (exclusão lógica).
  Future<void> removeStop(String stopId) {
    return _db.transaction(() async {
      final rows =
          await (_db.update(
            _db.routeStops,
          )..where((s) => s.id.equals(stopId))).writeReturning(
            RouteStopsCompanion(
              deletedAt: Value(utcNow()),
              updatedAt: Value(utcNow()),
            ),
          );
      await _db.enqueue('route_stops', stopId, rows.single);
    });
  }

  /// Leva a parada para a posição [toIndex] (0 = primeira) da rota.
  Future<void> moveStop(String routeId, String stopId, int toIndex) {
    return _db.transaction(() async {
      final ordered = domain.orderedStops(await _activeStops(routeId));
      for (final change in domain.moveStop(ordered, stopId, toIndex)) {
        await _writePosition(change.id, change.position);
      }
    });
  }

  /// Passa a parada para o fim da rota de outro dia.
  Future<void> moveToRoute(String stopId, String targetRouteId) {
    return _db.transaction(() async {
      final target = await _activeStops(targetRouteId);
      final stop = await (_db.select(
        _db.routeStops,
      )..where((s) => s.id.equals(stopId))).getSingle();
      if (target.any((s) => s.clientId == stop.clientId)) {
        // Já está na outra rota: só sai desta.
        await removeStop(stopId);
        return;
      }
      final rows =
          await (_db.update(
            _db.routeStops,
          )..where((s) => s.id.equals(stopId))).writeReturning(
            RouteStopsCompanion(
              routeId: Value(targetRouteId),
              position: Value(domain.positionAtEnd(target)),
              updatedAt: Value(utcNow()),
            ),
          );
      await _db.enqueue('route_stops', stopId, rows.single);
    });
  }

  Future<void> _writePosition(String stopId, int position) async {
    final rows =
        await (_db.update(
          _db.routeStops,
        )..where((s) => s.id.equals(stopId))).writeReturning(
          RouteStopsCompanion(
            position: Value(position),
            updatedAt: Value(utcNow()),
          ),
        );
    await _db.enqueue('route_stops', stopId, rows.single);
  }

  Future<List<domain.RouteStop>> _activeStops(String routeId) async {
    final rows = await (_db.select(
      _db.routeStops,
    )..where((s) => s.routeId.equals(routeId) & s.deletedAt.isNull())).get();
    return domain.orderedStops(rows.map(_stop));
  }

  domain.SalesRoute _route(RouteRow r) => domain.SalesRoute(
    id: r.id,
    sellerId: r.sellerId,
    weekday: r.weekday,
    name: r.name,
    updatedAt: r.updatedAt,
    deletedAt: r.deletedAt,
  );

  domain.RouteStop _stop(RouteStopRow s) => domain.RouteStop(
    id: s.id,
    routeId: s.routeId,
    sellerId: s.sellerId,
    clientId: s.clientId,
    position: s.position,
    deletedAt: s.deletedAt,
  );
}

final routeRepositoryProvider = Provider<RouteRepository>(
  (ref) => RouteRepository(ref.watch(databaseProvider)),
);

final sellerRoutesProvider = StreamProvider<List<domain.SalesRoute>>(
  (ref) => ref.watch(routeRepositoryProvider).watchRoutes(),
);

final sellerStopsProvider = StreamProvider<List<domain.RouteStop>>(
  (ref) => ref.watch(routeRepositoryProvider).watchStops(),
);
