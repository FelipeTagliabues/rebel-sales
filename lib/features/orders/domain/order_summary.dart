import '../../../core/database/app_database.dart';
import '../../../core/format.dart';

/// Situação do envio: na fila, sendo enviado, na fila com erro, recusado
/// porque a administradora já alterou o pedido, ou já no servidor.
enum SyncState { pending, sending, error, conflict, sent }

class OrderSummary {
  const OrderSummary(this.order, this.client, this.syncState);

  final Order order;
  final Client client;
  final SyncState syncState;

  bool get isCancelled => order.status == OrderStatus.cancelled;

  /// O vendedor só altera ou cancela o que ainda não foi enviado.
  bool get canChange =>
      !isCancelled &&
      (syncState == SyncState.pending || syncState == SyncState.error);
}

/// Filtra por nome do cliente e por período (dias inteiros, hora local).
List<OrderSummary> filterOrders(
  List<OrderSummary> orders, {
  String client = '',
  DateTime? from,
  DateTime? to,
}) {
  final term = normalizeForSearch(client);
  final start = from == null ? null : DateTime(from.year, from.month, from.day);
  final end = to == null ? null : DateTime(to.year, to.month, to.day + 1);

  return orders.where((summary) {
    final date = summary.order.orderedAt.toLocal();
    if (start != null && date.isBefore(start)) return false;
    if (end != null && !date.isBefore(end)) return false;
    return term.isEmpty ||
        normalizeForSearch(summary.client.businessName).contains(term) ||
        normalizeForSearch(summary.client.ownerName).contains(term);
  }).toList();
}
