import 'package:drift/drift.dart';

import 'package:rebel_sales/core/database/app_database.dart';

/// Catálogo fictício só para testes (o app baixa o catálogo do servidor; o
/// mesmo catálogo está em supabase/setup/seed_catalog.sql).
///
/// Os ids são fixos: rodar de novo não duplica nem desfaz alterações.
/// Nada vai para a `outbox`, porque o catálogo não nasce no aparelho.
Future<void> seedCatalog(AppDatabase db) {
  return db.transaction(() async {
    for (final (index, name) in _categories.indexed) {
      await db
          .into(db.categories)
          .insert(
            CategoriesCompanion.insert(
              id: Value(_categoryId(index + 1)),
              name: name,
              sortOrder: Value(index + 1),
            ),
            onConflict: DoNothing(),
          );
    }
    for (final (index, product) in _products.indexed) {
      final (category, code, name, description, units, cents, photo) = product;
      await db
          .into(db.products)
          .insert(
            ProductsCompanion.insert(
              id: Value(_productId(index + 1)),
              categoryId: _categoryId(category),
              code: code,
              name: name,
              description: Value(description),
              unitsPerPack: units,
              unitPriceCents: cents,
              imagePath: Value(
                photo == null ? null : 'assets/catalog/$photo.jpg',
              ),
            ),
            onConflict: DoNothing(),
          );
    }
  });
}

String _categoryId(int n) => 'c0000000-0000-4000-8000-${_suffix(n)}';

String _productId(int n) => 'd0000000-0000-4000-8000-${_suffix(n)}';

String _suffix(int n) => '$n'.padLeft(12, '0');

const _categories = ['Bebidas', 'Mercearia', 'Limpeza'];

// Acrescentar produto novo sempre no fim: o id vem da posição.
// (categoria, código, nome, descrição, unidades por fardo, centavos, foto)
const _products = <(int, String, String, String, int, int, String?)>[
  (1, '010001', 'Água mineral 500 ml', 'Sem gás', 12, 149, 'agua'),
  (1, '010002', 'Água mineral 1,5 L', 'Sem gás', 6, 299, 'agua'),
  (1, '010015', 'Suco de laranja 1 L', 'Pronto para beber', 12, 849, 'suco'),
  (1, '010016', 'Néctar de laranja 200 ml', 'Caixinha', 24, 179, 'suco'),
  (2, '020003', 'Arroz branco 5 kg', 'Tipo 1, longo fino', 6, 2790, 'arroz'),
  (2, '020004', 'Arroz branco 1 kg', 'Tipo 1, longo fino', 12, 649, 'arroz'),
  (2, '020021', 'Feijão carioca 1 kg', 'Tipo 1', 12, 829, 'feijao'),
  (2, '020040', 'Café torrado e moído 500 g', 'Tradicional', 12, 2149, 'cafe'),
  (2, '020055', 'Sal refinado 1 kg', 'Iodado', 24, 289, null),
  (3, '030002', 'Detergente líquido 500 ml', 'Neutro', 24, 259, 'limpeza'),
  (3, '030010', 'Água sanitária 1 L', 'Uso geral', 12, 399, 'limpeza'),
  (3, '030018', 'Amaciante 2 L', 'Perfume suave', 6, 1190, 'limpeza'),
];
