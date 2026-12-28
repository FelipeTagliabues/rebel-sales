import 'package:uuid/uuid.dart';

import '../../../core/format.dart';
import 'admin_models.dart';

// Regras puras da edição de pedido pela administradora e do histórico.

/// Total do pedido: soma dos itens ativos (centavos).
int activeTotal(Iterable<AdminOrderItem> items) => items
    .where((i) => i.deletedAt == null)
    .fold(0, (sum, i) => sum + i.totalCents);

/// Item novo copiando código, nome e preços do produto agora (fardo =
/// `units_per_pack` × preço unitário), como faz o vendedor.
AdminOrderItem itemFromProduct(
  AdminProduct product, {
  required String orderId,
  required bool pack,
  int quantity = 1,
  String? id,
}) {
  final price = pack ? product.packPriceCents : product.unitPriceCents;
  return AdminOrderItem(
    id: id ?? const Uuid().v4(),
    orderId: orderId,
    productId: product.id,
    productCode: product.code,
    productName: product.name,
    saleUnit: pack ? 'pack' : 'unit',
    quantity: quantity,
    unitsPerPack: product.unitsPerPack,
    listPriceCents: price,
    priceCents: price,
  );
}

/// Motivo de não poder salvar a edição, ou null se pode.
String? editProblem(Iterable<AdminOrderItem> items) {
  final active = items.where((i) => i.deletedAt == null).toList();
  if (active.isEmpty) {
    return 'O pedido precisa de pelo menos um item. Para desfazer a venda, '
        'cancele o pedido.';
  }
  if (active.any((i) => i.quantity < 1)) return 'Quantidade mínima: 1.';
  if (active.any((i) => i.priceCents < 0)) return 'Preço inválido.';
  return null;
}

/// Período da lista de pedidos.
enum OrderPeriod {
  today('Hoje'),
  week('7 dias'),
  month('30 dias'),
  thisMonth('Este mês'),
  all('Tudo');

  const OrderPeriod(this.label);

  final String label;

  /// Primeiro e último dia (inclusive) do período, em [now] local.
  ({DateTime? from, DateTime? to}) range(DateTime now) {
    final day = DateTime(now.year, now.month, now.day);
    return switch (this) {
      OrderPeriod.today => (from: day, to: day),
      week => (from: day.subtract(const Duration(days: 6)), to: day),
      month => (from: day.subtract(const Duration(days: 29)), to: day),
      thisMonth => (from: DateTime(now.year, now.month), to: day),
      all => (from: null, to: null),
    };
  }
}

/// Soma da lista: pedidos e valor (sem os cancelados).
({int count, int cancelled, int totalCents}) ordersSummary(
  Iterable<AdminOrder> orders,
) {
  var count = 0, cancelled = 0, total = 0;
  for (final o in orders) {
    if (o.isCancelled) {
      cancelled++;
    } else {
      count++;
      total += o.totalCents;
    }
  }
  return (count: count, cancelled: cancelled, totalCents: total);
}

/// "2 fardos (12 un.)" / "3 unidades".
String quantityLabel(AdminOrderItem item) => item.isPack
    ? '${item.quantity} ${item.quantity == 1 ? 'fardo' : 'fardos'} '
          '(${item.unitsPerPack} un. cada)'
    : '${item.quantity} ${item.quantity == 1 ? 'unidade' : 'unidades'}';

/// "R$ 17,88 o fardo".
String priceLabel(AdminOrderItem item) =>
    '${formatCents(item.priceCents)} ${item.isPack ? 'o fardo' : 'a unidade'}';
