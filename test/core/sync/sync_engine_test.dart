import 'dart:convert';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:rebel_sales/core/database/app_database.dart';
import 'package:rebel_sales/core/database/device_state.dart';
import 'package:rebel_sales/core/sync/sync_engine.dart';

import '../../support/seed_catalog.dart';

import 'package:rebel_sales/features/clients/data/client_repository.dart';
import 'package:rebel_sales/features/clients/domain/client_input.dart';
import 'package:rebel_sales/features/orders/data/order_repository.dart';
import 'package:rebel_sales/features/orders/domain/order_draft.dart';
import 'package:rebel_sales/features/orders/domain/order_summary.dart';
import 'package:rebel_sales/features/routes/data/route_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../support/fake_auth.dart';
import '../../support/fake_sync_server.dart';
import '../../support/test_app.dart';

ClientInput clientInput(String business) => ClientInput(
  ownerName: 'Maria',
  businessName: business,
  street: 'Rua A',
  number: '10',
  city: 'Campinas',
  phone: '19999990000',
);

void main() {
  late AppDatabase db;
  late FakeSyncServer server;
  late SyncEngine engine;
  late ClientRepository clients;
  late OrderRepository orders;
  late DateTime now;
  late Client client;
  late Product product;

  setUp(() async {
    now = DateTime.utc(2026, 12, 19, 12);
    db = memoryDatabase();
    await signInLocally(db);
    server = FakeSyncServer();
    engine = SyncEngine(db, server, clock: () => now);
    clients = ClientRepository(db);
    orders = OrderRepository(db);
    await seedCatalog(db);
    product = (await db.select(db.products).get()).first;
    client = await clients.create(clientInput('Mercado'));
  });
  tearDown(() => db.close());

  Future<Order> newOrder() => orders.create(
    OrderDraft(
      clientId: client.id,
      lines: [
        OrderLine.fromProduct(product, quantity: 2),
        OrderLine.fromProduct(product, saleUnit: SaleUnit.unit, quantity: 3),
      ],
    ),
  );

  Future<List<OutboxEntry>> outbox() => db.select(db.outbox).get();

  test(
    'envia o cliente antes do pedido, e o pedido com todos os itens',
    () async {
      final order = await newOrder();

      final report = await engine.run();

      expect(server.calls, ['client:${client.id}', 'order:${order.id}']);
      expect(server.clients, hasLength(1));
      expect(server.orders, hasLength(1));
      expect(server.items, hasLength(2));
      expect(report.sent, 4);
      expect(await outbox(), isEmpty);
      expect(server.clients[client.id]!['seller_id'], seller.id);
    },
  );

  test('reenviar não duplica: resposta perdida e nova tentativa', () async {
    final order = await newOrder();
    server.loseResponses = 1; // o cliente grava, mas a resposta se perde

    final first = await engine.run();
    expect(first.offline, isTrue);
    // O cliente gravou no servidor mas continua na fila.
    expect(server.clients, hasLength(1));
    expect(await outbox(), hasLength(4));

    // Agora a resposta do pedido é que se perde.
    server.onReceive = (call) async {
      if (call.startsWith('order:')) server.loseResponses = 1;
    };
    final second = await engine.run(force: true);
    expect(second.offline, isTrue);
    expect(server.orders, hasLength(1));
    expect(await outbox(), hasLength(3));

    server.onReceive = null;
    final third = await engine.run(force: true);
    expect(third.offline, isFalse);
    expect(server.clients, hasLength(1));
    expect(server.orders, hasLength(1));
    expect(server.items, hasLength(2));
    expect(await outbox(), isEmpty);
    expect(server.orders[order.id]!['total_cents'], order.totalCents);
  });

  test('queda no meio não perde nada e não repete o que já saiu', () async {
    final second = await clients.create(clientInput('Padaria'));
    final order = await newOrder();
    // O primeiro cliente passa; o segundo cai.
    server.onReceive = (call) async {
      if (call == 'client:${second.id}') {
        server.failBefore.add(server.networkDown);
      }
    };

    final report = await engine.run();

    expect(report.offline, isTrue);
    expect(server.clients.keys, [client.id]);
    expect(server.orders, isEmpty);
    final left = await outbox();
    expect(left.where((e) => e.entity == 'clients').single.recordId, second.id);
    expect(left.where((e) => e.entity == 'orders'), hasLength(1));
    expect(left.where((e) => e.entity == 'order_items'), hasLength(2));
    expect(left.every((e) => e.sendingSince == null), isTrue);

    server.onReceive = null;
    await engine.run(force: true);

    expect(server.calls.where((c) => c == 'client:${client.id}'), hasLength(1));
    expect(server.clients, hasLength(2));
    expect(server.orders.keys, [order.id]);
    expect(await outbox(), isEmpty);
  });

  test('queda no envio do pedido não deixa pedido sem itens', () async {
    final order = await newOrder();
    server.onReceive = (call) async {
      if (call == 'order:${order.id}') {
        server.failBefore.add(server.networkDown);
      }
    };

    await engine.run();

    expect(server.clients, hasLength(1));
    expect(server.orders, isEmpty);
    expect(server.items, isEmpty);
    expect(await outbox(), hasLength(3));

    server.onReceive = null;
    await engine.run(force: true);
    expect(server.orders, hasLength(1));
    expect(server.items, hasLength(2));
    expect(await outbox(), isEmpty);
  });

  test(
    'edição durante o envio: a linha não sai e a versão nova vai depois',
    () async {
      server.onReceive = (call) async {
        if (call == 'client:${client.id}') {
          await clients.update(client.id, clientInput('Mercado Novo'));
        }
      };

      await engine.run();

      // O servidor recebeu a versão antiga; a nova continua na fila.
      expect(server.clients[client.id]!['business_name'], 'Mercado');
      final left = await outbox();
      expect(left, hasLength(1));
      expect(jsonDecode(left.single.payload)['business_name'], 'Mercado Novo');
      expect(left.single.sendingSince, isNull);
      expect(left.single.attempts, 0);

      server.onReceive = null;
      await engine.run();

      expect(server.clients[client.id]!['business_name'], 'Mercado Novo');
      expect(await outbox(), isEmpty);
    },
  );

  test('pedido não pode ser editado nem cancelado durante o envio', () async {
    final order = await newOrder();
    Object? edit;
    Object? cancel;
    SyncState? state;
    server.onReceive = (call) async {
      if (call != 'order:${order.id}') return;
      final lines = (await orders.items(order.id))
          .map(OrderLine.fromItem)
          .toList();
      try {
        await orders.update(
          order.id,
          OrderDraft(clientId: client.id, lines: lines),
        );
      } catch (e) {
        edit = e;
      }
      try {
        await orders.cancel(order.id);
      } catch (e) {
        cancel = e;
      }
      state = (await orders.watchAll().first).single.syncState;
    };

    await engine.run();

    expect(edit, isA<OrderLockedException>());
    expect((edit! as OrderLockedException).sending, isTrue);
    expect(cancel, isA<OrderLockedException>());
    expect(state, SyncState.sending);
    expect(server.orders[order.id]!['status'], 'confirmed');
    expect(await outbox(), isEmpty);
  });

  test('espera crescente: só tenta de novo quando chega a hora', () async {
    await clients.update(client.id, clientInput('Mercado'));
    server.failBefore.addAll([server.networkDown, server.networkDown]);

    await engine.run();
    expect(server.calls, hasLength(1));
    var entry = (await outbox()).single;
    expect(entry.attempts, 1);
    expect(entry.lastError, isNotNull);
    expect(entry.nextAttemptAt, now.add(const Duration(seconds: 15)));

    await engine.run(); // ainda não é a hora
    expect(server.calls, hasLength(1));

    now = now.add(const Duration(seconds: 15));
    await engine.run();
    expect(server.calls, hasLength(2));
    entry = (await outbox()).single;
    expect(entry.attempts, 2);
    expect(entry.nextAttemptAt, now.add(const Duration(seconds: 30)));

    now = now.add(const Duration(seconds: 30));
    await engine.run();
    expect(await outbox(), isEmpty);
  });

  test('a espera dobra e para em 5 minutos', () {
    expect(
      [for (var n = 1; n <= 8; n++) retryDelay(n).inSeconds],
      [15, 30, 60, 120, 240, 300, 300, 300],
    );
  });

  test(
    'chave duplicada (23505) é tentar de novo, não erro permanente',
    () async {
      server.failBefore.add(
        const PostgrestException(message: 'duplicate key', code: '23505'),
      );

      final report = await engine.run();

      expect(report.failed, 1);
      final entry = (await outbox()).single;
      expect(entry.permanent, isFalse);
      expect(entry.lastError, contains('23505'));
      expect(entry.nextAttemptAt, isNotNull);

      await engine.run(force: true);
      expect(await outbox(), isEmpty);
    },
  );

  test(
    'erro permanente fica visível, não é repetido e some ao editar',
    () async {
      server.failBefore.add(
        const PostgrestException(message: 'permissão negada', code: '42501'),
      );

      await engine.run();
      var entry = (await outbox()).single;
      expect(entry.permanent, isTrue);
      expect(entry.lastError, contains('42501'));

      await engine.run(force: true);
      expect(server.calls, hasLength(1));

      await clients.update(client.id, clientInput('Mercado 2'));
      entry = (await outbox()).single;
      expect(entry.permanent, isFalse);
      expect(entry.lastError, isNull);

      await engine.run();
      expect(await outbox(), isEmpty);
    },
  );

  test(
    'conflict: sai da fila, vale o servidor e o vendedor é avisado',
    () async {
      final order = await newOrder();
      server.adminEdited.add(order.id);

      final report = await engine.run();

      expect(report.conflicts, 1);
      expect(server.orders, isEmpty); // o envio não gravou nada
      expect(await outbox(), isEmpty);
      expect(await db.readState(conflictKey(order.id)), isNotNull);
      expect(
        (await orders.watchAll().first).single.syncState,
        SyncState.conflict,
      );
    },
  );

  test('pedido espera o cliente que ainda está na fila', () async {
    final order = await newOrder();
    server.failBefore.add(
      const PostgrestException(message: 'dado inválido', code: '22001'),
    );

    await engine.run();

    expect(server.calls, ['client:${client.id}']);
    expect(server.orders, isEmpty);
    final left = await outbox();
    expect(left.where((e) => e.entity == 'orders').single.recordId, order.id);
    expect(left.where((e) => e.entity == 'orders').single.lastError, isNull);
    expect(
      await orders.watchSendError(order.id).first,
      'Aguardando o cliente Mercado, que teve erro: 22001: dado inválido',
    );

    // Corrigido o cliente, o aviso some.
    await clients.update(client.id, clientInput('Mercado'));
    expect(await orders.watchSendError(order.id).first, isNull);
  });

  test('linha marcada como enviando por um app fechado é liberada', () async {
    await db.customUpdate(
      'UPDATE outbox SET sending_since = ?',
      variables: [Variable.withDateTime(now)],
      updates: {db.outbox},
    );
    await engine.run();
    expect(server.calls, isEmpty);

    await engine.recoverInterrupted();
    await engine.run();
    expect(await outbox(), isEmpty);
  });

  group('rotas', () {
    late RouteRepository routes;

    setUp(() => routes = RouteRepository(db));

    test('envia cliente, rota e parada nessa ordem', () async {
      final route = await routes.createRoute(1, 'Bauru');
      await routes.addStop(route.id, client.id);
      final stop = await db.select(db.routeStops).getSingle();

      await engine.run();

      expect(server.calls, [
        'client:${client.id}',
        'route:${route.id}',
        'stop:${stop.id}',
      ]);
      expect(await outbox(), isEmpty);
      expect(server.tables['route_stops']![stop.id]!['route_id'], route.id);
      // O status do cliente é do servidor: vendedor cria pendente.
      expect(server.clients[client.id]!['status'], 'pending');
    });

    test('parada espera a rota que falhou, e sobe depois', () async {
      final route = await routes.createRoute(1, 'Bauru');
      await routes.addStop(route.id, client.id);
      final stop = await db.select(db.routeStops).getSingle();
      server.onReceive = (call) async {
        if (call.startsWith('route:')) {
          server.onReceive = null;
          throw server.networkDown;
        }
      };

      await engine.run();
      expect(server.calls, ['client:${client.id}', 'route:${route.id}']);
      expect(server.tables['route_stops'], isEmpty);

      await engine.run(force: true);
      expect(server.calls.last, 'stop:${stop.id}');
      expect(await outbox(), isEmpty);
    });

    test('mudança na ordem reenvia a parada sem duplicar', () async {
      final route = await routes.createRoute(1, 'Bauru');
      final other = await clients.create(clientInput('Padaria'));
      await routes.addStop(route.id, client.id);
      await routes.addStop(route.id, other.id);
      await engine.run();

      final stops = await db.select(db.routeStops).get();
      final last = stops.firstWhere((s) => s.clientId == other.id);
      await routes.moveStop(route.id, last.id, 0);
      await engine.run();

      expect(server.tables['route_stops'], hasLength(2));
      expect(
        server.tables['route_stops']![last.id]!['position'] as int,
        lessThan(
          server.tables['route_stops']!.values.firstWhere(
                (s) => s['client_id'] == client.id,
              )['position']
              as int,
        ),
      );
    });
  });
}
