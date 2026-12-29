import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:rebel_sales/core/database/app_database.dart';
import 'package:rebel_sales/features/clients/data/client_repository.dart';
import 'package:rebel_sales/features/clients/domain/client_input.dart';
import 'package:rebel_sales/features/routes/data/route_repository.dart';
import 'package:rebel_sales/features/routes/domain/route_models.dart';

import '../../support/fake_auth.dart';
import '../../support/test_app.dart';

ClientInput clientInput(String business) => ClientInput(
  ownerName: 'Maria',
  businessName: business,
  street: 'Rua A',
  number: '10',
  city: 'Bauru',
  phone: '14999990000',
);

void main() {
  late AppDatabase db;
  late RouteRepository routes;
  late ClientRepository clients;

  setUp(() async {
    db = memoryDatabase();
    routes = RouteRepository(db);
    clients = ClientRepository(db);
  });
  tearDown(() => db.close());

  Future<List<String>> order(String routeId) async {
    final stops = await db.select(db.routeStops).get();
    final domainStops = stops
        .where((s) => s.routeId == routeId)
        .map(
          (s) => RouteStop(
            id: s.id,
            routeId: s.routeId,
            sellerId: s.sellerId,
            clientId: s.clientId,
            position: s.position,
            deletedAt: s.deletedAt,
          ),
        );
    return orderedStops(domainStops).map((s) => s.clientId).toList();
  }

  test('sem vendedor dono do aparelho, não cria rota', () async {
    expect(() => routes.createRoute(1, 'Bauru'), throwsStateError);
  });

  group('com vendedor', () {
    late Client a, b, c;

    setUp(() async {
      await signInLocally(db);
      a = await clients.create(clientInput('A'));
      b = await clients.create(clientInput('B'));
      c = await clients.create(clientInput('C'));
    });

    test('cria a rota e a parada com a linha da outbox', () async {
      final route = await routes.createRoute(3, '  Bauru ');
      expect(route.name, 'Bauru');
      expect(route.sellerId, seller.id);
      await routes.addStop(route.id, a.id);

      final outbox = await db.select(db.outbox).get();
      expect(outbox.map((o) => o.entity), [
        'clients',
        'clients',
        'clients',
        'routes',
        'route_stops',
      ]);
      final payload = jsonDecode(outbox.last.payload) as Map<String, dynamic>;
      expect(payload['route_id'], route.id);
      expect(payload['client_id'], a.id);
      expect(payload['seller_id'], seller.id);
      expect(payload['position'], positionStep);
    });

    test('não repete o cliente na mesma rota', () async {
      final route = await routes.createRoute(1, 'Agudos');
      await routes.addStop(route.id, a.id);
      await routes.addStop(route.id, a.id);
      expect(await order(route.id), [a.id]);
    });

    test('move, tira e passa para outro dia', () async {
      final monday = await routes.createRoute(1, 'Pederneiras');
      final tuesday = await routes.createRoute(2, 'Macatuba');
      for (final client in [a, b, c]) {
        await routes.addStop(monday.id, client.id);
      }

      final stops = await db.select(db.routeStops).get();
      String stopOf(Client client) =>
          stops.firstWhere((s) => s.clientId == client.id).id;

      await routes.moveStop(monday.id, stopOf(c), 0);
      expect(await order(monday.id), [c.id, a.id, b.id]);

      await routes.removeStop(stopOf(a));
      expect(await order(monday.id), [c.id, b.id]);

      await routes.moveToRoute(stopOf(b), tuesday.id);
      expect(await order(monday.id), [c.id]);
      expect(await order(tuesday.id), [b.id]);

      // Nada é apagado: a parada tirada continua, com deleted_at.
      expect(await db.select(db.routeStops).get(), hasLength(3));
    });

    test('renomear exige nome', () async {
      final route = await routes.createRoute(5, 'Bauru');
      expect(() => routes.renameRoute(route.id, '  '), throwsArgumentError);
      await routes.renameRoute(route.id, 'Bauru centro');
      final row = await db.select(db.salesRoutes).getSingle();
      expect(row.name, 'Bauru centro');
    });
  });
}
