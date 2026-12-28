import 'package:flutter_test/flutter_test.dart';
import 'package:rebel_sales/features/admin/domain/admin_models.dart';
import 'package:rebel_sales/features/admin/domain/order_edit.dart';

import '../../support/admin_fixtures.dart';

void main() {
  final water = adminProduct('p1', 'Água', unitCents: 150);

  test('item novo copia preço: fardo = unidades × unitário', () {
    final pack = itemFromProduct(water, orderId: 'o1', pack: true, id: 'x');
    expect(pack.priceCents, 12 * 150);
    expect(pack.listPriceCents, 12 * 150);
    expect(pack.saleUnit, 'pack');
    expect(pack.unitsPerPack, 12);
    final unit = itemFromProduct(water, orderId: 'o1', pack: false, id: 'y');
    expect(unit.priceCents, 150);
    expect(unit.saleUnit, 'unit');
  });

  test('total soma só itens ativos; sem item ativo não salva', () {
    final a = itemFromProduct(water, orderId: 'o1', pack: true, quantity: 2);
    final b = itemFromProduct(water, orderId: 'o1', pack: false, quantity: 3);
    expect(activeTotal([a, b]), 2 * 1800 + 3 * 150);
    final removed = b.copyWith(deletedAt: DateTime.utc(2026));
    expect(activeTotal([a, removed]), 2 * 1800);
    expect(editProblem([a, removed]), isNull);
    expect(
      editProblem([a.copyWith(deletedAt: DateTime.utc(2026)), removed]),
      contains('pelo menos um item'),
    );
  });

  test('períodos em dias inteiros, hora local', () {
    final now = DateTime(2026, 12, 28, 15, 30);
    expect(OrderPeriod.today.range(now), (
      from: DateTime(2026, 12, 28),
      to: DateTime(2026, 12, 28),
    ));
    expect(OrderPeriod.week.range(now).from, DateTime(2026, 12, 22));
    expect(OrderPeriod.thisMonth.range(now).from, DateTime(2026, 12));
    expect(OrderPeriod.all.range(now), (from: null, to: null));
  });

  test('resumo da lista ignora cancelados no valor', () {
    AdminOrder order(String status, int cents) => AdminOrder(
      id: '$status$cents',
      sellerId: 's',
      clientId: 'c',
      number: 1,
      status: status,
      totalCents: cents,
      orderedAt: DateTime.utc(2026),
    );
    expect(
      ordersSummary([
        order('confirmed', 100),
        order('confirmed', 250),
        order('cancelled', 999),
      ]),
      (count: 2, cancelled: 1, totalCents: 350),
    );
  });
}
