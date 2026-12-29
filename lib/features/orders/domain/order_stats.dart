import 'order_summary.dart';

/// Números do resumo da Início. Só leitura: não muda nenhum pedido.
class DayStats {
  const DayStats({
    required this.orderCount,
    required this.totalCents,
    required this.pendingCount,
  });

  /// Pedidos de hoje, sem os cancelados.
  final int orderCount;

  /// Soma dos pedidos de hoje, sem os cancelados.
  final int totalCents;

  /// Pedidos de qualquer dia que ainda não chegaram ao servidor.
  final int pendingCount;
}

DayStats dayStats(List<OrderSummary> orders, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final tomorrow = DateTime(now.year, now.month, now.day + 1);
  var count = 0;
  var total = 0;
  var pending = 0;
  for (final summary in orders) {
    if (summary.syncState != SyncState.sent &&
        summary.syncState != SyncState.conflict) {
      pending++;
    }
    if (summary.isCancelled) continue;
    final date = summary.order.orderedAt.toLocal();
    if (date.isBefore(today) || !date.isBefore(tomorrow)) continue;
    count++;
    total += summary.order.totalCents;
  }
  return DayStats(orderCount: count, totalCents: total, pendingCount: pending);
}

/// Clientes atendidos no dia de [now]: com pedido não cancelado nesse dia
/// (hora local). É o que marca o checklist da rota.
Set<String> servedClientIds(List<OrderSummary> orders, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final tomorrow = DateTime(now.year, now.month, now.day + 1);
  return {
    for (final summary in orders)
      if (!summary.isCancelled &&
          !summary.order.orderedAt.toLocal().isBefore(today) &&
          summary.order.orderedAt.toLocal().isBefore(tomorrow))
        summary.order.clientId,
  };
}
