import 'package:drift/drift.dart';

import 'app_database.dart';

/// Chaves da tabela `sync_state`.
abstract final class StateKeys {
  /// Usuário dono dos dados do aparelho. Fica mesmo depois de sair.
  static const ownerId = 'owner_id';
  static const ownerName = 'owner_name';
  static const ownerEmail = 'owner_email';

  /// Sessão local: presente enquanto alguém estiver dentro do app.
  static const sessionUserId = 'session_user_id';

  /// Papel (`seller` ou `admin`), nome e e-mail de quem está dentro. Sem o
  /// papel (sessões de antes do M5), vale `seller`; sem nome e e-mail, os do
  /// dono dos dados.
  static const sessionRole = 'session_role';
  static const sessionName = 'session_name';
  static const sessionEmail = 'session_email';

  /// Envio automático da `outbox` desligado neste aparelho (`'0'`). Ausente:
  /// ligado, o padrão.
  static const autoSendOff = 'auto_send_off';

  /// Quando a última sincronização (envio e download) terminou bem, em ISO UTC.
  static const lastSyncAt = 'last_sync_at';

  /// O servidor invalidou a sessão; é preciso entrar de novo para enviar.
  static const serverSessionLost = 'server_session_lost';
}

/// Nomes dos contadores locais (ver `nextCounter`).
abstract final class CounterNames {
  static const orderNumber = 'order_number';
  static const clientProtocol = 'client_protocol';
}

