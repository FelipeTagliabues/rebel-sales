import 'package:drift/drift.dart' hide isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:rebel_sales/core/database/app_database.dart';

import '../../support/seed_catalog.dart';

import 'package:rebel_sales/features/clients/data/client_repository.dart';
import 'package:rebel_sales/features/orders/data/order_repository.dart';
import 'package:rebel_sales/features/orders/domain/order_draft.dart';
import 'package:rebel_sales/features/orders/domain/order_stats.dart';

import '../../support/test_app.dart';
import 'order_repository_test.dart' show clientInput;

void main() {
  test('resumo de hoje ignora cancelados e outros dias; '
      'pendentes contam todos os não enviados', () async {
    final db = memoryDatabase();
    addTearDown(db.close);
    await seedCatalog(db);
    final client = await ClientRepository(db).create(clientInput);
    final water = (await db.select(db.products).get()).firstWhere(
      (p) => p.code == '010001',
    );
    final repository = OrderRepository(db);
    OrderDraft draft(int quantity) => OrderDraft(
      clientId: client.id,
      lines: [OrderLine.fromProduct(water, quantity: quantity)],
    );

    await repository.create(draft(1)); // 17,88
    await repository.create(draft(2)); // 35,76
    final cancelled = await repository.create(draft(5));
    await repository.cancel(cancelled.id);
    final yesterday = await repository.create(draft(3));
    await (db.update(db.orders)..where((o) => o.id.equals(yesterday.id))).write(
      OrdersCompanion(
        orderedAt: Value(
          DateTime.now().subtract(const Duration(days: 1)).toUtc(),
        ),
      ),
    );

    final stats = dayStats(await repository.watchAll().first, DateTime.now());

    expect(stats.orderCount, 2);
    expect(stats.totalCents, 149 * 12 * 3);
    expect(stats.pendingCount, 4);
  });

  test('atendidos hoje: clientes com pedido não cancelado no dia', () async {
    final db = memoryDatabase();
    addTearDown(db.close);
    await seedCatalog(db);
    final clients = ClientRepository(db);
    final served = await clients.create(clientInput);
    final cancelledOnly = await clients.create(clientInput);
    final water = (await db.select(db.products).get()).first;
    final repository = OrderRepository(db);
    OrderDraft draft(String clientId) => OrderDraft(
      clientId: clientId,
      lines: [OrderLine.fromProduct(water, quantity: 1)],
    );

    await repository.create(draft(served.id));
    await repository.create(draft(served.id));
    final cancelled = await repository.create(draft(cancelledOnly.id));
    await repository.cancel(cancelled.id);

    final orders = await repository.watchAll().first;
    expect(servedClientIds(orders, DateTime.now()), {served.id});
    expect(
      servedClientIds(orders, DateTime.now().add(const Duration(days: 1))),
      isEmpty,
    );
  });
}
