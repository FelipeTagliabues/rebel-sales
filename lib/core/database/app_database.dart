import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import 'tables.dart';

export 'tables.dart' show OutboxOperation;

part 'app_database.g.dart';

@DriftDatabase(tables: [Categories, Products, Clients, Outbox, Counters])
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

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    beforeOpen: (details) => customStatement('PRAGMA foreign_keys = ON'),
  );
}