/// Dono dos dados e sessão local, guardados no próprio banco.
extension DeviceState on AppDatabase {
  Future<String?> readState(String key) async {
    final row = await (select(
      syncState,
    )..where((s) => s.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  Future<void> writeState(String key, String value) => into(
    syncState,
  ).insertOnConflictUpdate(SyncStateCompanion.insert(key: key, value: value));

  Future<void> deleteState(String key) =>
      (delete(syncState)..where((s) => s.key.equals(key))).go();

  /// Liga ou desliga o envio automático da `outbox` neste aparelho.
  Future<void> setAutoSend(bool on) => on
      ? deleteState(StateKeys.autoSendOff)
      : writeState(StateKeys.autoSendOff, '0');

  /// Envio automático ligado (o padrão), sempre atualizado.
  Stream<bool> watchAutoSend() =>
      (select(syncState)..where((s) => s.key.equals(StateKeys.autoSendOff)))
          .watchSingleOrNull()
          .map((row) => row == null);

  /// Dono dos dados: o gravado no login ou, se não houver, o `seller_id` de
  /// algum registro já no aparelho. Null num aparelho sem dono.
  Future<String?> dataOwnerId() async {
    final owner = await readState(StateKeys.ownerId);
    if (owner != null) return owner;
    final row = await customSelect(
      'SELECT seller_id FROM clients WHERE seller_id IS NOT NULL '
      'UNION ALL SELECT seller_id FROM orders WHERE seller_id IS NOT NULL '
      'LIMIT 1',
      readsFrom: {clients, orders},
    ).getSingleOrNull();
    return row?.read<String>('seller_id');
  }

  /// Linhas da `outbox` ainda não enviadas.
  Future<int> pendingCount() async {
    final count = outbox.id.count();
    final query = selectOnly(outbox)..addColumns([count]);
    return (await query.getSingle()).read(count) ?? 0;
  }

  /// Registros (clientes, rotas, paradas e pedidos) na `outbox`, e quantos têm erro
  /// permanente. Os itens vão junto com o pedido e não entram na conta.
  Future<({int records, int permanent})> outboxRecordCounts() async {
    final rows = await (select(
      outbox,
    )..where((o) => o.entity.isIn(recordEntities))).get();
    return (
      records: rows.length,
      permanent: rows.where((r) => r.permanent).length,
    );
  }

  /// Hora da próxima nova tentativa de envio entre as linhas que ainda podem
  /// ser reenviadas; null se não há nenhuma marcada.
  Future<DateTime?> nextRetryAt() async {
    final next = outbox.nextAttemptAt.min();
    final query = selectOnly(outbox)
      ..addColumns([next])
      ..where(
        outbox.permanent.equals(false) & outbox.nextAttemptAt.isNotNull(),
      );
    return (await query.getSingle()).read(next)?.toUtc();
  }

  /// Torna [userId] dono dos dados: preenche o `seller_id` vazio de clientes
  /// e pedidos, também nas linhas da `outbox`, e retoma os contadores pelo
  /// maior entre o local e o do servidor. Chamar só com o dono certo.
  Future<void> claimDeviceData({
    required String userId,
    required String name,
    required String email,
    required int serverOrderNumber,
    required int serverClientProtocol,
  }) {
    return transaction(() async {
      await (update(clients)..where((c) => c.sellerId.isNull())).write(
        ClientsCompanion(sellerId: Value(userId)),
      );
      await (update(orders)..where((o) => o.sellerId.isNull())).write(
        OrdersCompanion(sellerId: Value(userId)),
      );
      await customUpdate(
        r"UPDATE outbox SET payload = json_set(payload, '$.seller_id', ?) "
        "WHERE entity IN ('clients', 'orders') "
        r"AND json_extract(payload, '$.seller_id') IS NULL",
        variables: [Variable.withString(userId)],
        updates: {outbox},
      );
      await _raiseCounter(CounterNames.orderNumber, serverOrderNumber);
      await _raiseCounter(CounterNames.clientProtocol, serverClientProtocol);
      await writeState(StateKeys.ownerId, userId);
      await writeState(StateKeys.ownerName, name);
      await writeState(StateKeys.ownerEmail, email);
      await writeState(StateKeys.sessionUserId, userId);
      await writeState(StateKeys.sessionRole, 'seller');
      await writeState(StateKeys.sessionName, name);
      await writeState(StateKeys.sessionEmail, email);
      await deleteState(StateKeys.serverSessionLost);
    });
  }

  /// Sessão local da administradora. Não toma posse dos dados do aparelho:
  /// não mexe em `seller_id`, contadores nem no dono dos dados.
  Future<void> startAdminSession({
    required String userId,
    required String name,
    required String email,
  }) {
    return transaction(() async {
      await writeState(StateKeys.sessionUserId, userId);
      await writeState(StateKeys.sessionRole, 'admin');
      await writeState(StateKeys.sessionName, name);
      await writeState(StateKeys.sessionEmail, email);
      await deleteState(StateKeys.serverSessionLost);
    });
  }

  /// Encerra a sessão local (o dono dos dados continua gravado).
  Future<void> endSession() {
    return transaction(() async {
      for (final key in [
        StateKeys.sessionUserId,
        StateKeys.sessionRole,
        StateKeys.sessionName,
        StateKeys.sessionEmail,
        StateKeys.serverSessionLost,
      ]) {
        await deleteState(key);
      }
    });
  }

  Future<void> _raiseCounter(String name, int atLeast) async {
    final current = await (select(
      counters,
    )..where((c) => c.name.equals(name))).getSingleOrNull();
    if ((current?.value ?? 0) >= atLeast) return;
    await into(counters).insertOnConflictUpdate(
      CountersCompanion.insert(name: name, value: atLeast),
    );
  }

  /// Apaga os dados do vendedor anterior: clientes, pedidos, rascunho,
  /// `outbox`, contadores e estado. O catálogo fica. Única exclusão física
  /// feita pelo app (decisão de 16/12/2026).
  Future<void> eraseSellerData() {
    return transaction(() async {
      await delete(orderItems).go();
      await delete(orders).go();
      await delete(routeStops).go();
      await delete(salesRoutes).go();
      await delete(clients).go();
      await delete(orderDrafts).go();
      await delete(outbox).go();
      await delete(counters).go();
      await delete(syncState).go();
    });
  }
}

/// Pedido cujo envio foi recusado porque a administradora já o alterou. Vale a
/// versão do servidor; o aviso fica até o app baixar essa versão (passo 4).
String conflictKey(String orderId) => 'conflict:$orderId';

/// Linhas da `outbox` que contam como registro (os itens vão com o pedido).
const recordEntities = ['clients', 'routes', 'route_stops', 'orders'];
