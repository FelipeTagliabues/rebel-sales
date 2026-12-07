import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import 'seed_catalog.dart';

final catalogSeedProvider = FutureProvider<void>(
  (ref) => seedCatalog(ref.watch(databaseProvider)),
);

/// Produtos ativos e não excluídos, em ordem de código.
final productsProvider = StreamProvider<List<Product>>((ref) async* {
  final db = ref.watch(databaseProvider);
  await ref.watch(catalogSeedProvider.future);

  final query = db.select(db.products)
    ..where((p) => p.deletedAt.isNull() & p.active.equals(true))
    ..orderBy([(p) => OrderingTerm.asc(p.code)]);
  yield* query.watch();
});
