import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/router.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/app_card.dart';
import '../../clients/data/client_repository.dart';
import '../../orders/data/order_repository.dart';
import '../../orders/domain/order_stats.dart';
import '../data/route_repository.dart';
import '../domain/route_models.dart';

/// Rota de hoje na Início: atendidos × total e o próximo cliente da ordem.
/// Some quando não há rota com clientes no dia.
class TodayRouteCard extends ConsumerWidget {
  const TodayRouteCard({super.key, this.now});

  final DateTime Function()? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = (now ?? DateTime.now)();
    final routes = ref.watch(sellerRoutesProvider).value ?? const [];
    final dayRoutes = routes.where((r) => r.weekday == today.weekday).toList();
    if (dayRoutes.isEmpty) return const SizedBox.shrink();
    final ids = dayRoutes.map((r) => r.id).toSet();
    final stops = (ref.watch(sellerStopsProvider).value ?? const <RouteStop>[])
        .where((s) => ids.contains(s.routeId))
        .toList();
    if (stops.isEmpty) return const SizedBox.shrink();

    final orders = ref.watch(ordersProvider).value ?? const [];
    final served = servedClientIds(orders, today);
    final coverage = routeCoverage(stops, served);
    final clients = {
      for (final c in ref.watch(clientsProvider).value ?? const <Client>[])
        c.id: c,
    };
    final next = routeChecklist(stops, served)
        .where((e) => !e.served && clients.containsKey(e.stop.clientId))
        .firstOrNull;
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: AppCard(
        onTap: () => context.push(Routes.route),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.xxs,
          children: [
            Row(
              spacing: AppSpacing.sm,
              children: [
                Icon(Icons.route, color: theme.colorScheme.primary),
                Expanded(
                  child: Text(
                    'Rota de hoje: ${dayRoutes.map((r) => r.name).join(', ')}',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                Icon(
                  Icons.chevron_right,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ],
            ),
            Text(
              '${coverage.served} de ${coverage.total} '
              '${coverage.total == 1 ? 'cliente atendido' : 'clientes atendidos'}',
              style: muted,
            ),
            LinearProgressIndicator(
              value: coverage.total == 0 ? 0 : coverage.served / coverage.total,
              semanticsLabel: 'Clientes atendidos na rota de hoje',
            ),
            if (next != null)
              Text(
                'Próximo: ${clients[next.stop.clientId]!.businessName}',
                style: muted,
              )
            else if (coverage.served == coverage.total)
              Text('Rota de hoje completa.', style: muted),
          ],
        ),
      ),
    );
  }
}
