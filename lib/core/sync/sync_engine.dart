import 'dart:convert';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../database/app_database.dart';
import '../database/device_state.dart';
import '../database/local_writes.dart';
import 'download_engine.dart' show refetchKey;
import 'sync_errors.dart';
import 'sync_gateway.dart';

/// Espera antes da próxima tentativa, depois de [attempts] falhas seguidas:
/// 15 s, 30 s, 1 min, 2 min... até 5 min.
Duration retryDelay(int attempts) {
  final seconds = 15 * pow(2, max(0, attempts - 1)).toInt();
  return Duration(seconds: min(seconds, 300));
}

/// Texto do erro para o vendedor.
String describeSendError(Object error) {
  if (error is PostgrestException) {
    final code = error.code;
    return code == null ? error.message : '$code: ${error.message}';
  }
  return 'Sem conexão com o servidor. Vai tentar de novo.';
}

/// O que um ciclo de envio fez.
class SyncReport {
  const SyncReport({
    this.sent = 0,
    this.failed = 0,
    this.conflicts = 0,
    this.offline = false,
  });

  /// Linhas da `outbox` que saíram (clientes, pedidos e itens).
  final int sent;

  /// Registros (cliente ou pedido) cujo envio falhou neste ciclo.
  final int failed;

  /// Pedidos recusados porque a administradora já os alterou.
  final int conflicts;

  /// Falha de requisição: o ciclo parou sem tentar os demais.
  final bool offline;
}

/// Envia a `outbox`: clientes primeiro, depois cada pedido com os itens.
///
/// - Cada registro é enviado pelo id (upsert ou `submit_order`): reenviar
///   nunca duplica.
/// - Enquanto envia, as linhas ficam marcadas (`sending_since`) e o pedido não
///   pode ser editado.
/// - A linha só sai da fila se o registro não mudou durante o envio.
class SyncEngine {
  SyncEngine(this._db, this._gateway, {DateTime Function()? clock})
    : _clock = clock ?? (() => DateTime.now().toUtc());

  final AppDatabase _db;
  final SyncGateway _gateway;
  final DateTime Function() _clock;

  bool _running = false;

  /// Linhas marcadas como "enviando" que ninguém terminou (o app fechou no
  /// meio do envio). Chamar ao iniciar, antes do primeiro ciclo.
  Future<void> recoverInterrupted() => _db.customUpdate(
    'UPDATE outbox SET sending_since = NULL WHERE sending_since IS NOT NULL',
    updates: {_db.outbox},
  );

  /// Um ciclo. Com [force], ignora a espera crescente. Não roda em paralelo
  /// consigo mesmo: se já houver um ciclo, devolve um relatório vazio.
  Future<SyncReport> run({bool force = false}) async {
    if (_running) return const SyncReport();
    _running = true;
    try {
      return await _run(force);
    } finally {
      _running = false;
    }
  }

  Future<SyncReport> _run(bool force) async {
    var report = const SyncReport();
    final now = _clock();

    bool due(OutboxEntry e) =>
        !e.permanent &&
        e.sendingSince == null &&
        (force || e.nextAttemptAt == null || !e.nextAttemptAt!.isAfter(now));

    // 1. Clientes, rotas e paradas de rota, nessa ordem (cada uma aponta para
    // as anteriores). A parada espera se a rota ou o cliente dela ainda não
    // subiu.
    for (final table in rowTables) {
      final rows =
          await (_db.select(_db.outbox)
                ..where((o) => o.entity.equals(table))
                ..orderBy([(o) => OrderingTerm.asc(o.id)]))
              .get();
      final waitingParents = table == 'route_stops'
          ? {
              for (final e in await (_db.select(
                _db.outbox,
              )..where((o) => o.entity.isIn(['clients', 'routes']))).get())
                e.recordId,
            }
          : const <String>{};
      for (final entry in rows.where(due)) {
        if (waitingParents.isNotEmpty) {
          final row = _json(entry.payload);
          if (waitingParents.contains(row['route_id']) ||
              waitingParents.contains(row['client_id'])) {
            continue;
          }
        }
        final step = await _sendRow(table, entry);
        report = _add(report, step);
        if (step.offline) return report;
      }
    }

    // 2. Pedidos, cada um com os seus itens.
    final all = await (_db.select(
      _db.outbox,
    )..orderBy([(o) => OrderingTerm.asc(o.id)])).get();
    final pendingClients = {
      for (final e in all.where((e) => e.entity == 'clients')) e.recordId,
    };
    final groups = <String, List<OutboxEntry>>{};
    for (final e in all) {
      if (e.entity == 'orders') {
        groups.putIfAbsent(e.recordId, () => []).add(e);
      } else if (e.entity == 'order_items') {
        final orderId = _json(e.payload)['order_id'] as String?;
        if (orderId != null) groups.putIfAbsent(orderId, () => []).add(e);
      }
    }
    for (final MapEntry(key: orderId, value: entries) in groups.entries) {
      final head = entries.where((e) => e.entity == 'orders').firstOrNull;
      // Quem decide se o grupo está na hora é a linha do pedido (editar o
      // pedido zera a espera dela). Item sem linha de pedido: o primeiro.
      if (!due(head ?? entries.first)) continue;
      final order = head == null
          ? await _orderFromDb(orderId)
          : _json(head.payload);
      if (order == null) continue;
      // O cliente do pedido vai antes; se ainda está na fila, o pedido espera.
      if (pendingClients.contains(order['client_id'])) continue;
      final step = await _sendOrder(orderId, order, head, entries);
      report = _add(report, step);
      if (step.offline) return report;
    }
    return report;
  }

