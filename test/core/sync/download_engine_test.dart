import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:rebel_sales/core/database/app_database.dart';
import 'package:rebel_sales/core/database/device_state.dart';
import 'package:rebel_sales/core/sync/download_engine.dart';
import 'package:rebel_sales/core/sync/sync_engine.dart';
import 'package:rebel_sales/core/sync/sync_tables.dart';
import 'package:rebel_sales/features/clients/data/client_repository.dart';
import 'package:rebel_sales/features/clients/domain/client_input.dart';
import 'package:rebel_sales/features/orders/data/order_repository.dart';
import 'package:rebel_sales/features/orders/domain/order_draft.dart';
import 'package:rebel_sales/features/orders/domain/order_summary.dart';

import '../../support/fake_auth.dart';
import '../../support/fake_sync_server.dart';
import '../../support/seed_catalog.dart';
import '../../support/test_app.dart';

const _created = '2026-12-01T12:00:00.000Z';

Map<String, Object?> categoryRow(String id, String name) => {
  'id': id,
  'name': name,
  'sort_order': 1,
  'created_at': _created,
  'updated_at': _created,
  'deleted_at': null,
};

Map<String, Object?> productRow(String id, String name, {String? deletedAt}) =>
    {
      'id': id,
      'code': id.substring(0, 6),
      'category_id': 'cat-1',
      'name': name,
      'description': '',
      'image_path': null,
      'units_per_pack': 12,
      'unit_price_cents': 149,
      'active': true,
      'created_at': _created,
      'updated_at': _created,
      'deleted_at': deletedAt,
    };

Map<String, Object?> clientRow(
  String id,
  String sellerId, {
  String business = 'Mercado',
}) => {
  'id': id,
  'protocol': 'C-${id.hashCode.abs() % 9000 + 1000}',
  'seller_id': sellerId,
  'owner_name': 'Maria',
  'business_name': business,
  'street': 'Rua A',
  'number': '10',
  'neighborhood': null,
  'city': 'Campinas',
  'state': null,
  'phone': '1999',
  'notes': null,
  'created_at': _created,
  'updated_at': _created,
  'deleted_at': null,
};

Map<String, Object?> orderRow(
  String id,
  String sellerId,
  String clientId,
  int number,
) => {
  'id': id,
  'seller_id': sellerId,
  'client_id': clientId,
  'number': number,
  'status': 'confirmed',
  'payment_method': null,
  'notes': null,
  'total_cents': 100,
  'ordered_at': _created,
  'revision': 0,
  'last_edited_by': null,
  'created_at': _created,
  'updated_at': _created,
  'deleted_at': null,
};

