import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/orders/domain/order_draft.dart';
import '../database/app_database.dart';
import '../database/database_provider.dart';
import '../database/device_state.dart';
import '../format.dart';
import '../routes.dart';
import 'download_engine.dart';

/// Situação da sincronização, em registros (clientes e pedidos; os itens
/// vão junto com o pedido).
class SyncOverview {
  const SyncOverview({
    this.waiting = 0,
    this.sending = 0,
    this.retrying = 0,
    this.permanent = 0,
    this.lastSyncAt,
    this.downloadError,
    this.sendableOrders = 0,
    this.autoSend = true,
  });

  /// Na fila, sem erro.
  final int waiting;

  /// Sendo enviados agora.
  final int sending;

  /// Falharam, mas vão ser tentados de novo sozinhos.
  final int retrying;

  /// O servidor rejeitou os dados: só saem depois de corrigidos.
  final int permanent;

  final DateTime? lastSyncAt;
  final String? downloadError;

  /// Pedidos na fila que ainda podem ser enviados (sem erro permanente).
  final int sendableOrders;

  /// Envio automático ligado neste aparelho.
  final bool autoSend;

  /// Registros que o botão "Enviar pedidos pendentes" pode mandar agora.
  int get sendable => waiting + retrying;

  int get total => waiting + sending + retrying + permanent;
  int get withError => retrying + permanent;
  bool get allSent => total == 0;
}

/// Linhas da `outbox`, sempre atualizadas.
final outboxRowsProvider = StreamProvider<List<OutboxEntry>>((ref) {
  final db = ref.watch(databaseProvider);
  return db.select(db.outbox).watch();
});

final _stateRowsProvider = StreamProvider<List<SyncStateEntry>>((ref) {
  final db = ref.watch(databaseProvider);
  return db.select(db.syncState).watch();
});

final syncOverviewProvider = Provider<SyncOverview>((ref) {
  final rows = ref.watch(outboxRowsProvider).value ?? const <OutboxEntry>[];
  final state = {
    for (final s in ref.watch(_stateRowsProvider).value ?? const [])
      s.key: s.value,
  };
  var waiting = 0, sending = 0, retrying = 0, permanent = 0, orders = 0;
  for (final row in rows.where(_isRecord)) {
    if (row.sendingSince != null) {
      sending++;
    } else if (row.permanent) {
      permanent++;
    } else if (row.lastError != null) {
      retrying++;
    } else {
      waiting++;
    }
    if (row.entity == 'orders' && !row.permanent && row.sendingSince == null) {
      orders++;
    }
  }
  final last = state[StateKeys.lastSyncAt];
  return SyncOverview(
    waiting: waiting,
    sending: sending,
    retrying: retrying,
    permanent: permanent,
    lastSyncAt: last == null ? null : DateTime.tryParse(last),
    downloadError: state[downloadErrorKey],
    sendableOrders: orders,
    autoSend: !state.containsKey(StateKeys.autoSendOff),
  );
});

bool _isRecord(OutboxEntry e) => recordEntities.contains(e.entity);

/// Um registro com problema no envio, para a tela de detalhes.
class SyncIssue {
  const SyncIssue({
    required this.title,
    required this.status,
    required this.message,
    required this.permanent,
    required this.route,
  });

  /// "Cliente Mercado" ou "Pedido #0003 · Mercado".
  final String title;

  /// "Erro permanente", "Nova tentativa às 14:32", "Aguardando o cliente".
  final String status;

  /// O erro do servidor, ou o motivo da espera.
  final String message;
  final bool permanent;

  /// Tela do registro, para corrigir.
  final String route;
}

/// Registros da `outbox` com erro, e pedidos esperando um cliente com erro
/// permanente.
Future<List<SyncIssue>> describeSyncIssues(AppDatabase db) async {
  final rows = (await (db.select(
    db.outbox,
  )..orderBy([(o) => OrderingTerm.asc(o.id)])).get()).where(_isRecord).toList();
  final clientRows = {
    for (final r in rows.where((r) => r.entity == 'clients')) r.recordId: r,
  };

  Future<String> clientName(String id) async {
    final client = await (db.select(
      db.clients,
    )..where((c) => c.id.equals(id))).getSingleOrNull();
    return client?.businessName ?? 'cliente';
  }

  final issues = <SyncIssue>[];
  for (final row in rows) {
    final payload = (jsonDecode(row.payload) as Map).cast<String, Object?>();
    final String title;
    final String route;
    String? waitingFor;
    if (row.entity == 'clients') {
      title = 'Cliente ${payload['business_name']}';
      route = Routes.editClient(row.recordId);
    } else if (row.entity == 'routes') {
      title = 'Rota ${payload['name']}';
      route = Routes.route;
    } else if (row.entity == 'route_stops') {
      title =
          'Rota: parada de ${await clientName(payload['client_id'] as String)}';
      route = Routes.route;
    } else {
      final clientId = payload['client_id'] as String;
      final name = await clientName(clientId);
      title =
          'Pedido ${formatOrderNumber((payload['number'] as num).toInt())}'
          ' · $name';
      route = Routes.order(row.recordId);
      final client = clientRows[clientId];
      if (client != null && client.permanent && client.lastError != null) {
        waitingFor =
            'Aguardando o cliente $name, que teve erro: ${client.lastError}';
      }
    }

    final error = row.lastError;
    if (error != null) {
      final next = row.nextAttemptAt?.toLocal();
      issues.add(
        SyncIssue(
          title: title,
          status: row.sendingSince != null
              ? 'Enviando agora'
              : row.permanent
              ? 'Erro permanente: não será enviado de novo até ser corrigido'
              : next == null
              ? 'Vai tentar de novo'
              : 'Nova tentativa às ${formatDateTime(next).substring(11)}'
                    ' (tentativa ${row.attempts})',
          message: error,
          permanent: row.permanent,
          route: route,
        ),
      );
    } else if (waitingFor != null) {
      issues.add(
        SyncIssue(
          title: title,
          status: 'Aguardando',
          message: waitingFor,
          permanent: false,
          route: route,
        ),
      );
    }
  }
  return issues;
}

final syncIssuesProvider = StreamProvider<List<SyncIssue>>((ref) {
  final db = ref.watch(databaseProvider);
  return db.select(db.outbox).watch().asyncMap((_) => describeSyncIssues(db));
});
