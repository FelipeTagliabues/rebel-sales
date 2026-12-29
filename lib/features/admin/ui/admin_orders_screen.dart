import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/format.dart';
import '../../../core/router.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/app_card.dart';
import '../../../core/ui/empty_state.dart';
import '../../../core/ui/status_chip.dart';
import '../../orders/domain/order_draft.dart' show formatOrderNumber;
import '../data/admin_gateway.dart';
import '../data/admin_providers.dart';
import '../domain/admin_models.dart';
import '../domain/order_edit.dart';
import 'admin_page.dart';
import 'admin_pickers.dart';

/// Histórico de pedidos: filtros por vendedor, período e cliente; toque abre
/// o detalhe. Lê do servidor (precisa de internet).
class AdminOrdersScreen extends ConsumerStatefulWidget {
  const AdminOrdersScreen({super.key, this.sellerId, this.clientId, this.now});

  final String? sellerId;
  final String? clientId;
  final DateTime Function()? now;

  @override
  ConsumerState<AdminOrdersScreen> createState() => _AdminOrdersScreenState();
}

class _AdminOrdersScreenState extends ConsumerState<AdminOrdersScreen> {
  late String? _sellerId = widget.sellerId;
  late String? _clientId = widget.clientId;

  /// Com um cliente escolhido, mostra tudo dele; senão, os últimos 30 dias.
  late OrderPeriod _period = widget.clientId == null
      ? OrderPeriod.month
      : OrderPeriod.all;

  OrderFilter get _filter {
    final range = _period.range((widget.now ?? DateTime.now)());
    return OrderFilter(
      sellerId: _sellerId,
      clientId: _clientId,
      from: range.from,
      to: range.to,
    );
  }

  @override
  Widget build(BuildContext context) {
    final filter = _filter;
    final orders = ref.watch(adminOrdersProvider(filter));
    final clients = ref.watch(adminClientsProvider).value ?? const [];
    final names = ref.watch(memberNamesProvider).value ?? const {};
    final sellers = ref.watch(sellersProvider).value ?? const [];
    final clientById = {for (final c in clients) c.id: c};
    final client = clientById[_clientId];

    return AdminPage(
      title: 'Pedidos',
      actions: [
        IconButton(
          tooltip: 'Atualizar',
          icon: const Icon(Icons.refresh),
          onPressed: () => ref
            ..invalidate(adminOrdersProvider(filter))
            ..invalidate(adminClientsProvider)
            ..invalidate(teamProvider),
        ),
      ],
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              0,
            ),
            child: ChipRow(
              children: [
                SellerFilter(
                  sellers: sellers,
                  selected: _sellerId,
                  onChanged: (id) => setState(() {
                    _sellerId = id;
                    if (client != null && client.sellerId != id) {
                      _clientId = null;
                    }
                  }),
                ),
                InputChip(
                  avatar: const Icon(Icons.storefront_outlined),
                  label: Text(client?.businessName ?? 'Todos os clientes'),
                  selected: client != null,
                  onPressed: () async {
                    final picked = await pickAdminClient(
                      context,
                      clients
                          .where(
                            (c) =>
                                c.status != ClientStatus.merged &&
                                (_sellerId == null || c.sellerId == _sellerId),
                          )
                          .toList(),
                    );
                    if (picked != null) {
                      setState(() => _clientId = picked.id);
                    }
                  },
                  onDeleted: client == null
                      ? null
                      : () => setState(() => _clientId = null),
                  deleteButtonTooltipMessage: 'Todos os clientes',
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.xs,
            ),
            child: ChipRow(
              children: [
                for (final period in OrderPeriod.values)
                  ChoiceChip(
                    label: Text(period.label),
                    selected: period == _period,
                    onSelected: (_) => setState(() => _period = period),
                  ),
              ],
            ),
          ),
          Expanded(
            child: AdminAsync(
              value: orders,
              onRetry: () => ref
                ..invalidate(adminOrdersProvider(filter))
                ..invalidate(adminClientsProvider)
                ..invalidate(teamProvider),
              data: (list) => _OrderList(
                orders: list,
                clients: clientById,
                sellerNames: names,
                showSeller: _sellerId == null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OrderList extends StatelessWidget {
  const _OrderList({
    required this.orders,
    required this.clients,
    required this.sellerNames,
    required this.showSeller,
  });

  final List<AdminOrder> orders;
  final Map<String, AdminClient> clients;
  final Map<String, String> sellerNames;
  final bool showSeller;

  @override
  Widget build(BuildContext context) {
    if (orders.isEmpty) {
      return const EmptyState(
        icon: Icons.receipt_long_outlined,
        title: 'Nenhum pedido com esses filtros',
        message: 'Troque o período, o vendedor ou o cliente.',
      );
    }
    final summary = ordersSummary(orders);
    final theme = Theme.of(context);
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.lg,
      ),
      itemCount: orders.length + 1,
      itemBuilder: (context, i) {
        if (i == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: Text(
              '${summary.count} ${summary.count == 1 ? 'pedido' : 'pedidos'}'
              ' · ${formatCents(summary.totalCents)}'
              '${summary.cancelled == 0 ? '' : ' · ${summary.cancelled} cancelado${summary.cancelled == 1 ? '' : 's'}'}',
              style: theme.textTheme.titleSmall,
            ),
          );
        }
        final order = orders[i - 1];
        final client = clients[order.clientId];
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
          child: AdminOrderTile(
            order: order,
            client: client,
            sellerName: showSeller ? sellerNames[order.sellerId] : null,
            onTap: () => context.push(Routes.adminOrder(order.id)),
          ),
        );
      },
    );
  }
}

/// Uma linha da lista de pedidos.
class AdminOrderTile extends StatelessWidget {
  const AdminOrderTile({
    super.key,
    required this.order,
    required this.client,
    this.sellerName,
    this.onTap,
  });

  final AdminOrder order;
  final AdminClient? client;
  final String? sellerName;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final chips = [
      if (order.isCancelled)
        const StatusChip(label: 'Cancelado', tone: StatusTone.negative),
      if (client?.status == ClientStatus.rejected)
        const StatusChip(
          label: 'Cliente recusado',
          tone: StatusTone.negative,
          icon: Icons.block,
        ),
      if (client?.status == ClientStatus.pending)
        const StatusChip(
          label: 'Cliente aguardando aprovação',
          tone: StatusTone.neutral,
          icon: Icons.hourglass_empty,
        ),
      if (order.revision > 0)
        const StatusChip(
          label: 'Editado',
          tone: StatusTone.neutral,
          icon: Icons.edit_outlined,
        ),
    ];
    return AppCard(
      onTap: onTap,
      child: Row(
        spacing: AppSpacing.sm,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.xxs,
              children: [
                Text(
                  '${formatOrderNumber(order.number)} · '
                  '${client?.businessName ?? 'Cliente não encontrado'}',
                  style: theme.textTheme.titleMedium,
                ),
                Text(
                  [formatDateTime(order.orderedAt), ?sellerName].join(' · '),
                  style: muted,
                ),
                if (chips.isNotEmpty)
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xxs,
                    children: chips,
                  ),
              ],
            ),
          ),
          Text(
            formatCents(order.totalCents),
            style: theme.textTheme.titleMedium?.copyWith(
              decoration: order.isCancelled ? TextDecoration.lineThrough : null,
            ),
          ),
        ],
      ),
    );
  }
}
