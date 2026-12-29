import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/auth/ui/account_widgets.dart';
import '../../features/clients/data/client_repository.dart';
import '../../features/orders/data/order_repository.dart';
import '../../features/orders/domain/order_draft.dart';
import '../../features/orders/domain/order_stats.dart';
import '../../features/orders/domain/order_summary.dart';
import '../../features/orders/ui/order_card.dart';
import '../../features/orders/ui/sync_status.dart';
import '../../features/routes/ui/today_route_card.dart';
import '../format.dart';
import '../router.dart';
import '../theme/app_tokens.dart';
import '../theme/theme_mode.dart';
import 'app_card.dart';
import 'app_navigation_bar.dart';
import 'bottom_action_bar.dart';
import 'empty_state.dart';
import 'buttons.dart';
import 'responsive.dart';
import 'section_header.dart';
import 'summary_header.dart';
import 'sync_card.dart';

/// Resumo de hoje no topo, rascunho e últimos pedidos no meio,
/// "Novo pedido" embaixo.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  static const _recentCount = 5;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(orderDraftProvider).value;
    final clients = ref.watch(clientsProvider).value;
    final ordersAsync = ref.watch(ordersProvider);
    final orders = ordersAsync.value ?? const <OrderSummary>[];
    // Sem dados ainda (carregando ou com erro), não mostra zeros falsos.
    final ready = ordersAsync.hasValue;
    final draftClient = clients
        ?.where((c) => c.id == draft?.clientId)
        .firstOrNull;
    final stats = dayStats(orders, DateTime.now());
    final isLight = ref.watch(themeModeProvider) == ThemeMode.light;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Rebel Sales'),
        actions: [
          IconButton(
            tooltip: isLight ? 'Usar tema escuro' : 'Usar tema claro',
            icon: Icon(
              isLight ? Icons.dark_mode_outlined : Icons.light_mode_outlined,
            ),
            onPressed: ref.read(themeModeProvider.notifier).toggle,
          ),
          IconButton(
            tooltip: 'Minha rota',
            icon: const Icon(Icons.route_outlined),
            onPressed: () => context.push(Routes.route),
          ),
          const AccountMenuButton(),
        ],
      ),
      body: ContentWidth(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            const ReauthBanner(),
            SummaryHeader(
              title: 'Hoje',
              value: ready ? formatCents(stats.totalCents) : '—',
              caption: ready
                  ? '${stats.orderCount} '
                        '${stats.orderCount == 1 ? 'pedido' : 'pedidos'}'
                  : null,
              metrics: [
                SummaryMetric(
                  'Pendentes de envio',
                  ready ? '${stats.pendingCount}' : '—',
                ),
                SummaryMetric(
                  'Clientes cadastrados',
                  clients == null ? '—' : '${clients.length}',
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            const SyncCard(),
            const TodayRouteCard(),
            if (draft != null) ...[
              const SectionHeader('Em andamento'),
              _DraftCard(
                note:
                    'Continuar rascunho'
                    '${draftClient == null ? '' : ': ${draftClient.businessName}'}',
                items: draft.lines.length,
              ),
            ],
            SectionHeader(
              'Últimos pedidos',
              trailing: orders.isEmpty
                  ? null
                  : TextButton(
                      onPressed: () => context.go(Routes.orders),
                      child: const Text('Ver todos'),
                    ),
            ),
            if (ordersAsync.hasError && !ready)
              Text(
                'Não foi possível abrir os pedidos.',
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: Theme.of(context).colorScheme.error),
              )
            else if (!ready)
              const Padding(
                padding: EdgeInsets.all(AppSpacing.lg),
                child: LoadingView(),
              )
            else if (orders.isEmpty)
              Text(
                'Nenhum pedido ainda. Toque em "Novo pedido" para começar.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            for (final summary in orders.take(_recentCount))
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                child: OrderCard(
                  clientName: summary.client.businessName,
                  number: formatOrderNumber(summary.order.number),
                  orderedAt: summary.order.orderedAt,
                  totalCents: summary.order.totalCents,
                  cancelled: summary.isCancelled,
                  statuses: orderStatusChips(summary),
                  onTap: () => context.push(Routes.order(summary.order.id)),
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: BottomActionBar(
        action: PrimaryButton(
          label: 'Novo pedido',
          icon: Icons.add_shopping_cart,
          onPressed: () => context.go(Routes.newOrder),
        ),
        navigation: const AppNavigationBar(current: AppDestination.home),
      ),
    );
  }
}

class _DraftCard extends StatelessWidget {
  const _DraftCard({required this.note, required this.items});

  final String note;
  final int items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      highlighted: true,
      onTap: () => context.go(Routes.newOrder),
      child: Row(
        spacing: AppSpacing.sm,
        children: [
          Icon(Icons.edit_note, color: theme.colorScheme.primary),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(note, style: theme.textTheme.titleMedium),
                Text(
                  '$items ${items == 1 ? 'item' : 'itens'} no pedido',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right, color: theme.colorScheme.onSurfaceVariant),
        ],
      ),
    );
  }
}
