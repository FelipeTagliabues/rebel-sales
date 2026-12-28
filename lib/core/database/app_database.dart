import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import 'tables.dart';

export 'tables.dart' show OrderStatus, OutboxOperation, SaleUnit;

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    Categories,
    Products,
    Clients,
    Orders,
    OrderItems,
    OrderDrafts,
    Outbox,
    Counters,
    SyncState,
    SalesRoutes,
    RouteStops,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  /// Banco do aparelho, na pasta interna do app (não em "Documentos").
  AppDatabase.onDevice()
    : super(
        driftDatabase(
          name: 'rebel_sales',
          native: const DriftNativeOptions(
            databaseDirectory: getApplicationSupportDirectory,
          ),
        ),
      );

  /// Mudou o esquema? Suba o número, escreva a migração e rode
  /// `drift_dev schema dump` e `schema generate` (ver CLAUDE.md).
  @override
  int get schemaVersion => 6;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (migrator, from, to) async {
      if (from < 2) {
        await migrator.createTable(orders);
        await migrator.createTable(orderItems);
      }
      if (from < 3) {
        await migrator.createTable(orderDrafts);
      }
      if (from < 4) {
        await migrator.createTable(syncState);
      }
      if (from < 5) {
        await migrator.addColumn(outbox, outbox.nextAttemptAt);
        await migrator.addColumn(outbox, outbox.sendingSince);
        await migrator.addColumn(outbox, outbox.permanent);
      }
      if (from < 6) {
        await migrator.addColumn(clients, clients.status);
        await migrator.addColumn(clients, clients.mergedInto);
        await migrator.createTable(salesRoutes);
        await migrator.createTable(routeStops);
      }
    },
    beforeOpen: (details) => customStatement('PRAGMA foreign_keys = ON'),
  );
}
