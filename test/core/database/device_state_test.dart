import 'dart:convert';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:rebel_sales/core/database/app_database.dart';
import 'package:rebel_sales/core/database/device_state.dart';
import 'package:rebel_sales/features/catalog/data/seed_catalog.dart';
import 'package:rebel_sales/features/clients/data/client_repository.dart';
import 'package:rebel_sales/features/clients/domain/client_input.dart';
import 'package:rebel_sales/features/orders/data/order_repository.dart';
import 'package:rebel_sales/features/orders/domain/order_draft.dart';

import '../../support/test_app.dart';

const clientInput = ClientInput(
  ownerName: 'Maria da Silva',
  businessName: 'Mercado Central',
  street: 'Rua A',
  number: '10',
  city: 'Campinas',
  phone: '19999990000',
);

void main() {
  late AppDatabase db;

  setUp(() => db = memoryDatabase());
  tearDown(() => db.close());

  Future<void> claim(
    String userId, {
    int orderNumber = 0,
    int clientProtocol = 0,
  }) => db.claimDeviceData(
    userId: userId,
    name: 'Vendedor',
    email: 'vendedor@exemplo.com',
    serverOrderNumber: orderNumber,
    serverClientProtocol: clientProtocol,
  );

  /// Um cliente e um pedido com um item, gravados pelos repositórios.
  Future<(Client, Order)> sell() async {
    await seedCatalog(db);
    final client = await ClientRepository(db).create(clientInput);
    final product = await (db.select(db.products)..limit(1)).getSingle();
    final order = await OrderRepository(db).create(
      OrderDraft(clientId: client.id, lines: [OrderLine.fromProduct(product)]),
    );
    return (client, order);
  }

  Future<Map<String, Object?>> payloadOf(String entity) async {
    final entry = await (db.select(
      db.outbox,
    )..where((o) => o.entity.equals(entity))).getSingle();
    return jsonDecode(entry.payload) as Map<String, Object?>;
  }

  Future<int?> counter(String name) async => (await (db.select(
    db.counters,
  )..where((c) => c.name.equals(name))).getSingleOrNull())?.value;

  test('aparelho novo não tem dono nem sessão', () async {
    expect(await db.dataOwnerId(), isNull);
    expect(await db.readState(StateKeys.sessionUserId), isNull);
    expect(await db.pendingCount(), 0);
  });

  test('o primeiro login passa os dados sem dono ao usuário, também na '
      'outbox', () async {
    final (client, order) = await sell();
    expect(client.sellerId, isNull);
    expect(await payloadOf('orders'), containsPair('seller_id', null));

    await claim('seller-1');

    final clientRow = await db.select(db.clients).getSingle();
    final orderRow = await db.select(db.orders).getSingle();
    expect(clientRow.sellerId, 'seller-1');
    expect(orderRow.sellerId, 'seller-1');
    expect(await payloadOf('clients'), containsPair('seller_id', 'seller-1'));
    expect(await payloadOf('orders'), containsPair('seller_id', 'seller-1'));
    // O resto do registro na fila não muda.
    expect(await payloadOf('orders'), containsPair('id', order.id));
    expect(await payloadOf('order_items'), isNot(contains('seller_id')));

    expect(await db.dataOwnerId(), 'seller-1');
    expect(await db.readState(StateKeys.sessionUserId), 'seller-1');
  });

  test('não troca o seller_id já preenchido', () async {
    await claim('seller-1');
    await sell();
    await claim('seller-2');

    expect((await db.select(db.clients).getSingle()).sellerId, 'seller-1');
    expect(await payloadOf('orders'), containsPair('seller_id', 'seller-1'));
  });

  test('depois do login, cliente e pedido novos nascem com o dono', () async {
    await claim('seller-1');
    final (client, order) = await sell();

    expect(client.sellerId, 'seller-1');
    expect(order.sellerId, 'seller-1');
    expect(await payloadOf('clients'), containsPair('seller_id', 'seller-1'));
  });

  test('o dono vem dos registros quando não há marca do login', () async {
    await sell();
    await db
        .update(db.clients)
        .write(const ClientsCompanion(sellerId: Value('seller-9')));

    expect(await db.dataOwnerId(), 'seller-9');
  });

  group('contadores no login', () {
    test('usa o do servidor quando é maior (reinstalação)', () async {
      await claim('seller-1', orderNumber: 41, clientProtocol: 7);

      expect(await counter(CounterNames.orderNumber), 41);
      expect(await counter(CounterNames.clientProtocol), 7);

      final (client, order) = await sell();
      expect(order.number, 42);
      expect(client.protocol, 'C-0008');
    });

    test(
      'mantém o local quando é maior (pedidos ainda não enviados)',
      () async {
        await sell(); // pedido #1, cliente C-0001
        await claim('seller-1');

        expect(await counter(CounterNames.orderNumber), 1);
        expect(await counter(CounterNames.clientProtocol), 1);
      },
    );
  });

  test('apagar os dados do vendedor mantém o catálogo', () async {
    await claim('seller-1');
    await sell();
    final products = await db.select(db.products).get();

    await db.eraseSellerData();

    expect(await db.select(db.clients).get(), isEmpty);
    expect(await db.select(db.orders).get(), isEmpty);
    expect(await db.select(db.orderItems).get(), isEmpty);
    expect(await db.select(db.outbox).get(), isEmpty);
    expect(await db.select(db.counters).get(), isEmpty);
    expect(await db.select(db.syncState).get(), isEmpty);
    expect(await db.select(db.products).get(), hasLength(products.length));
    expect(await db.dataOwnerId(), isNull);
  });
}