Map<String, Object?> itemRow(String id, String orderId) => {
  'id': id,
  'order_id': orderId,
  'product_id': 'p-0001-aaaa',
  'product_code': '000001',
  'product_name': 'Produto',
  'sale_unit': 'unit',
  'quantity': 1,
  'units_per_pack': 12,
  'list_price_cents': 100,
  'price_cents': 100,
  'created_at': _created,
  'updated_at': _created,
  'deleted_at': null,
};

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
  late DownloadEngine download;

  setUp(() async {
    db = memoryDatabase();
    await signInLocally(db);
    server = FakeSyncServer();
    download = DownloadEngine(db, server);
  });
  tearDown(() => db.close());

  Future<List<Product>> products() => db.select(db.products).get();

  void seedServerCatalog() {
    server
      ..put('categories', categoryRow('cat-1', 'Bebidas'))
      ..put('products', productRow('p-0001-aaaa', 'Água'))
      ..put('products', productRow('p-0002-bbbb', 'Suco'));
  }

  test('baixa catálogo, clientes e pedidos só do próprio vendedor', () async {
    seedServerCatalog();
    server
      ..put('clients', clientRow('c-mine', seller.id))
      ..put('clients', clientRow('c-other', otherSeller.id))
      ..put('orders', orderRow('o-mine', seller.id, 'c-mine', 1))
      ..put('orders', orderRow('o-other', otherSeller.id, 'c-other', 1))
      ..put('order_items', itemRow('i-1', 'o-mine'));

    final report = await download.run();

    expect(
      report.failed,
      isFalse,
      reason: '${await db.readState(downloadErrorKey)}',
    );
    expect((await db.select(db.categories).get()).single.name, 'Bebidas');
    expect(await products(), hasLength(2));
    expect((await db.select(db.clients).get()).single.id, 'c-mine');
    expect((await db.select(db.orders).get()).single.id, 'o-mine');
    expect((await db.select(db.orderItems).get()).single.id, 'i-1');
    expect(await db.readState(markerKey('products')), isNotNull);
    expect(await db.readState(downloadErrorKey), isNull);
  });

  test('traz as linhas excluídas e aplica o deleted_at', () async {
    seedServerCatalog();
    await download.run();
    server.put(
      'products',
      productRow('p-0002-bbbb', 'Suco', deletedAt: _created),
    );

    await download.run();

    final suco = (await products()).firstWhere((p) => p.id == 'p-0002-bbbb');
    expect(suco.deletedAt, isNotNull);
  });

  test('janela de sobreposição: refaz o recente, não o antigo', () async {
    final base = DateTime.utc(2026, 12, 19, 10);
    server
      ..put('categories', categoryRow('cat-1', 'Bebidas'))
      ..put('products', productRow('p-0001-aaaa', 'Água'), syncedAt: base)
      ..put(
        'products',
        productRow('p-0002-bbbb', 'Suco'),
        syncedAt: base.add(const Duration(minutes: 10)),
      );
    await download.run();
    Future<void> renameLocally(String id) =>
        (db.update(db.products)..where((p) => p.id.equals(id))).write(
          const ProductsCompanion(name: Value('LOCAL')),
        );
    await renameLocally('p-0001-aaaa');
    await renameLocally('p-0002-bbbb');

    await download.run();

    final byId = {for (final p in await products()) p.id: p.name};
    // O marcador é base+10 min: o suco está dentro da janela de 5 min e volta
    // ao valor do servidor; a água, 10 min antes, não é baixada de novo.
    expect(byId['p-0001-aaaa'], 'LOCAL');
    expect(byId['p-0002-bbbb'], 'Suco');
  });

  test('registro que chegou atrasado, dentro da janela, é baixado', () async {
    final base = DateTime.utc(2026, 12, 19, 10);
    server
      ..put('categories', categoryRow('cat-1', 'Bebidas'))
      ..put('products', productRow('p-0001-aaaa', 'Água'), syncedAt: base);
    await download.run();

    // Transação lenta: gravada agora, mas com synced_at 2 min antes do marcador.
    server.put(
      'products',
      productRow('p-0002-bbbb', 'Suco'),
      syncedAt: base.subtract(const Duration(minutes: 2)),
    );
    await download.run();

    expect(await products(), hasLength(2));
  });

  test('não sobrescreve o que ainda está na outbox', () async {
    server.put('clients', clientRow('c-1', seller.id, business: 'Do servidor'));
    await download.run();
    final clients = ClientRepository(db);
    await clients.update('c-1', clientInput('Editado no aparelho'));
    server.put('clients', clientRow('c-1', seller.id, business: 'Outra'));

    final report = await download.run();

    expect(report.skipped, 1);
    final local = (await db.select(db.clients).get()).single;
    expect(local.businessName, 'Editado no aparelho');
    expect(await db.pendingCount(), 1);
  });

  test('varre páginas, mesmo com muitas linhas no mesmo instante', () async {
    final at = DateTime.utc(2026, 12, 19, 10);
    server.put('categories', categoryRow('cat-1', 'Bebidas'));
    for (var i = 1; i <= 5; i++) {
      server.put(
        'products',
        productRow('p-000$i-xxxx', 'Produto $i'),
        syncedAt: at,
      );
    }

    await DownloadEngine(db, server, pageSize: 2).run();

    expect(await products(), hasLength(5));
  });

  test('falha de rede: guarda o erro, não perde nada e tenta depois', () async {
    seedServerCatalog();
    server.failFetch = Exception('sem rede');

    final report = await download.run();

    expect(report.failed, isTrue);
    expect(await products(), isEmpty);
    expect(await db.readState(downloadErrorKey), contains('sem rede'));
    expect(await db.readState(markerKey('products')), isNull);

    server.failFetch = null;
    await download.run();
    expect(await products(), hasLength(2));
    expect(await db.readState(downloadErrorKey), isNull);
  });

  test('o motor é genérico: só baixa as tabelas da lista', () async {
    seedServerCatalog();
    final only = DownloadEngine(
      db,
      server,
      tables: [SyncTableSpec('categories', (db) => db.categories)],
    );

    await only.run();

    expect(server.fetches, ['categories']);
    expect(await db.select(db.categories).get(), hasLength(1));
    expect(await products(), isEmpty);
  });

  test('sem dono no aparelho não baixa nada', () async {
    final empty = memoryDatabase();
    addTearDown(empty.close);
    seedServerCatalog();

    await DownloadEngine(empty, server).run();

    expect(server.fetches, isEmpty);
  });

  group('pedido editado pela administradora', () {
    late OrderRepository orders;
    late SyncEngine upload;
    late Client client;
    late Order order;
    late List<OrderItem> items;

    setUp(() async {
      orders = OrderRepository(db);
      upload = SyncEngine(db, server);
      await seedCatalog(db);
      final product = (await db.select(db.products).get()).first;
      client = await ClientRepository(db).create(clientInput('Mercado'));
      order = await orders.create(
        OrderDraft(
          clientId: client.id,
          lines: [
            OrderLine.fromProduct(product, quantity: 2),
            OrderLine.fromProduct(product, saleUnit: SaleUnit.unit),
          ],
        ),
      );
      items = await orders.items(order.id);
    });

    Future<OrderSummary> summary() async =>
        (await orders.watchAll().first).single;

    test(
      'a versão do servidor substitui a local e o vendedor é avisado',
      () async {
        await upload.run();
        await download.run();
        expect((await summary()).syncState, SyncState.sent);

        // A administradora muda a quantidade de um item e tira o outro.
        server.adminEdit(
          order.id,
          order: {'total_cents': 3 * 149 * 12, 'notes': 'ajustado'},
          itemChanges: [
            {'id': items[0].id, 'quantity': 3},
            {'id': items[1].id, 'deleted_at': _created},
          ],
        );
        await download.run();

        final local = await orders.find(order.id);
        expect(local.notes, 'ajustado');
        expect(local.revision, 1);
        expect(local.lastEditedBy, 'admin-1');
        expect(local.totalCents, 3 * 149 * 12);
        final active = await orders.items(order.id);
        expect(active.single.quantity, 3);
        expect((await summary()).syncState, SyncState.conflict);

        await orders.acknowledgeAdminEdit(order.id);
        expect((await summary()).syncState, SyncState.sent);
      },
    );

    test('pedido novo no aparelho não gera aviso', () async {
      await upload.run();
      await download.run();

      expect(await db.readState(conflictKey(order.id)), isNull);
    });

    test('envio recusado por conflict: baixa a versão do servidor', () async {
      // O servidor gravou o pedido, mas a resposta se perdeu.
      server.loseResponses = 1; // cliente
      await upload.run(force: true);
      server.onReceive = (call) async {
        if (call.startsWith('order:')) server.loseResponses = 1;
      };
      await upload.run(force: true);
      server.onReceive = null;
      expect(server.orders, hasLength(1));
      expect(await db.pendingCount(), greaterThan(0));

      // A administradora edita; o download pula o pedido (ainda na outbox).
      server.adminEdit(order.id, order: {'notes': 'versão dela'});
      await download.run();
      expect((await orders.find(order.id)).notes, isNull);

      // O marcador dos pedidos passa bem à frente do pedido editado.
      server.now = server.now.add(const Duration(hours: 1));
      server.put('orders', orderRow('o-later', seller.id, client.id, 99));
      await download.run();

      // O reenvio é recusado; a versão dela chega sem esperar o marcador.
      final report = await upload.run(force: true);
      expect(report.conflicts, 1);
      expect(await db.pendingCount(), 0);
      await download.run();

      expect((await orders.find(order.id)).notes, 'versão dela');
      expect(
        (await orders.watchAll().first)
            .firstWhere((s) => s.order.id == order.id)
            .syncState,
        SyncState.conflict,
      );
      expect(server.fetches, contains('orders:ids'));
    });
  });
}
