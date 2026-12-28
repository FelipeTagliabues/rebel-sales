import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/format.dart';
import '../../../core/router.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/app_card.dart';
import '../../../core/ui/confirm_dialog.dart';
import '../../../core/ui/section_header.dart';
import '../../../core/ui/status_chip.dart';
import '../../../core/ui/summary_header.dart';
import '../../clients/ui/client_card.dart';
import '../../orders/domain/order_draft.dart' show formatOrderNumber;
import '../data/admin_gateway.dart';
import '../data/admin_providers.dart';
import '../domain/admin_models.dart';
import '../domain/order_edit.dart';
import 'admin_page.dart';
import 'admin_pickers.dart';

/// Detalhe do pedido no servidor: itens, cliente, vendedor e as ações da
/// administradora (editar, trocar o cliente, cancelar).
class AdminOrderDetailScreen extends ConsumerWidget {
  const AdminOrderDetailScreen({super.key, required this.orderId});

  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final order = ref.watch(adminOrderProvider(orderId));
    final items = ref.watch(adminOrderItemsProvider(orderId));
    void retry() {
      ref
        ..invalidate(adminOrderProvider(orderId))
        ..invalidate(adminOrderItemsProvider(orderId))
        ..invalidate(adminClientsProvider)
        ..invalidate(teamProvider);
    }

    final title = order.value == null
        ? 'Pedido'
        : 'Pedido ${formatOrderNumber(order.value!.number)}';
    return AdminPage(
      title: title,
      body: AdminAsync(
        value: order,
        onRetry: retry,
        data: (order) => AdminAsync(
          value: items,
          onRetry: retry,
          data: (items) => _Detail(order: order, items: items),
        ),
      ),
    );
  }
}

class _Detail extends ConsumerWidget {
  const _Detail({required this.order, required this.items});

  final AdminOrder order;
  final List<AdminOrderItem> items;

  void _refresh(WidgetRef ref) {
    ref
      ..invalidate(adminOrderProvider(order.id))
      ..invalidate(adminOrderItemsProvider(order.id))
      ..invalidate(adminOrdersProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final clients = ref.watch(adminClientsProvider).value ?? const [];
    final names = ref.watch(memberNamesProvider).value ?? const {};
    final client = clients.where((c) => c.id == order.clientId).firstOrNull;
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final payment = order.paymentMethod;
    final notes = order.notes;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        SummaryHeader(
          title: 'Total do pedido',
          value: formatCents(order.totalCents),
          caption:
              '${formatDateTime(order.orderedAt)} · '
              'vendedor ${names[order.sellerId] ?? '—'}',
          trailing: Wrap(
            spacing: AppSpacing.xxs,
            runSpacing: AppSpacing.xxs,
            children: [
              if (order.isCancelled)
                const StatusChip(label: 'Cancelado', tone: StatusTone.negative)
              else
                const StatusChip(
                  label: 'Confirmado',
                  tone: StatusTone.positive,
                ),
              if (order.revision > 0)
                StatusChip(
                  label: 'Editado ${order.revision}×',
                  tone: StatusTone.neutral,
                  icon: Icons.edit_outlined,
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [
            if (!order.isCancelled)
              FilledButton.icon(
                onPressed: () => context.push(Routes.adminEditOrder(order.id)),
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Editar itens'),
              ),
            OutlinedButton.icon(
              onPressed: () => _reassign(context, ref, clients),
              icon: const Icon(Icons.swap_horiz),
              label: const Text('Trocar cliente'),
            ),
            if (!order.isCancelled)
              OutlinedButton.icon(
                onPressed: () => _cancel(context, ref),
                icon: const Icon(Icons.cancel_outlined),
                label: const Text('Cancelar pedido'),
              ),
          ],
        ),
        if (client?.status == ClientStatus.rejected) ...[
          const SizedBox(height: AppSpacing.sm),
          AppCard(
            child: Text(
              'O cliente deste pedido foi recusado. O pedido continua '
              'guardado: troque o cliente (do mesmo vendedor) ou mescle o '
              'cliente com o certo na tela de clientes.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ),
        ],
        const SectionHeader('Cliente'),
        if (client == null)
          Text('Cliente não encontrado.', style: muted)
        else
          ClientCard(
            businessName: client.businessName,
            ownerName: client.ownerName,
            city: client.city,
            protocol: client.protocol,
            status: client.status.name,
            onTap: () => context.push(Routes.adminClient(client.id)),
          ),
        SectionHeader('Itens (${items.length})'),
        for (final item in items)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: AppCard(
              child: Row(
                spacing: AppSpacing.sm,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.productName,
                          style: theme.textTheme.titleSmall,
                        ),
                        Text(
                          '${item.productCode} · ${quantityLabel(item)}',
                          style: muted,
                        ),
                        Text(priceLabel(item), style: muted),
                      ],
                    ),
                  ),
                  Text(
                    formatCents(item.totalCents),
                    style: theme.textTheme.titleSmall,
                  ),
                ],
              ),
            ),
          ),
        if (payment != null || notes != null)
          const SectionHeader('Observações'),
        if (payment != null) Text('Pagamento: $payment'),
        if (notes != null) Text(notes),
        if (order.lastEditedBy != null) ...[
          const SizedBox(height: AppSpacing.md),
          Text(
            'Última edição por ${names[order.lastEditedBy] ?? 'administradora'}'
            ' (revisão ${order.revision}). O aparelho do vendedor recebe esta '
            'versão na próxima sincronização.',
            style: muted,
          ),
        ],
      ],
    );
  }

  Future<void> _reassign(
    BuildContext context,
    WidgetRef ref,
    List<AdminClient> clients,
  ) async {
    final options = clients
        .where(
          (c) =>
              c.sellerId == order.sellerId &&
              c.id != order.clientId &&
              c.status != ClientStatus.merged &&
              c.status != ClientStatus.rejected,
        )
        .toList();
    final picked = await pickAdminClient(
      context,
      options,
      title: 'Trocar o cliente do pedido',
    );
    if (picked == null || !context.mounted) return;
    final ok = await runAdminAction(
      context,
      () => ref.read(adminGatewayProvider).reassignOrder(order.id, picked.id),
      success: 'Cliente trocado para ${picked.businessName}.',
    );
    if (ok) _refresh(ref);
  }

  Future<void> _cancel(BuildContext context, WidgetRef ref) async {
    final ok = await confirm(
      context,
      title: 'Cancelar o pedido ${formatOrderNumber(order.number)}?',
      message:
          'O pedido continua no histórico, marcado como cancelado, e sai das '
          'somas de vendas.',
      action: 'Cancelar pedido',
    );
    if (!ok || !context.mounted) return;
    final done = await runAdminAction(
      context,
      () => ref
          .read(adminGatewayProvider)
          .saveOrder(order.copyWith(status: 'cancelled'), items),
      success: 'Pedido cancelado.',
    );
    if (done) _refresh(ref);
  }
}
