import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rebel_sales/core/database/app_database.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<Category> insertCategory() => db
      .into(db.categories)
      .insertReturning(CategoriesCompanion.insert(name: 'Bebidas'));

  ProductsCompanion product(
    String categoryId, {
    int unitsPerPack = 12,
    int unitPriceCents = 350,
  }) => ProductsCompanion.insert(
    code: '001',
    categoryId: categoryId,
    name: 'Suco',
    unitsPerPack: unitsPerPack,
    unitPriceCents: unitPriceCents,
  );

  ClientsCompanion client() => ClientsCompanion.insert(
    protocol: 'C-0001',
    ownerName: 'Maria da Silva',
    businessName: 'Mercado Central',
    street: 'Rua A',
    number: 's/n',
    city: 'Campinas',
    phone: '19999990000',
  );

  OutboxCompanion outboxEntry(String recordId) => OutboxCompanion.insert(
    entity: 'clients',
    recordId: recordId,
    operation: OutboxOperation.upsert,
    payload: '{}',
  );

  test('gera UUID v4 e datas em UTC; não nasce excluído', () async {
    final category = await insertCategory();

    expect(
      category.id,
      matches(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab]'),
    );
    expect(category.createdAt.isUtc, isTrue);
    expect(category.updatedAt.isUtc, isTrue);
    expect(category.deletedAt, isNull);
  });

  test('grava datas como texto ISO 8601 em UTC', () async {
    await insertCategory();

    final row = await db
        .customSelect('SELECT created_at FROM categories')
        .getSingle();

    expect(row.read<String>('created_at'), matches(r'^\d{4}-\d\d-\d\dT.*Z$'));
  });

  test('cliente pode ser gravado sem vendedor', () async {
    final saved = await db.into(db.clients).insertReturning(client());

    expect(saved.sellerId, isNull);
  });

  test('produto guarda preço em centavos e nasce ativo', () async {
    final category = await insertCategory();

    final saved = await db
        .into(db.products)
        .insertReturning(product(category.id));

    expect(saved.unitPriceCents, 350);
    expect(saved.active, isTrue);
    expect(saved.imagePath, isNull);
  });

  test('recusa produto de categoria inexistente', () async {
    await expectLater(
      db.into(db.products).insert(product('nao-existe')),
      throwsA(isA<SqliteException>()),
    );
  });

  test('recusa fardo sem unidades e preço negativo', () async {
    final category = await insertCategory();

    for (final invalid in [
      product(category.id, unitsPerPack: 0),
      product(category.id, unitPriceCents: -1),
    ]) {
      await expectLater(
        db.into(db.products).insert(invalid),
        throwsA(isA<SqliteException>()),
      );
    }
  });

  test('exclusão lógica mantém a linha', () async {
    final category = await insertCategory();

    await db
        .update(db.categories)
        .write(CategoriesCompanion(deletedAt: Value(DateTime.now().toUtc())));

    final all = await db.select(db.categories).get();
    expect(all.single.id, category.id);
    expect(all.single.deletedAt, isNotNull);
  });

  test('outbox mantém a ordem de gravação', () async {
    await db.into(db.outbox).insert(outboxEntry('primeiro'));
    await db.into(db.outbox).insert(outboxEntry('segundo'));

    final entries = await (db.select(
      db.outbox,
    )..orderBy([(o) => OrderingTerm.asc(o.id)])).get();

    expect(entries.map((e) => e.recordId), ['primeiro', 'segundo']);
    expect(entries.first.attempts, 0);
  });

  test('falha na transação não deixa cliente sem outbox', () async {
    await expectLater(
      db.transaction(() async {
        await db.into(db.clients).insert(client());
        await db.into(db.outbox).insert(outboxEntry('x'));
        throw StateError('falha');
      }),
      throwsStateError,
    );

    expect(await db.select(db.clients).get(), isEmpty);
    expect(await db.select(db.outbox).get(), isEmpty);
  });
}
