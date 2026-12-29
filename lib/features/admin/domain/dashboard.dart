import '../../routes/domain/route_models.dart';
import 'admin_models.dart';

// Contas do painel, puras e testadas. "Cliente atendido" = cliente com pedido
// não cancelado no dia (hora local). Na semana e no mês somam-se os
// atendimentos de cada dia (o mesmo cliente em dois dias conta duas vezes).

DateTime _day(DateTime t) {
  final l = t.toLocal();
  return DateTime(l.year, l.month, l.day);
}

/// Segunda-feira da semana de [now] (a semana da meta vai de segunda a hoje).
DateTime weekStart(DateTime now) {
  final d = _day(now);
  return d.subtract(Duration(days: d.weekday - 1));
}

/// Primeiro dia que o painel precisa: o mês de 11 meses atrás.
DateTime dashboardFrom(DateTime now) => DateTime(now.year, now.month - 11);

/// Um ponto de uma série: dia ou mês.
class Bucket {
  const Bucket(this.start, {this.cents = 0, this.clients = 0, this.orders = 0});

  final DateTime start;
  final int cents;

  /// Atendimentos (clientes distintos por dia, somados).
  final int clients;
  final int orders;
}

Iterable<AdminOrder> _valid(Iterable<AdminOrder> orders, String? sellerId) =>
    orders.where(
      (o) => !o.isCancelled && (sellerId == null || o.sellerId == sellerId),
    );

/// Por dia: valor, pedidos e clientes atendidos.
Map<DateTime, ({int cents, int orders, Set<String> clients})> _byDay(
  Iterable<AdminOrder> orders,
) {
  final map = <DateTime, ({int cents, int orders, Set<String> clients})>{};
  for (final o in orders) {
    final d = _day(o.orderedAt);
    final cur = map[d] ?? (cents: 0, orders: 0, clients: <String>{});
    map[d] = (
      cents: cur.cents + o.totalCents,
      orders: cur.orders + 1,
      clients: cur.clients..add('${o.sellerId}/${o.clientId}'),
    );
  }
  return map;
}

/// Últimos [days] dias até [now], do mais antigo ao de hoje.
List<Bucket> dailySeries(
  Iterable<AdminOrder> orders,
  DateTime now, {
  int days = 30,
  String? sellerId,
}) {
  final byDay = _byDay(_valid(orders, sellerId));
  final today = _day(now);
  return [
    for (var i = days - 1; i >= 0; i--)
      () {
        final d = DateTime(today.year, today.month, today.day - i);
        final v = byDay[d];
        return Bucket(
          d,
          cents: v?.cents ?? 0,
          orders: v?.orders ?? 0,
          clients: v?.clients.length ?? 0,
        );
      }(),
  ];
}

/// Últimos [months] meses até o de [now].
List<Bucket> monthlySeries(
  Iterable<AdminOrder> orders,
  DateTime now, {
  int months = 12,
  String? sellerId,
}) {
  final byDay = _byDay(_valid(orders, sellerId));
  final totals = <DateTime, (int, int, int)>{};
  for (final MapEntry(key: d, value: v) in byDay.entries) {
    final m = DateTime(d.year, d.month);
    final (c, o, k) = totals[m] ?? (0, 0, 0);
    totals[m] = (c + v.cents, o + v.orders, k + v.clients.length);
  }
  return [
    for (var i = months - 1; i >= 0; i--)
      () {
        final m = DateTime(now.year, now.month - i);
        final (c, o, k) = totals[m] ?? (0, 0, 0);
        return Bucket(m, cents: c, orders: o, clients: k);
      }(),
  ];
}

/// Resultado de um vendedor (ou de todos) hoje e na semana, com as metas.
class Performance {
  const Performance({
    required this.todayClients,
    required this.todayCents,
    required this.todayOrders,
    required this.weekClients,
    required this.weekCents,
    this.dailyClientsGoal,
    this.weeklyClientsGoal,
    this.dailySalesGoal,
    this.weeklySalesGoal,
    this.routeServed = 0,
    this.routeTotal = 0,
    this.routeNames = const [],
  });

  final int todayClients;
  final int todayCents;
  final int todayOrders;
  final int weekClients;
  final int weekCents;
  final int? dailyClientsGoal;
  final int? weeklyClientsGoal;
  final int? dailySalesGoal;
  final int? weeklySalesGoal;

  /// Clientes da rota de hoje já atendidos × total da rota.
  final int routeServed;
  final int routeTotal;
  final List<String> routeNames;
}

/// Quanto da meta foi feito, em 0..∞ (1 = meta batida); null sem meta.
double? progress(int done, int? goal) =>
    goal == null || goal == 0 ? null : done / goal;

/// Desempenho de um vendedor em [now].
Performance sellerPerformance(
  String sellerId,
  Iterable<AdminOrder> orders,
  DateTime now, {
  SellerGoal? goal,
  List<SalesRoute> routes = const [],
  List<RouteStop> stops = const [],
}) {
  final byDay = _byDay(_valid(orders, sellerId));
  final today = _day(now);
  final monday = weekStart(now);
  final t = byDay[today];
  var weekClients = 0, weekCents = 0;
  for (final MapEntry(key: d, value: v) in byDay.entries) {
    if (!d.isBefore(monday) && !d.isAfter(today)) {
      weekClients += v.clients.length;
      weekCents += v.cents;
    }
  }
  final todayRoutes = routes
      .where((r) => r.sellerId == sellerId && r.weekday == now.weekday)
      .toList();
  final ids = todayRoutes.map((r) => r.id).toSet();
  final served = {
    for (final o in _valid(orders, sellerId))
      if (_day(o.orderedAt) == today) o.clientId,
  };
  final coverage = routeCoverage(
    stops.where((s) => ids.contains(s.routeId)),
    served,
  );
  return Performance(
    todayClients: t?.clients.length ?? 0,
    todayCents: t?.cents ?? 0,
    todayOrders: t?.orders ?? 0,
    weekClients: weekClients,
    weekCents: weekCents,
    dailyClientsGoal: goal?.dailyClients,
    weeklyClientsGoal: goal?.weeklyClients,
    dailySalesGoal: goal?.dailySalesCents,
    weeklySalesGoal: goal?.weeklySalesCents,
    routeServed: coverage.served,
    routeTotal: coverage.total,
    routeNames: [for (final r in todayRoutes) r.name],
  );
}

/// Soma de vários vendedores. A meta da equipe soma só quem tem meta; sem
/// nenhuma, fica sem meta.
Performance combine(Iterable<Performance> all) {
  int? sum(int? Function(Performance) f) {
    final values = all.map(f).whereType<int>();
    return values.isEmpty ? null : values.fold<int>(0, (a, b) => a + b);
  }

  int total(int Function(Performance) f) => all.fold(0, (a, p) => a + f(p));
  return Performance(
    todayClients: total((p) => p.todayClients),
    todayCents: total((p) => p.todayCents),
    todayOrders: total((p) => p.todayOrders),
    weekClients: total((p) => p.weekClients),
    weekCents: total((p) => p.weekCents),
    dailyClientsGoal: sum((p) => p.dailyClientsGoal),
    weeklyClientsGoal: sum((p) => p.weeklyClientsGoal),
    dailySalesGoal: sum((p) => p.dailySalesGoal),
    weeklySalesGoal: sum((p) => p.weeklySalesGoal),
    routeServed: total((p) => p.routeServed),
    routeTotal: total((p) => p.routeTotal),
  );
}
