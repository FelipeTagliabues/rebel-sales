import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_provider.dart';
import '../../../core/format.dart';
import '../domain/catalog.dart';
import 'seed_catalog.dart';

final catalogSeedProvider = FutureProvider<void>(
  (ref) => seedCatalog(ref.watch(databaseProvider)),
);

/// Produtos ativos e não excluídos, agrupados por categoria.
final catalogProvider = StreamProvider<List<CatalogSection>>((ref) async* {
  final db = ref.watch(databaseProvider);
  await ref.watch(catalogSeedProvider.future);

  final query =
      db.select(db.products).join([
          innerJoin(
            db.categories,
            db.categories.id.equalsExp(db.products.categoryId),
          ),
        ])
        ..where(
          db.products.deletedAt.isNull() &
              db.products.active.equals(true) &
              db.categories.deletedAt.isNull(),
        )
        ..orderBy([
          OrderingTerm.asc(db.categories.sortOrder),
          OrderingTerm.asc(db.categories.name),
        ]);

  yield* query.watch().map((rows) {
    final sections = <String, CatalogSection>{};
    for (final row in rows) {
      final category = row.readTable(db.categories);
      sections
          .putIfAbsent(category.id, () => CatalogSection(category, []))
          .products
          .add(row.readTable(db.products));
    }
    for (final section in sections.values) {
      section.products.sort((a, b) => compareNames(a.name, b.name));
    }
    return sections.values.toList();
  });
});
