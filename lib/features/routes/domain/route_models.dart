// Rotas de venda por dia da semana: modelos e regras puras, usados pelo
// vendedor (banco do aparelho) e pela administradora (servidor).

DateTime? _date(Object? value) =>
    value == null ? null : DateTime.parse(value as String).toUtc();

/// Nomes dos dias, 1 = segunda ... 7 = domingo (como `DateTime.weekday`).
const weekdayNames = {
  1: 'Segunda',
  2: 'Terça',
  3: 'Quarta',
  4: 'Quinta',
  5: 'Sexta',
  6: 'Sábado',
  7: 'Domingo',
};

String weekdayName(int weekday) => weekdayNames[weekday] ?? '—';

class SalesRoute {
  const SalesRoute({
    required this.id,
    required this.sellerId,
    required this.weekday,
    required this.name,
    this.updatedAt,
    this.deletedAt,
  });

  factory SalesRoute.fromRow(Map<String, Object?> row) => SalesRoute(
    id: row['id']! as String,
    sellerId: row['seller_id']! as String,
    weekday: (row['weekday']! as num).toInt(),
    name: row['name']! as String,
    updatedAt: _date(row['updated_at']),
    deletedAt: _date(row['deleted_at']),
  );

  final String id;
  final String sellerId;
  final int weekday;

  /// Cidade ou região do dia.
  final String name;
  final DateTime? updatedAt;
  final DateTime? deletedAt;

  Map<String, Object?> toRow() => {
    'id': id,
    'seller_id': sellerId,
    'weekday': weekday,
    'name': name.trim(),
    'updated_at': DateTime.now().toUtc().toIso8601String(),
    'deleted_at': deletedAt?.toIso8601String(),
  };
}

class RouteStop {
  const RouteStop({
    required this.id,
    required this.routeId,
    required this.sellerId,
    required this.clientId,
    required this.position,
    this.deletedAt,
  });

  factory RouteStop.fromRow(Map<String, Object?> row) => RouteStop(
    id: row['id']! as String,
    routeId: row['route_id']! as String,
    sellerId: row['seller_id']! as String,
    clientId: row['client_id']! as String,
    position: (row['position']! as num).toInt(),
    deletedAt: _date(row['deleted_at']),
  );

  final String id;
  final String routeId;
  final String sellerId;
  final String clientId;
  final int position;
  final DateTime? deletedAt;

  RouteStop copyWith({
    int? position,
    DateTime? deletedAt,
    String? routeId,
    String? clientId,
  }) => RouteStop(
    id: id,
    routeId: routeId ?? this.routeId,
    sellerId: sellerId,
    clientId: clientId ?? this.clientId,
    position: position ?? this.position,
    deletedAt: deletedAt ?? this.deletedAt,
  );

  Map<String, Object?> toRow() => {
    'id': id,
    'route_id': routeId,
    'seller_id': sellerId,
    'client_id': clientId,
    'position': position,
    'updated_at': DateTime.now().toUtc().toIso8601String(),
    'deleted_at': deletedAt?.toIso8601String(),
  };
}

/// Uma linha do histórico (escrito pelo servidor).
class RouteChange {
  const RouteChange({
    required this.id,
    required this.routeId,
    required this.action,
    required this.changedAt,
    this.actorId,
    this.clientId,
    this.fromPosition,
    this.toPosition,
    this.fromWeekday,
    this.toWeekday,
    this.details,
  });

  factory RouteChange.fromRow(Map<String, Object?> row) => RouteChange(
    id: row['id']! as String,
    routeId: row['route_id']! as String,
    action: row['action']! as String,
    changedAt: _date(row['changed_at'])!,
    actorId: row['actor_id'] as String?,
    clientId: row['client_id'] as String?,
    fromPosition: (row['from_position'] as num?)?.toInt(),
    toPosition: (row['to_position'] as num?)?.toInt(),
    fromWeekday: (row['from_weekday'] as num?)?.toInt(),
    toWeekday: (row['to_weekday'] as num?)?.toInt(),
    details: row['details'] as String?,
  );

  final String id;
  final String routeId;
  final String action;
  final DateTime changedAt;
  final String? actorId;
  final String? clientId;
  final int? fromPosition;
  final int? toPosition;
  final int? fromWeekday;
  final int? toWeekday;
  final String? details;

