import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rebel_sales/core/database/app_database.dart';

import '../../generated_migrations/schema.dart';

const _date = "'2026-12-07T12:00:00.000Z'";

void main() {
  late SchemaVerifier verifier;

  setUpAll(() => verifier = SchemaVerifier(GeneratedHelper()));

  for (final from in [1, 2, 3, 4, 5]) {
    test('migrar da versão $from para a 6 chega ao esquema esperado', () async {
      final connection = await verifier.startAt(from);
      final db = AppDatabase(connection);
      addTearDown(db.close);

      await verifier.migrateAndValidate(db, 6);
    });
  }

  test('a migração da versão 1 mantém clientes e outbox já gravados', () async {
    final schema = await verifier.schemaAt(1);
    schema.rawDatabase
      ..execute(
        'INSERT INTO clients (id, created_at, updated_at, protocol, owner_name,'
        ' business_name, street, number, city, phone) VALUES'
        " ('c1', $_date, $_date,"
        " 'C-0001', 'Maria', 'Mercado', 'Rua A', '1', 'Campinas', '1999')",
      )
      ..execute(
        'INSERT INTO outbox (entity, record_id, operation, payload, created_at)'
        " VALUES ('clients', 'c1', 'upsert', '{}', $_date)",
      );

    final db = AppDatabase(schema.newConnection());
    addTearDown(db.close);

    expect((await db.select(db.clients).getSingle()).protocol, 'C-0001');
    expect(await db.select(db.outbox).get(), hasLength(1));
    expect(await db.select(db.orders).get(), isEmpty);
    expect(await db.select(db.orderDrafts).get(), isEmpty);
    expect(await db.select(db.syncState).get(), isEmpty);
  });

  test('a migração da versão 3 para a 4 mantém tudo o que já existe', () async {
    final schema = await verifier.schemaAt(3);
    schema.rawDatabase
      ..execute(
        'INSERT INTO categories (id, created_at, updated_at, name)'
        " VALUES ('cat1', $_date, $_date, 'Bebidas')",
      )
      ..execute(
        'INSERT INTO products (id, created_at, updated_at, code, category_id,'
        ' name, units_per_pack, unit_price_cents) VALUES'
        " ('p1', $_date, $_date, '100', 'cat1', 'Suco', 12, 350)",
      )
      ..execute(
        'INSERT INTO clients (id, created_at, updated_at, protocol, owner_name,'
        ' business_name, street, number, city, phone) VALUES'
        " ('c1', $_date, $_date,"
        " 'C-0001', 'Maria', 'Mercado', 'Rua A', '1', 'Campinas', '1999')",
      )
      ..execute(
        'INSERT INTO orders (id, created_at, updated_at, client_id, number,'
        ' status, total_cents, ordered_at) VALUES'
        " ('o1', $_date, $_date, 'c1', 1, 'confirmed', 4200, $_date)",
      )
      ..execute(
        'INSERT INTO order_items (id, created_at, updated_at, order_id,'
        ' product_id, product_code, product_name, sale_unit, quantity,'
        ' units_per_pack, list_price_cents, price_cents) VALUES'
        " ('i1', $_date, $_date, 'o1', 'p1', '100', 'Suco', 'pack', 1, 12,"
        ' 4200, 4200)',
      )
      ..execute(
        'INSERT INTO outbox (entity, record_id, operation, payload, created_at)'
        " VALUES ('orders', 'o1', 'upsert', '{\"id\":\"o1\"}', $_date)",
      )
      ..execute(
        "INSERT INTO order_drafts (id, payload) VALUES (1, '{\"lines\":[]}')",
      )
      ..execute(
        "INSERT INTO counters (name, value) VALUES ('order_number', 1),"
        " ('client_protocol', 1)",
      );

    final db = AppDatabase(schema.newConnection());
    addTearDown(db.close);

    expect((await db.select(db.products).getSingle()).unitPriceCents, 350);
    expect((await db.select(db.clients).getSingle()).protocol, 'C-0001');
    final order = await db.select(db.orders).getSingle();
    expect(order.number, 1);
    expect(order.sellerId, isNull);
    expect((await db.select(db.orderItems).getSingle()).priceCents, 4200);
    expect((await db.select(db.outbox).getSingle()).payload, '{"id":"o1"}');
    expect(
      (await db.select(db.orderDrafts).getSingle()).payload,
      '{"lines":[]}',
    );
    expect(await db.select(db.counters).get(), hasLength(2));
    expect(await db.select(db.syncState).get(), isEmpty);
  });

  test(
    'a migração da versão 5 para a 6 aprova os clientes já gravados',
    () async {
      final schema = await verifier.schemaAt(5);
      schema.rawDatabase.execute(
        'INSERT INTO clients (id, created_at, updated_at, protocol, owner_name,'
        ' business_name, street, number, city, phone) VALUES'
        " ('c1', $_date, $_date,"
        " 'C-0001', 'Maria', 'Mercado', 'Rua A', '1', 'Campinas', '1999')",
      );

      final db = AppDatabase(schema.newConnection());
      addTearDown(db.close);

      final client = await db.select(db.clients).getSingle();
      expect(client.status, 'approved');
      expect(client.mergedInto, isNull);
      expect(await db.select(db.salesRoutes).get(), isEmpty);
      expect(await db.select(db.routeStops).get(), isEmpty);
    },
  );
}
