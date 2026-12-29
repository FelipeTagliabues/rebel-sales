import 'package:flutter_test/flutter_test.dart';
import 'package:rebel_sales/features/routes/domain/route_models.dart';

RouteStop stop(String id, int position, {String? client, DateTime? deleted}) =>
    RouteStop(
      id: id,
      routeId: 'r1',
      sellerId: 's1',
      clientId: client ?? 'c-$id',
      position: position,
      deletedAt: deleted,
    );

List<String> ids(List<RouteStop> stops) => stops.map((s) => s.id).toList();

/// Aplica as mudanças de [moveStop] e devolve a nova ordem.
List<String> apply(List<RouteStop> ordered, List<RouteStop> changes) {
  final byId = {for (final s in ordered) s.id: s};
  for (final c in changes) {
    byId[c.id] = c;
  }
  return ids(orderedStops(byId.values));
}

void main() {
  test('ordena por posição e ignora as excluídas', () {
    final ordered = orderedStops([
      stop('b', 2048),
      stop('x', 10, deleted: DateTime.utc(2026)),
      stop('a', 1024),
    ]);
    expect(ids(ordered), ['a', 'b']);
  });

  test('posição entre duas, no começo, no fim e sem folga', () {
    expect(positionBetween(null, null), positionStep);
    expect(positionBetween(null, 1024), 0);
    expect(positionBetween(1024, null), 2048);
    expect(positionBetween(1024, 2048), 1536);
    expect(positionBetween(5, 6), isNull);
  });

  test('mover muda só a parada movida quando há folga', () {
    final ordered = [stop('a', 1024), stop('b', 2048), stop('c', 3072)];

    final down = moveStop(ordered, 'a', 1);
    expect(down, hasLength(1));
    expect(apply(ordered, down), ['b', 'a', 'c']);

    final first = moveStop(ordered, 'c', 0);
    expect(apply(ordered, first), ['c', 'a', 'b']);

    final last = moveStop(ordered, 'a', 2);
    expect(apply(ordered, last), ['b', 'c', 'a']);

    expect(moveStop(ordered, 'b', 1), isEmpty);
  });

  test('sem folga, renumera a rota', () {
    final ordered = [stop('a', 1), stop('b', 2), stop('c', 3)];
    final changes = moveStop(ordered, 'c', 1);
    expect(apply(ordered, changes), ['a', 'c', 'b']);
    expect(changes.map((s) => s.position % positionStep), everyElement(0));
  });

  test('checklist marca atendidos e cobertura conta clientes distintos', () {
    final stops = [
      stop('a', 1024, client: 'c1'),
      stop('b', 2048, client: 'c2'),
      stop('c', 3072, client: 'c3'),
    ];
    final list = routeChecklist(stops, {'c2'});
    expect(list.map((e) => e.index), [1, 2, 3]);
    expect(list.map((e) => e.served), [false, true, false]);
    expect(routeCoverage(stops, {'c2', 'fora-da-rota'}), (served: 1, total: 3));
  });

  test('histórico descreve as mudanças em português', () {
    RouteChange change(String action, {int? from, int? to}) => RouteChange(
      id: '1',
      routeId: 'r1',
      action: action,
      changedAt: DateTime.utc(2026),
      fromPosition: from,
      toPosition: to,
    );
    expect(
      change('client_moved', from: 3, to: 1).describe(clientName: 'Mercado'),
      'Moveu Mercado da posição 3 para a 1',
    );
    expect(
      change('client_added', to: 4).describe(clientName: 'Padaria'),
      'Incluiu Padaria na posição 4',
    );
  });
}
