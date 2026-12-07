import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rebel_sales/core/database/app_database.dart';
import 'package:rebel_sales/features/catalog/data/seed_catalog.dart';
import 'package:rebel_sales/features/catalog/ui/product_image.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  test('rodar duas vezes não duplica', () async {
    await seedCatalog(db);
    await seedCatalog(db);

    expect(await db.select(db.categories).get(), hasLength(3));
    expect(await db.select(db.products).get(), hasLength(12));
  });

  test('rodar de novo não desfaz alteração nem exclusão', () async {
    await seedCatalog(db);
    final first = (await db.select(db.products).get()).first;
    await (db.update(db.products)..where((p) => p.id.equals(first.id))).write(
      ProductsCompanion(
        unitPriceCents: const Value(999),
        deletedAt: Value(DateTime.now().toUtc()),
      ),
    );

    await seedCatalog(db);

    final after = await (db.select(
      db.products,
    )..where((p) => p.id.equals(first.id))).getSingle();
    expect(after.unitPriceCents, 999);
    expect(after.deletedAt, isNotNull);
  });

  test('códigos únicos e fardos de 6, 12 e 24', () async {
    await seedCatalog(db);
    final products = await db.select(db.products).get();

    expect(products.map((p) => p.code).toSet(), hasLength(products.length));
    expect(products.map((p) => p.unitsPerPack).toSet(), {6, 12, 24});
  });

  test('toda foto existe e é leve', () async {
    await seedCatalog(db);
    final products = await db.select(db.products).get();

    for (final path in products.map((p) => p.imagePath).nonNulls) {
      final file = File(path);
      expect(file.existsSync(), isTrue, reason: path);
      expect(file.lengthSync(), lessThan(60 * 1024), reason: path);
    }
  });

  test('a carga não entra na outbox', () async {
    await seedCatalog(db);

    expect(await db.select(db.outbox).get(), isEmpty);
  });

  test('image_path aceita asset e arquivo baixado', () {
    expect(productImageProvider('assets/catalog/cafe.jpg'), isA<AssetImage>());
    expect(productImageProvider('/data/fotos/1.jpg'), isA<FileImage>());
  });
}
