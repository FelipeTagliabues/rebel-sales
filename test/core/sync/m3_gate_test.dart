import 'package:flutter_test/flutter_test.dart';
import 'package:rebel_sales/core/database/app_database.dart';
import 'package:rebel_sales/core/database/device_state.dart';
import 'package:rebel_sales/core/database/local_writes.dart';
import 'package:rebel_sales/core/sync/download_engine.dart';
import 'package:rebel_sales/core/sync/sync_engine.dart';
import 'package:rebel_sales/features/clients/data/client_repository.dart';
import 'package:rebel_sales/features/clients/domain/client_input.dart';
import 'package:rebel_sales/features/orders/data/order_repository.dart';
import 'package:rebel_sales/features/orders/domain/order_draft.dart';
import 'package:rebel_sales/features/orders/domain/order_summary.dart';

import '../../support/fake_auth.dart';
import '../../support/fake_sync_server.dart';
import '../../support/seed_catalog.dart';
import '../../support/test_app.dart';

/// Portão do M3: um pedido criado sem internet chega ao servidor, uma única
/// vez, mesmo com reenvio e queda no meio.
void main() {
  late AppDatabase db;
  late FakeSyncServer server;
  late SyncEngine upload;
  late DownloadEngine download;
  late DateTime now;

  setUp(() async {
    now = DateTime.utc(2026, 12, 19, 12);
    db = memoryDatabase();
    await signInLocally(db);
    await seedCatalog(db);
    server = FakeSyncServer();
    upload = SyncEngine(db, server, clock: () => now);
    download = DownloadEngine(db, server);
  });
  tearDown(() => db.close());

  Future<Order> createOfflineOrder() async {
    // Sem internet: o servidor não responde a nada.
    server.onReceive = (_) async => throw server.networkDown;
    final client = await ClientRepository(db).create(
      const ClientInput(
        ownerName: 'Maria',
        businessName: 'Mercado Central',
        street: 'Rua A',
        number: '10',
        city: 'Campinas',
        phone: '19999990000',
      ),
    );
    final products = await db.select(db.products).get();
    final order = await OrderRepository(db).create(
      OrderDraft(
        clientId: client.id,
        lines: [
          OrderLine.fromProduct(products[0], quantity: 3),
          OrderLine.fromProduct(
            products[1],
            saleUnit: SaleUnit.unit,
            quantity: 5,
          ),
          OrderLine.fromProduct(products[2]),
        ],
      ),
    );
    final report = await upload.run(force: true);
    expect(report.offline, isTrue);
    expect(server.orders, isEmpty);
    return order;
  }

  test(
    'pedido sem internet chega uma única vez, com queda e reenvio',
    () async {
      final order = await createOfflineOrder();
      final items = await OrderRepository(db).items(order.id);
      expect(items, hasLength(3));

      // 1) A rede volta, o cliente passa e cai antes de o pedido chegar.
      server.onReceive = (call) async {
        if (call.startsWith('order:')) throw server.networkDown;
      };
      await upload.run(force: true);
      expect(server.clients, hasLength(1));
      expect(server.orders, isEmpty);
      expect(server.items, isEmpty); // nada de pedido pela metade

      // 2) O servidor grava o pedido, mas a resposta se perde.
      server.onReceive = null;
      server.loseResponses = 1;
      await upload.run(force: true);
      expect(server.orders, hasLength(1));
      expect(await db.pendingCount(), greaterThan(0));

      // 3) O app reenvia (e o vendedor, até aqui, ainda via "pendente").
      expect(
        (await OrderRepository(db).watchAll().first).single.syncState,
        isIn([SyncState.pending, SyncState.error]),
      );
      await upload.run(force: true);
      // 4) Um reenvio a mais, por garantia (outro aparelho, outro ciclo).
      await server.submitOrder(
        server.orders[order.id]!,
        server.items.values.toList(),
      );

      expect(server.clients, hasLength(1));
      expect(server.orders, hasLength(1));
      expect(server.items, hasLength(3));
      expect(server.orders[order.id]!['total_cents'], order.totalCents);
      expect(await db.pendingCount(), 0);

      // 5) Baixar o que o servidor tem não duplica nada no aparelho.
      await download.run();
      await download.run();
      expect(await db.select(db.orders).get(), hasLength(1));
      expect(await db.select(db.orderItems).get(), hasLength(3));
      expect(await db.select(db.clients).get(), hasLength(1));
      expect(
        (await OrderRepository(db).watchAll().first).single.syncState,
        SyncState.sent,
      );
    },
  );

  test(
    'o app fecha no meio do envio: ao reabrir, nada se perde nem duplica',
    () async {
      final order = await createOfflineOrder();
      server.onReceive = null;
      // O servidor chegou a gravar o pedido, mas o app morreu antes de apagar a
      // fila: as linhas ficaram marcadas "enviando".
      await server.upsertRow(
        'clients',
        rowToJson(await db.select(db.clients).getSingle()),
      );
      await server.submitOrder(
        await _orderJson(db, order.id),
        await _itemsJson(db, order.id),
      );
      await db.customUpdate(
        "UPDATE outbox SET sending_since = '2026-12-19T12:00:00.000Z'",
        updates: {db.outbox},
      );

      // Marcadas "enviando", o motor não as toca.
      server.calls.clear();
      await upload.run(force: true);
      expect(server.calls, isEmpty);

      // Ao reabrir, libera e reenvia o que sobrou; o servidor segue com um só.
      await upload.recoverInterrupted();
      await upload.run(force: true);

      expect(server.orders, hasLength(1));
      expect(server.items, hasLength(3));
      expect(server.clients, hasLength(1));
      expect(await db.pendingCount(), 0);
    },
  );
}

Future<Map<String, Object?>> _orderJson(AppDatabase db, String id) async {
  final row = await (db.select(
    db.orders,
  )..where((o) => o.id.equals(id))).getSingle();
  return rowToJson(row);
}

Future<List<Map<String, Object?>>> _itemsJson(AppDatabase db, String id) async {
  final rows = await (db.select(
    db.orderItems,
  )..where((i) => i.orderId.equals(id))).get();
  return [for (final r in rows) rowToJson(r)];
}
