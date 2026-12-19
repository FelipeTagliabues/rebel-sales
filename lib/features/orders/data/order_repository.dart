import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/database/device_state.dart';
import '../../../core/database/local_writes.dart';
import '../../../core/database/tables.dart' show utcNow;
import '../domain/order_draft.dart';
import '../domain/order_summary.dart';

/// O vendedor tentou alterar um pedido cancelado ou já enviado.
class OrderLockedException implements Exception {
  OrderLockedException({this.sending = false});

  /// O pedido está sendo enviado agora; em instantes dá para tentar de novo.
  final bool sending;

  @override
  String toString() => sending
      ? 'Este pedido está sendo enviado. Tente de novo em instantes.'
      : 'Este pedido não pode mais ser alterado no aparelho.';
}

/// Pedido, itens e `outbox` são sempre gravados na mesma transação.
class OrderRepository {
  OrderRepository(this._db);

  static const _draftId = 1;

  final AppDatabase _db;

  Future<Order> create(OrderDraft draft) {
    _check(draft);
    return _db.transaction(() async {
      final order = await _db
          .into(_db.orders)
          .insertReturning(
            OrdersCompanion.insert(
              sellerId: Value(await _db.readState(StateKeys.ownerId)),
              clientId: draft.clientId,
              number: await _db.nextCounter(CounterNames.orderNumber),
              status: OrderStatus.confirmed,
              paymentMethod: Value(_optional(draft.paymentMethod)),
              notes: Value(_optional(draft.notes)),
              totalCents: orderTotalCents(draft.lines),
              orderedAt: utcNow(),
            ),
          );
      await _db.enqueue('orders', order.id, order);
      for (final line in draft.lines) {
        await _insertItem(order.id, line);
      }
      // Na mesma transação: o rascunho nunca sobrevive ao pedido confirmado.
      await discardDraft();
      return order;
    });
  }

  /// Guarda o pedido em montagem, no lugar do rascunho anterior.
  Future<void> saveDraft(OrderDraft draft) => _db
      .into(_db.orderDrafts)
      .insertOnConflictUpdate(
        OrderDraftsCompanion.insert(
          id: const Value(_draftId),
          payload: jsonEncode(draft.toJson()),
        ),
      );

  Future<OrderDraft?> loadDraft() async =>
      _decode(await _db.select(_db.orderDrafts).getSingleOrNull());

  Stream<OrderDraft?> watchDraft() =>
      _db.select(_db.orderDrafts).watchSingleOrNull().map(_decode);

  Future<void> discardDraft() => _db.delete(_db.orderDrafts).go();

  OrderDraft? _decode(SavedDraft? row) => row == null
      ? null
      : OrderDraft.fromJson(jsonDecode(row.payload) as Map<String, Object?>);

  Future<Order> update(String orderId, OrderDraft draft) {
    _check(draft);
    return _db.transaction(() async {
      await _ensureCanChange(orderId);
      final order = await _writeOrder(
        orderId,
        OrdersCompanion(
          clientId: Value(draft.clientId),
          paymentMethod: Value(_optional(draft.paymentMethod)),
          notes: Value(_optional(draft.notes)),
          totalCents: Value(orderTotalCents(draft.lines)),
        ),
      );

      final kept = draft.lines.map((line) => line.id).nonNulls.toSet();
      for (final item in await items(orderId)) {
        if (!kept.contains(item.id)) {
          await _writeItem(
            item.id,
            OrderItemsCompanion(deletedAt: Value(utcNow())),
          );
        }
      }
      for (final line in draft.lines) {
        final id = line.id;
        if (id == null) {
          await _insertItem(orderId, line);
        } else {
          await _writeItem(
            id,
            OrderItemsCompanion(
              saleUnit: Value(line.saleUnit),
              quantity: Value(line.quantity),
              listPriceCents: Value(line.listPriceCents),
              priceCents: Value(line.priceCents),
            ),
          );
        }
      }
      return order;
    });
  }

