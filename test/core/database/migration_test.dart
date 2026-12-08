import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rebel_sales/core/database/app_database.dart';

import '../../generated_migrations/schema.dart';

void main() {
  late SchemaVerifier verifier;

  setUpAll(() => verifier = SchemaVerifier(GeneratedHelper()));

  for (final from in [1, 2]) {
    test('migrar da versão $from para a 3 chega ao esquema esperado', () async {
      final connection = await verifier.startAt(from);
      final db = AppDatabase(connection);
      addTearDown(db.close);

      await verifier.migrateAndValidate(db, 3);
    });
  }

  test('a migração mantém clientes e outbox já gravados', () async {
    final schema = await verifier.schemaAt(1);
    schema.rawDatabase
      ..execute(
        'INSERT INTO clients (id, created_at, updated_at, protocol, owner_name,'
        ' business_name, street, number, city, phone) VALUES'
        " ('c1', '2026-12-07T12:00:00.000Z', '2026-12-07T12:00:00.000Z',"
        " 'C-0001', 'Maria', 'Mercado', 'Rua A', '1', 'Campinas', '1999')",
      )
      ..execute(
        'INSERT INTO outbox (entity, record_id, operation, payload, created_at)'
        " VALUES ('clients', 'c1', 'upsert', '{}', '2026-12-07T12:00:00.000Z')",
      );

    final db = AppDatabase(schema.newConnection());
    addTearDown(db.close);

    expect((await db.select(db.clients).getSingle()).protocol, 'C-0001');
    expect(await db.select(db.outbox).get(), hasLength(1));
    expect(await db.select(db.orders).get(), isEmpty);
    expect(await db.select(db.orderDrafts).get(), isEmpty);
  });
}
