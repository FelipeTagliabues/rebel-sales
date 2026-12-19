import 'package:drift/drift.dart';

import '../database/app_database.dart';
import '../database/device_state.dart';
import 'sync_gateway.dart';
import 'sync_tables.dart';

/// Chave do marcador de download de uma tabela (`sync_state`).
String markerKey(String table) => 'marker:$table';

/// Pedido a baixar de novo pelo id, sem olhar o marcador (por exemplo, depois
/// de o envio ser recusado com `conflict`). Ver [DownloadEngine].
String refetchKey(String orderId) => 'refetch:$orderId';

/// Último erro do download; some quando um download termina bem.
const downloadErrorKey = 'download_error';

class DownloadReport {
  const DownloadReport({
    this.applied = 0,
    this.skipped = 0,
    this.failed = false,
  });

  /// Linhas gravadas no aparelho.
  final int applied;

  /// Linhas ignoradas porque ainda estão na `outbox`.
  final int skipped;

  /// O download parou por falha de requisição (tratada como offline).
  final bool failed;
}

/// Baixa do servidor o que mudou, tabela por tabela ([downloadTables]).
///
/// - Baixa pelo `synced_at`, desde o marcador da tabela menos [window], porque
///   um registro gravado numa transação lenta pode ficar com `synced_at`
///   anterior ao marcador. Gravar de novo a mesma linha não faz mal.
/// - Traz também as linhas com `deleted_at`.
/// - Nunca sobrescreve o que ainda está na `outbox` (nem o que está sendo
///   enviado).
/// - Cada página é gravada, com o novo marcador, numa transação só.
class DownloadEngine {
  DownloadEngine(
    this._db,
    this._gateway, {
    List<SyncTableSpec>? tables,
    this.window = const Duration(minutes: 5),
    this.pageSize = 500,
  }) : _tables = tables ?? downloadTables;

  final AppDatabase _db;
  final SyncGateway _gateway;
  final List<SyncTableSpec> _tables;
  final Duration window;
  final int pageSize;

  bool _running = false;

  Future<DownloadReport> run() async {
    if (_running) return const DownloadReport();
    final owner = await _db.readState(StateKeys.ownerId);
    if (owner == null) return const DownloadReport();
    _running = true;
    try {
      var report = const DownloadReport();
      for (final spec in _tables) {
        report = _add(report, await _downloadTable(spec, owner));
      }
      report = _add(report, await _refetchPending(owner));
      await _db.deleteState(downloadErrorKey);
      return report;
    } catch (error) {
      // Qualquer falha de requisição é tratada como offline: tenta depois.
      await _db.writeState(downloadErrorKey, '$error');
      return const DownloadReport(failed: true);
    } finally {
      _running = false;
    }
  }

  Future<DownloadReport> _downloadTable(
    SyncTableSpec spec,
    String owner,
  ) async {
    final marker = await _db.readState(markerKey(spec.name));
    final since = marker == null
        ? null
        : DateTime.parse(marker).subtract(window).toUtc().toIso8601String();
    var report = const DownloadReport();
    ({String syncedAt, String id})? after;
    while (true) {
      final rows = await _gateway.fetchChanges(
        spec.name,
        since: since,
        after: after,
        limit: pageSize,
        sellerId: spec.sellerScoped ? owner : null,
      );
      if (rows.isEmpty) break;
      report = _add(report, await _applyPage(spec, rows, advanceMarker: true));
      final last = rows.last;
      after = (syncedAt: _iso(last['synced_at']), id: last['id']! as String);
      if (rows.length < pageSize) break;
    }
    return report;
  }

  /// Pedidos marcados para baixar de novo, com os itens.
  Future<DownloadReport> _refetchPending(String owner) async {
    final keys = await (_db.select(
      _db.syncState,
    )..where((s) => s.key.like('refetch:%'))).get();
    if (keys.isEmpty) return const DownloadReport();
    final ids = [for (final k in keys) k.key.substring('refetch:'.length)];
    var report = const DownloadReport();
    for (final (name, column) in [
      ('orders', 'id'),
      ('order_items', 'order_id'),
    ]) {
      final spec = _tables.where((t) => t.name == name).firstOrNull;
      if (spec == null) continue;
      final rows = await _gateway.fetchWhereIn(name, column, ids);
      report = _add(report, await _applyPage(spec, rows, advanceMarker: false));
    }
    await (_db.delete(
      _db.syncState,
    )..where((s) => s.key.like('refetch:%'))).go();
    return report;
  }

  Future<DownloadReport> _applyPage(
    SyncTableSpec spec,
    List<Map<String, Object?>> rows, {
    required bool advanceMarker,
  }) {
    return _db.transaction(() async {
      final queued = {
        for (final e in await (_db.select(
          _db.outbox,
        )..where((o) => o.entity.equals(spec.name))).get())
          e.recordId,
      };
      final table = spec.table(_db);
      var applied = 0;
      var skipped = 0;
      for (final row in rows) {
        if (queued.contains(row['id'])) {
          skipped++;
          continue;
        }
        await spec.beforeApply?.call(_db, row);
        await upsertServerRow(_db, table, row);
        applied++;
      }
      if (advanceMarker) {
        final newest = rows
            .map((r) => DateTime.parse(r['synced_at']! as String).toUtc())
            .reduce((a, b) => a.isAfter(b) ? a : b);
        final current = await _db.readState(markerKey(spec.name));
        if (current == null || newest.isAfter(DateTime.parse(current))) {
          await _db.writeState(markerKey(spec.name), newest.toIso8601String());
        }
      }
      return DownloadReport(applied: applied, skipped: skipped);
    });
  }

  /// `synced_at` do servidor em ISO UTC, com os microssegundos.
  String _iso(Object? value) =>
      DateTime.parse(value! as String).toUtc().toIso8601String();

  DownloadReport _add(DownloadReport a, DownloadReport b) => DownloadReport(
    applied: a.applied + b.applied,
    skipped: a.skipped + b.skipped,
    failed: a.failed || b.failed,
  );
}