  Future<Order> cancel(String orderId) {
    return _db.transaction(() async {
      await _ensureCanChange(orderId);
      return _writeOrder(
        orderId,
        const OrdersCompanion(status: Value(OrderStatus.cancelled)),
      );
    });
  }

  /// O vendedor leu o aviso de que a administradora alterou o pedido.
  Future<void> acknowledgeAdminEdit(String orderId) =>
      _db.deleteState(conflictKey(orderId));

  Future<Order> find(String orderId) =>
      (_db.select(_db.orders)..where((o) => o.id.equals(orderId))).getSingle();

  /// Itens do pedido, na ordem em que foram incluídos.
  Future<List<OrderItem>> items(String orderId) => _itemsQuery(orderId).get();

  Stream<List<OrderItem>> watchItems(String orderId) =>
      _itemsQuery(orderId).watch();

  /// Pedidos do mais novo para o mais antigo, com cliente e envio.
  Stream<List<OrderSummary>> watchAll() {
    final orders = _db.orders;
    // O pedido está na fila se ele ou algum item dele estiver.
    final ownItems = _db.selectOnly(_db.orderItems)
      ..addColumns([_db.orderItems.id])
      ..where(_db.orderItems.orderId.equalsExp(orders.id));
    Expression<bool> inOutbox([Expression<bool>? extra]) {
      final query = _db.select(_db.outbox)
        ..where((o) {
          final match =
              o.recordId.equalsExp(orders.id) | o.recordId.isInQuery(ownItems);
          return extra == null ? match : match & extra;
        });
      return existsQuery(query);
    }

    final pending = inOutbox();
    final failed = inOutbox(_db.outbox.lastError.isNotNull());
    final sending = inOutbox(_db.outbox.sendingSince.isNotNull());
    final conflict = existsQuery(
      _db.select(
        _db.syncState,
      )..where((s) => s.key.equalsExp(const Constant('conflict:') + orders.id)),
    );

    final query =
        _db.select(orders).join([
            innerJoin(_db.clients, _db.clients.id.equalsExp(orders.clientId)),
          ])
          ..addColumns([pending, failed, sending, conflict])
          ..where(orders.deletedAt.isNull())
          ..orderBy([
            OrderingTerm.desc(orders.orderedAt),
            OrderingTerm.desc(orders.number),
          ]);

    return query.watch().map(
      (rows) => [
        for (final row in rows)
          OrderSummary(
            row.readTable(orders),
            row.readTable(_db.clients),
            row.read(sending)!
                ? SyncState.sending
                : row.read(failed)!
                ? SyncState.error
                : row.read(pending)!
                ? SyncState.pending
                : row.read(conflict)!
                ? SyncState.conflict
                : SyncState.sent,
          ),
      ],
    );
  }

  /// Texto do erro de envio do pedido, pronto para a tela; null se não há.
  ///
  /// É o erro do próprio pedido ou de um item dele; senão, o erro permanente
  /// do cliente de quem o pedido está esperando.
  Stream<String?> watchSendError(String orderId) =>
      _db.select(_db.outbox).watch().asyncMap((_) => _sendError(orderId));

  Future<String?> _sendError(String orderId) async {
    final ownItems = _db.selectOnly(_db.orderItems)
      ..addColumns([_db.orderItems.id])
      ..where(_db.orderItems.orderId.equals(orderId));
    final own =
        await (_db.select(_db.outbox)
              ..where(
                (o) =>
                    o.lastError.isNotNull() &
                    (o.recordId.equals(orderId) |
                        o.recordId.isInQuery(ownItems)),
              )
              ..orderBy([(o) => OrderingTerm.desc(o.id)])
              ..limit(1))
            .getSingleOrNull();
    if (own != null) return 'Erro no envio: ${own.lastError}';

    final order = await (_db.select(
      _db.orders,
    )..where((o) => o.id.equals(orderId))).getSingleOrNull();
    if (order == null) return null;
    final waiting =
        await (_db.select(_db.outbox)..where(
              (o) =>
                  o.entity.equals('clients') &
                  o.recordId.equals(order.clientId) &
                  o.permanent.equals(true) &
                  o.lastError.isNotNull(),
            ))
            .getSingleOrNull();
    if (waiting == null) return null;
    final client = await (_db.select(
      _db.clients,
    )..where((c) => c.id.equals(order.clientId))).getSingle();
    return 'Aguardando o cliente ${client.businessName}, que teve erro: '
        '${waiting.lastError}';
  }

