import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rebel_sales/core/database/app_database.dart';
import 'package:rebel_sales/features/catalog/data/seed_catalog.dart';
import 'package:rebel_sales/features/clients/data/client_repository.dart';
import 'package:rebel_sales/features/clients/domain/client_input.dart';
import 'package:rebel_sales/features/orders/data/order_repository.dart';
import 'package:rebel_sales/features/orders/domain/order_draft.dart';
import 'package:rebel_sales/features/orders/domain/order_summary.dart';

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
  late OrderRepository repository;
  late Client client;
  late Product water; // 149 centavos, fardo com 12
  late Product juice; // 849 centavos, fardo com 12

  Future<void> prepare() async {
    repository = OrderRepository(db);
    await seedCatalog(db);
    client = await ClientRepository(db).create(clientInput);
    final products = await db.select(db.products).get();
    water = products.firstWhere((p) => p.code == '010001');
    juice = products.firstWhere((p) => p.code == '010015');
  }

  setUp(() async {
    db = memoryDatabase();
    await prepare();
  });
  tearDown(() => db.close());

  OrderDraft draft(List<OrderLine> lines) =>
      OrderDraft(clientId: client.id, lines: lines);

  Future<OrderSummary> summary() async =>
      (await repository.watchAll().first).single;

  test('fardo vale as unidades vezes o preço unitário', () {
    final pack = OrderLine.fromProduct(water, quantity: 2);
    final unit = OrderLine.fromProduct(
      water,
      saleUnit: SaleUnit.unit,
      quantity: 3,
    );

    expect(pack.priceCents, 149 * 12);
    expect(pack.totalCents, 149 * 12 * 2);
    expect(unit.totalCents, 149 * 3);
    expect(orderTotalCents([pack, unit]), 149 * 27);
  });

  test('o rascunho guarda o pedido sem número e sem entrar na fila', () async {
    await repository.saveDraft(
      OrderDraft(
        clientId: client.id,
        lines: [
          OrderLine.fromProduct(water, quantity: 2).copyWith(priceCents: 1700),
        ],
        paymentMethod: 'Pix',
        notes: 'Entregar cedo',
      ),
    );

    final saved = (await repository.loadDraft())!;

    expect(saved.clientId, client.id);
    expect(saved.paymentMethod, 'Pix');
    expect(saved.notes, 'Entregar cedo');
    expect(saved.lines.single.productId, water.id);
    expect(saved.lines.single.quantity, 2);
    expect(saved.lines.single.priceCents, 1700);
    expect(saved.lines.single.listPriceCents, 149 * 12);
    expect(await repository.watchAll().first, isEmpty);
    expect(await db.select(db.outbox).get(), hasLength(1)); // só o cliente
  });

  test('o rascunho não consome número e some ao confirmar', () async {
    await repository.saveDraft(draft([OrderLine.fromProduct(water)]));
    await repository.saveDraft(draft([OrderLine.fromProduct(juice)]));
    expect(await db.select(db.orderDrafts).get(), hasLength(1));
    await repository.discardDraft();
    await repository.saveDraft(draft([OrderLine.fromProduct(water)]));

    final order = await repository.create((await repository.loadDraft())!);

    expect(order.number, 1);
    expect(await repository.loadDraft(), isNull);
  });

  test('se a confirmação falhar, o rascunho continua', () async {
    final broken = OrderDraft(
      clientId: 'cliente-que-nao-existe',
      lines: [OrderLine.fromProduct(water)],
    );
    await repository.saveDraft(broken);

    await expectLater(repository.create(broken), throwsA(anything));

    expect(await repository.loadDraft(), isNotNull);
  });

  test('grava pedido, itens, número e total', () async {
    final order = await repository.create(
      draft([
        OrderLine.fromProduct(water, quantity: 2),
        OrderLine.fromProduct(
          juice,
          saleUnit: SaleUnit.unit,
          quantity: 3,
        ).copyWith(priceCents: 800),
      ]),
    );

    expect(order.number, 1);
    expect(order.status, OrderStatus.confirmed);
    expect(order.totalCents, 149 * 24 + 800 * 3);
    expect(order.sellerId, isNull);
    expect(order.revision, 0);
    expect(order.paymentMethod, isNull);

    final items = await repository.items(order.id);
    expect(items.map((i) => i.productName), [water.name, juice.name]);
    expect(items.last.listPriceCents, 849);
    expect(items.last.priceCents, 800);

    final second = await repository.create(
      draft([OrderLine.fromProduct(water)]),
    );
    expect(second.number, 2);
  });

  test('cada registro vai para a outbox', () async {
    await repository.create(
      draft([OrderLine.fromProduct(water), OrderLine.fromProduct(juice)]),
    );

    final entities = (await db.select(db.outbox).get()).map((e) => e.entity);
    expect(entities, ['clients', 'orders', 'order_items', 'order_items']);
  });

  test('mudar o catálogo não altera o pedido', () async {
    final order = await repository.create(
      draft([OrderLine.fromProduct(water)]),
    );

    await (db.update(db.products)..where((p) => p.id.equals(water.id))).write(
      const ProductsCompanion(
        name: Value('Outro nome'),
        unitPriceCents: Value(999),
      ),
    );

    final line = OrderLine.fromItem((await repository.items(order.id)).single);
    expect(line.productName, water.name);
    expect(line.priceCents, 149 * 12);
    expect(line.listPriceFor(SaleUnit.unit), 149);
  });

  test('editar muda, remove e acrescenta itens e recalcula o total', () async {
    final order = await repository.create(
      draft([OrderLine.fromProduct(water), OrderLine.fromProduct(juice)]),
    );
    final first = OrderLine.fromItem((await repository.items(order.id)).first);

    final edited = await repository.update(
      order.id,
      draft([
        first.copyWith(quantity: 5, priceCents: 1700),
        OrderLine.fromProduct(juice, saleUnit: SaleUnit.unit),
      ]),
    );

    expect(edited.number, order.number);
    expect(edited.orderedAt, order.orderedAt);
    expect(edited.revision, 0);
    expect(edited.totalCents, 1700 * 5 + 849);
    final items = await repository.items(order.id);
    expect(items.map((i) => i.quantity), [5, 1]);

    // O item removido continua no banco, marcado como excluído.
    final all = await db.select(db.orderItems).get();
    expect(all, hasLength(3));
    expect(all.where((i) => i.deletedAt != null), hasLength(1));
    // Uma linha na outbox por registro.
    expect(await db.select(db.outbox).get(), hasLength(5));
  });

  test('cancelar mantém o pedido e bloqueia novas alterações', () async {
    final lines = [OrderLine.fromProduct(water)];
    final order = await repository.create(draft(lines));

    final cancelled = await repository.cancel(order.id);

    expect(cancelled.status, OrderStatus.cancelled);
    expect((await summary()).canChange, isFalse);
    await expectLater(
      repository.update(order.id, draft(lines)),
      throwsA(isA<OrderLockedException>()),
    );
    await expectLater(
      repository.cancel(order.id),
      throwsA(isA<OrderLockedException>()),
    );
  });

  test('pedido enviado não pode ser alterado pelo vendedor', () async {
    final lines = [OrderLine.fromProduct(water)];
    final order = await repository.create(draft(lines));
    expect((await summary()).syncState, SyncState.pending);

    // O envio, no M3, remove as linhas da fila.
    await db.delete(db.outbox).go();

    expect((await summary()).syncState, SyncState.sent);
    expect((await summary()).canChange, isFalse);
    await expectLater(
      repository.update(order.id, draft(lines)),
      throwsA(isA<OrderLockedException>()),
    );
    await expectLater(
      repository.cancel(order.id),
      throwsA(isA<OrderLockedException>()),
    );
  });

  test('a lista acompanha o erro de envio de um item', () async {
    await repository.create(draft([OrderLine.fromProduct(water)]));
    final states = repository.watchAll().map((l) => l.single.syncState);
    final expectation = expectLater(
      states,
      emitsInOrder([SyncState.pending, SyncState.error]),
    );
    await pumpEventQueue();

    await (db.update(db.outbox)..where((o) => o.entity.equals('order_items')))
        .write(const OutboxCompanion(lastError: Value('falhou')));

    await expectation;
  });

  test('recusa pedido sem itens ou com quantidade zero', () async {
    expect(() => repository.create(draft([])), throwsArgumentError);
    expect(
      () =>
          repository.create(draft([OrderLine.fromProduct(water, quantity: 0)])),
      throwsArgumentError,
    );
    expect(await db.select(db.orders).get(), isEmpty);
  });

  test('falha no meio não deixa pedido pela metade', () async {
    final broken = OrderLine(
      productId: 'nao-existe',
      productCode: 'x',
      productName: 'x',
      saleUnit: SaleUnit.unit,
      quantity: 1,
      unitsPerPack: 1,
      unitListPriceCents: 1,
      priceCents: 1,
    );

    await expectLater(
      repository.create(draft([OrderLine.fromProduct(water), broken])),
      throwsA(anything),
    );

    expect(await db.select(db.orders).get(), isEmpty);
    expect(await db.select(db.orderItems).get(), isEmpty);
    expect(await db.select(db.outbox).get(), hasLength(1)); // só o cliente
  });

  test('pedido sobrevive a fechar e reabrir o banco', () async {
    final folder = Directory.systemTemp.createTempSync('rebel_sales_test');
    // Fecha antes de apagar: o Windows não apaga arquivo aberto.
    addTearDown(() async {
      await db.close();
      folder.deleteSync(recursive: true);
    });
    final file = File('${folder.path}/db.sqlite');
    await db.close();
    db = AppDatabase(NativeDatabase(file));
    await prepare();
    await repository.create(draft([OrderLine.fromProduct(water)]));
    await db.close();

    db = AppDatabase(NativeDatabase(file));
    repository = OrderRepository(db);

    expect((await summary()).order.totalCents, 149 * 12);
  });

  test('filtra por cliente e por período', () async {
    await repository.create(draft([OrderLine.fromProduct(water)]));
    final all = await repository.watchAll().first;
    final today = DateTime.now();
    final yesterday = today.subtract(const Duration(days: 1));

    expect(filterOrders(all, client: 'central'), hasLength(1));
    expect(filterOrders(all, client: 'maria'), hasLength(1));
    expect(filterOrders(all, client: 'padaria'), isEmpty);
    expect(filterOrders(all, from: today, to: today), hasLength(1));
    expect(filterOrders(all, from: yesterday, to: yesterday), isEmpty);
  });
}
