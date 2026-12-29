import 'package:drift/drift.dart';

import '../database/app_database.dart';
import '../database/device_state.dart';

/// Uma tabela que o app baixa do servidor.
///
/// Para baixar uma tabela nova basta acrescentar uma linha em
/// [downloadTables], na ordem das chaves estrangeiras (quem é referenciado
/// vem antes). O nome da tabela local, o da tabela no servidor e o de
/// `outbox.entity` são o mesmo.
class SyncTableSpec {
  const SyncTableSpec(
    this.name,
    this.table, {
    this.sellerScoped = false,
    this.beforeApply,
  });

  final String name;
  final TableInfo<Table, dynamic> Function(AppDatabase db) table;

  /// Baixa só as linhas com `seller_id` igual ao do dono do aparelho.
  final bool sellerScoped;

  /// Roda antes de gravar cada linha baixada (ainda com a versão antiga no
  /// banco), na mesma transação.
  final Future<void> Function(AppDatabase db, Map<String, Object?> incoming)?
  beforeApply;
}

/// Ordem de download: categorias e produtos, clientes, rotas e paradas,
/// pedidos e itens.
final downloadTables = <SyncTableSpec>[
  SyncTableSpec('categories', (db) => db.categories),
  SyncTableSpec('products', (db) => db.products),
  SyncTableSpec('clients', (db) => db.clients, sellerScoped: true),
  SyncTableSpec('routes', (db) => db.salesRoutes, sellerScoped: true),
  SyncTableSpec('route_stops', (db) => db.routeStops, sellerScoped: true),
  SyncTableSpec(
    'orders',
    (db) => db.orders,
    sellerScoped: true,
    beforeApply: _flagOrderEditedByAdmin,
  ),
  SyncTableSpec('order_items', (db) => db.orderItems),
];

/// Pedido que chega com revisão maior que a do aparelho foi editado pela
/// administradora: a versão do servidor substitui a local e o vendedor é
/// avisado (ver `conflictKey`).
Future<void> _flagOrderEditedByAdmin(
  AppDatabase db,
  Map<String, Object?> incoming,
) async {
  final id = incoming['id'] as String;
  final local = await (db.select(
    db.orders,
  )..where((o) => o.id.equals(id))).getSingleOrNull();
  final revision = (incoming['revision'] as num?)?.toInt() ?? 0;
  if (local != null && revision > local.revision) {
    await db.writeState(
      conflictKey(id),
      DateTime.now().toUtc().toIso8601String(),
    );
  }
}

/// Grava a linha do servidor na tabela local (upsert pelo `id`). Só leva as
/// colunas que a tabela local tem; datas, booleanos e inteiros são
/// convertidos conforme o tipo da coluna.
Future<void> upsertServerRow(
  AppDatabase db,
  TableInfo<Table, dynamic> table,
  Map<String, Object?> row,
) {
  final columns = <String>[];
  final variables = <Variable<Object>>[];
  for (final column in table.$columns) {
    if (!row.containsKey(column.name)) continue;
    final value = row[column.name];
    columns.add(column.name);
    variables.add(
      value == null
          ? const Variable<Object>(null)
          : switch (column.type) {
              DriftSqlType.dateTime => Variable<DateTime>(
                DateTime.parse(value as String).toUtc(),
              ),
              DriftSqlType.bool => Variable<bool>(value as bool),
              DriftSqlType.int => Variable<int>((value as num).toInt()),
              _ => Variable<String>(value as String),
            },
    );
  }
  final name = table.actualTableName;
  final updates = [
    for (final c in columns)
      if (c != 'id') '$c = excluded.$c',
  ];
  return db.customInsert(
    'INSERT INTO $name (${columns.join(', ')}) '
    'VALUES (${List.filled(columns.length, '?').join(', ')}) '
    'ON CONFLICT(id) DO UPDATE SET ${updates.join(', ')}',
    variables: variables,
    updates: {table},
  );
}