  /// "Incluiu Mercado na posição 3", com os nomes resolvidos por quem chama.
  String describe({String? clientName}) {
    final who = clientName ?? 'cliente';
    return switch (action) {
      'route_created' =>
        'Criou a rota ${details ?? ''} (${weekdayName(toWeekday ?? 0)})',
      'route_renamed' => 'Renomeou a rota: ${details ?? ''}',
      'route_moved_day' =>
        'Mudou a rota de ${weekdayName(fromWeekday ?? 0)} para '
            '${weekdayName(toWeekday ?? 0)}',
      'route_removed' => 'Excluiu a rota ${details ?? ''}',
      'route_restored' => 'Restaurou a rota ${details ?? ''}',
      'client_added' => 'Incluiu $who na posição ${toPosition ?? '?'}',
      'client_removed' =>
        'Tirou $who (estava na posição ${fromPosition ?? '?'})',
      'client_moved' =>
        'Moveu $who da posição ${fromPosition ?? '?'} para a '
            '${toPosition ?? '?'}',
      'client_merged' => 'Trocou o cliente da parada por $who (mesclagem)',
      _ => action,
    };
  }
}

/// Folga entre posições: mover um cliente muda só a posição dele.
const positionStep = 1024;

/// Paradas ativas em ordem de posição (empate: pelo id, como no servidor).
List<RouteStop> orderedStops(Iterable<RouteStop> stops) {
  final list = stops.where((s) => s.deletedAt == null).toList()
    ..sort((a, b) {
      final byPosition = a.position.compareTo(b.position);
      return byPosition != 0 ? byPosition : a.id.compareTo(b.id);
    });
  return list;
}

/// Posição para entrar entre [before] e [after] (null = começo ou fim), ou
/// null se não há inteiro livre entre os dois (então é preciso renumerar).
int? positionBetween(int? before, int? after) {
  if (before == null && after == null) return positionStep;
  if (before == null) return after! - positionStep;
  if (after == null) return before + positionStep;
  if (after - before < 2) return null;
  return before + (after - before) ~/ 2;
}

/// Mudanças de posição para levar a parada [stopId] ao índice [toIndex] da
/// lista em ordem. Na maioria das vezes só a parada movida muda; sem folga,
/// a rota inteira é renumerada. Devolve só as paradas que mudaram.
List<RouteStop> moveStop(List<RouteStop> ordered, String stopId, int toIndex) {
  final current = ordered.indexWhere((s) => s.id == stopId);
  if (current < 0 || current == toIndex) return const [];
  final rest = [...ordered]..removeAt(current);
  final target = toIndex.clamp(0, rest.length);
  final before = target == 0 ? null : rest[target - 1].position;
  final after = target >= rest.length ? null : rest[target].position;
  final moved = ordered[current];
  final position = positionBetween(before, after);
  if (position != null) return [moved.copyWith(position: position)];
  return renumber([...rest]..insert(target, moved));
}

/// Posições 1024, 2048... na ordem dada. Devolve só as que mudaram.
List<RouteStop> renumber(List<RouteStop> inOrder) => [
  for (var i = 0; i < inOrder.length; i++)
    if (inOrder[i].position != (i + 1) * positionStep)
      inOrder[i].copyWith(position: (i + 1) * positionStep),
];

/// Posição para uma parada nova no fim da rota.
int positionAtEnd(List<RouteStop> ordered) =>
    positionBetween(ordered.isEmpty ? null : ordered.last.position, null)!;

/// Um cliente da rota no checklist do dia.
class ChecklistEntry {
  const ChecklistEntry({
    required this.stop,
    required this.served,
    required this.index,
  });

  final RouteStop stop;

  /// Teve pedido não cancelado no dia.
  final bool served;

  /// 1, 2, 3... na ordem da rota.
  final int index;
}

/// Checklist: paradas em ordem, marcadas quando o cliente teve pedido no dia.
List<ChecklistEntry> routeChecklist(
  Iterable<RouteStop> stops,
  Set<String> servedClientIds,
) {
  final ordered = orderedStops(stops);
  return [
    for (var i = 0; i < ordered.length; i++)
      ChecklistEntry(
        stop: ordered[i],
        served: servedClientIds.contains(ordered[i].clientId),
        index: i + 1,
      ),
  ];
}

/// Cobertura da rota: atendidos × total (clientes distintos).
({int served, int total}) routeCoverage(
  Iterable<RouteStop> stops,
  Set<String> servedClientIds,
) {
  final clients = orderedStops(stops).map((s) => s.clientId).toSet();
  return (
    served: clients.where(servedClientIds.contains).length,
    total: clients.length,
  );
}
