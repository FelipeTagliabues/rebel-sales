import 'package:flutter_test/flutter_test.dart';
import 'package:rebel_sales/features/admin/domain/admin_models.dart';
import 'package:rebel_sales/features/admin/domain/dashboard.dart';
import 'package:rebel_sales/features/routes/domain/route_models.dart';

// Quarta-feira, 23/12/2026, 15h (hora local).
final now = DateTime(2026, 12, 23, 15);

AdminOrder order(
  String id, {
  String seller = 's1',
  String client = 'c1',
  int cents = 1000,
  DateTime? at,
  bool cancelled = false,
}) => AdminOrder(
  id: id,
  sellerId: seller,
  clientId: client,
  number: 1,
  status: cancelled ? 'cancelled' : 'confirmed',
  totalCents: cents,
  orderedAt: (at ?? now).toUtc(),
);

void main() {
  test('semana começa na segunda; painel lê desde 11 meses atrás', () {
    expect(weekStart(now), DateTime(2026, 12, 21));
    expect(dashboardFrom(now), DateTime(2026, 1));
  });

  test('cliente atendido: distinto por dia, sem cancelados', () {
    final orders = [
      order('a', client: 'c1'),
      order('b', client: 'c1', cents: 500), // mesmo cliente, mesmo dia
      order('c', client: 'c2', cancelled: true),
      order('d', client: 'c3', at: DateTime(2026, 12, 21, 9)), // segunda
      order('e', client: 'c1', at: DateTime(2026, 12, 20, 9)), // domingo antes
      order('f', seller: 's2', client: 'c9'),
    ];
    final p = sellerPerformance('s1', orders, now);
    expect(p.todayClients, 1);
    expect(p.todayOrders, 2);
    expect(p.todayCents, 1500);
    expect(p.weekClients, 2);
    expect(p.weekCents, 2500);
  });

  test('metas e rota de hoje', () {
    const goal = SellerGoal(
      id: 'g',
      sellerId: 's1',
      dailyClients: 4,
      weeklyClients: 20,
    );
    const route = SalesRoute(
      id: 'r',
      sellerId: 's1',
      weekday: 3,
      name: 'Bauru',
    );
    const other = SalesRoute(
      id: 'r2',
      sellerId: 's1',
      weekday: 4,
      name: 'Agudos',
    );
    RouteStop stop(String id, String route, String client) => RouteStop(
      id: id,
      routeId: route,
      sellerId: 's1',
      clientId: client,
      position: 1024,
    );
    final p = sellerPerformance(
      's1',
      [order('a', client: 'c1'), order('b', client: 'c9')],
      now,
      goal: goal,
      routes: [route, other],
      stops: [
        stop('1', 'r', 'c1'),
        stop('2', 'r', 'c2'),
        stop('3', 'r2', 'c3'),
      ],
    );
    expect(p.routeServed, 1);
    expect(p.routeTotal, 2);
    expect(p.routeNames, ['Bauru']);
    expect(progress(p.todayClients, p.dailyClientsGoal), 0.5);
    expect(progress(3, null), isNull);
    expect(progress(3, 0), isNull);
  });

  test('equipe soma resultados; meta só de quem tem', () {
    const a = Performance(
      todayClients: 2,
      todayCents: 100,
      todayOrders: 2,
      weekClients: 5,
      weekCents: 300,
      dailyClientsGoal: 4,
    );
    const b = Performance(
      todayClients: 1,
      todayCents: 50,
      todayOrders: 1,
      weekClients: 1,
      weekCents: 50,
    );
    final team = combine([a, b]);
    expect(team.todayClients, 3);
    expect(team.weekCents, 350);
    expect(team.dailyClientsGoal, 4);
    expect(team.weeklyClientsGoal, isNull);
  });

  test('séries por dia e por mês', () {
    final orders = [
      order('a', client: 'c1'),
      order('b', client: 'c2', at: DateTime(2026, 12, 1, 10)),
      order('c', client: 'c2', at: DateTime(2026, 11, 30, 10), cents: 700),
      order('x', at: DateTime(2025, 1, 5)), // fora dos 12 meses
    ];
    final daily = dailySeries(orders, now);
    expect(daily, hasLength(30));
    expect(daily.last.start, DateTime(2026, 12, 23));
    expect(daily.last.clients, 1);
    expect(daily.first.start, DateTime(2026, 11, 24));

    final monthly = monthlySeries(orders, now);
    expect(monthly, hasLength(12));
    expect(monthly.first.start, DateTime(2026, 1));
    expect(monthly.last.clients, 2);
    expect(monthly.last.cents, 2000);
    expect(monthly[10].cents, 700);
  });
}