  Future<SyncReport> _sendRow(String table, OutboxEntry entry) async {
    final snapshot = await _markSending([entry.id]);
    if (snapshot.isEmpty) return const SyncReport();
    final row = snapshot.single;
    try {
      await _gateway.upsertRow(table, _json(row.payload));
    } catch (error) {
      await _fail(snapshot, error);
      return SyncReport(failed: 1, offline: error is! PostgrestException);
    }
    await _finish(snapshot);
    return const SyncReport(sent: 1);
  }

  Future<SyncReport> _sendOrder(
    String orderId,
    Map<String, Object?> order,
    OutboxEntry? head,
    List<OutboxEntry> entries,
  ) async {
    final snapshot = await _markSending([for (final e in entries) e.id]);
    if (snapshot.isEmpty) return const SyncReport();
    // Relê o pedido da fila já marcada: é o que vale daqui em diante.
    final orderRow = snapshot.where((e) => e.entity == 'orders').firstOrNull;
    final orderJson = orderRow == null ? order : _json(orderRow.payload);
    final items = [
      for (final e in snapshot.where((e) => e.entity == 'order_items'))
        _json(e.payload),
    ];
    final SubmitOutcome outcome;
    try {
      outcome = await _gateway.submitOrder(orderJson, items);
    } catch (error) {
      await _fail(snapshot, error);
      return SyncReport(failed: 1, offline: error is! PostgrestException);
    }
    final removed = await _finish(
      snapshot,
      conflictOrderId: outcome == SubmitOutcome.conflict ? orderId : null,
    );
    return SyncReport(
      sent: removed,
      conflicts: outcome == SubmitOutcome.conflict ? 1 : 0,
    );
  }

  /// Marca as linhas como "enviando" e devolve o que elas têm agora. Linhas
  /// que sumiram ou já estão sendo enviadas ficam de fora.
  Future<List<OutboxEntry>> _markSending(List<int> ids) {
    return _db.transaction(() async {
      final now = _clock();
      final rows = await (_db.select(
        _db.outbox,
      )..where((o) => o.id.isIn(ids) & o.sendingSince.isNull())).get();
      await (_db.update(_db.outbox)
            ..where((o) => o.id.isIn(rows.map((r) => r.id))))
          .write(OutboxCompanion(sendingSince: Value(now)));
      return rows;
    });
  }

  /// Sucesso: tira da fila o que não mudou durante o envio. O que mudou fica,
  /// com a tentativa zerada (o `enqueue` já fez isso), para ir de novo.
  Future<int> _finish(List<OutboxEntry> snapshot, {String? conflictOrderId}) {
    return _db.transaction(() async {
      var removed = 0;
      for (final e in snapshot) {
        removed += await (_db.delete(
          _db.outbox,
        )..where((o) => o.id.equals(e.id) & o.payload.equals(e.payload))).go();
        await (_db.update(_db.outbox)..where((o) => o.id.equals(e.id))).write(
          const OutboxCompanion(sendingSince: Value(null)),
        );
      }
      if (conflictOrderId != null) {
        await _db.writeState(
          conflictKey(conflictOrderId),
          _clock().toIso8601String(),
        );
        // A versão do servidor vem no próximo download, sem olhar o marcador.
        await _db.writeState(refetchKey(conflictOrderId), '1');
      }
      return removed;
    });
  }

  /// Falha: guarda o erro, a espera e se é definitiva. Só mexe na linha se
  /// ela continua igual à enviada; se mudou, a nova versão vai de novo logo.
  Future<void> _fail(List<OutboxEntry> snapshot, Object error) {
    final permanent = classifySendError(error) == SendFailure.permanent;
    final message = describeSendError(error);
    return _db.transaction(() async {
      for (final e in snapshot) {
        final attempts = e.attempts + 1;
        await (_db.update(
          _db.outbox,
        )..where((o) => o.id.equals(e.id) & o.payload.equals(e.payload))).write(
          OutboxCompanion(
            attempts: Value(attempts),
            lastError: Value(message),
            permanent: Value(permanent),
            nextAttemptAt: Value(
              permanent ? null : _clock().add(retryDelay(attempts)),
            ),
          ),
        );
        await (_db.update(_db.outbox)..where((o) => o.id.equals(e.id))).write(
          const OutboxCompanion(sendingSince: Value(null)),
        );
      }
    });
  }

  Future<Map<String, Object?>?> _orderFromDb(String orderId) async {
    final order = await (_db.select(
      _db.orders,
    )..where((o) => o.id.equals(orderId))).getSingleOrNull();
    return order == null ? null : rowToJson(order);
  }

  Map<String, Object?> _json(String payload) =>
      (jsonDecode(payload) as Map).cast<String, Object?>();

  SyncReport _add(SyncReport a, SyncReport b) => SyncReport(
    sent: a.sent + b.sent,
    failed: a.failed + b.failed,
    conflicts: a.conflicts + b.conflicts,
    offline: b.offline,
  );
}

/// Tabelas enviadas linha a linha (upsert pelo id), nesta ordem, antes dos
/// pedidos.
const rowTables = ['clients', 'routes', 'route_stops'];
