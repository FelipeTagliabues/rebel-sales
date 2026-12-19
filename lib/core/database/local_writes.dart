import 'dart:convert';

import 'package:drift/drift.dart';

import 'app_database.dart';

/// Gravações auxiliares. Chamar sempre dentro de uma transação.
extension LocalWrites on AppDatabase {
  /// Próximo número do contador [name], começando em 1.
  Future<int> nextCounter(String name) async {
    final current = await (select(
      counters,
    )..where((c) => c.name.equals(name))).getSingleOrNull();
    final next = (current?.value ?? 0) + 1;
    await into(
      counters,
    ).insertOnConflictUpdate(CountersCompanion.insert(name: name, value: next));
    return next;
  }

  /// Coloca o registro na fila de envio.
  ///
  /// Há uma linha por registro: gravar de novo atualiza os dados no lugar.
  /// O envio (M3) ordena por tipo: clientes, pedidos e depois itens.
  Future<void> enqueue(
    String entity,
    String recordId,
    Insertable<Object?> row,
  ) async {
    final payload = jsonEncode(rowToJson(row));
    final updated =
        await (update(outbox)..where(
              (o) => o.entity.equals(entity) & o.recordId.equals(recordId),
            ))
            .write(
              OutboxCompanion(
                payload: Value(payload),
                attempts: const Value(0),
                lastError: const Value(null),
                nextAttemptAt: const Value(null),
                permanent: const Value(false),
              ),
            );
    if (updated > 0) return;
    await into(outbox).insert(
      OutboxCompanion.insert(
        entity: entity,
        recordId: recordId,
        operation: OutboxOperation.upsert,
        payload: payload,
      ),
    );
  }
}

/// A linha com os nomes das colunas (`seller_id`), como no servidor.
Map<String, Object?> rowToJson(Insertable<Object?> row) {
  return row.toColumns(false).map((column, expression) {
    final value = (expression as Variable).value;
    return MapEntry(
      column,
      value is DateTime ? value.toUtc().toIso8601String() : value,
    );
  });
}