  SimpleSelectStatement<$OrderItemsTable, OrderItem> _itemsQuery(String id) {
    return _db.select(_db.orderItems)
      ..where((i) => i.orderId.equals(id) & i.deletedAt.isNull())
      ..orderBy([(i) => OrderingTerm.asc(i.rowId)]);
  }

  Future<void> _insertItem(String orderId, OrderLine line) async {
    final item = await _db
        .into(_db.orderItems)
        .insertReturning(
          OrderItemsCompanion.insert(
            orderId: orderId,
            productId: line.productId,
            productCode: line.productCode,
            productName: line.productName,
            saleUnit: line.saleUnit,
            quantity: line.quantity,
            unitsPerPack: line.unitsPerPack,
            listPriceCents: line.listPriceCents,
            priceCents: line.priceCents,
          ),
        );
    await _db.enqueue('order_items', item.id, item);
  }

  Future<Order> _writeOrder(String id, OrdersCompanion changes) async {
    final rows = await (_db.update(_db.orders)..where((o) => o.id.equals(id)))
        .writeReturning(changes.copyWith(updatedAt: Value(utcNow())));
    final order = rows.single;
    await _db.enqueue('orders', order.id, order);
    return order;
  }

  Future<void> _writeItem(String id, OrderItemsCompanion changes) async {
    final rows =
        await (_db.update(_db.orderItems)..where((i) => i.id.equals(id)))
            .writeReturning(changes.copyWith(updatedAt: Value(utcNow())));
    await _db.enqueue('order_items', id, rows.single);
  }

  Future<void> _ensureCanChange(String orderId) async {
    final order = await (_db.select(
      _db.orders,
    )..where((o) => o.id.equals(orderId))).getSingle();
    final itemIds = (await items(orderId)).map((i) => i.id);
    final queued = await (_db.select(
      _db.outbox,
    )..where((o) => o.recordId.isIn([orderId, ...itemIds]))).get();
    if (order.status == OrderStatus.cancelled || queued.isEmpty) {
      throw OrderLockedException();
    }
    if (queued.any((e) => e.sendingSince != null)) {
      throw OrderLockedException(sending: true);
    }
  }

  void _check(OrderDraft draft) {
    if (draft.lines.isEmpty) {
      throw ArgumentError('O pedido precisa de pelo menos um item.');
    }
    if (draft.lines.any((l) => l.quantity <= 0 || l.priceCents < 0)) {
      throw ArgumentError('Quantidade ou preço inválido.');
    }
  }

  String? _optional(String value) => value.trim().isEmpty ? null : value.trim();
}

final orderRepositoryProvider = Provider<OrderRepository>(
  (ref) => OrderRepository(ref.watch(databaseProvider)),
);

final ordersProvider = StreamProvider<List<OrderSummary>>(
  (ref) => ref.watch(orderRepositoryProvider).watchAll(),
);

final orderDraftProvider = StreamProvider<OrderDraft?>(
  (ref) => ref.watch(orderRepositoryProvider).watchDraft(),
);

final orderSendErrorProvider = StreamProvider.family<String?, String>(
  (ref, orderId) => ref.watch(orderRepositoryProvider).watchSendError(orderId),
);

final orderItemsProvider = StreamProvider.family<List<OrderItem>, String>(
  (ref, orderId) => ref.watch(orderRepositoryProvider).watchItems(orderId),
);
