import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/format.dart';
import '../../../core/router.dart';
import '../../../core/database/app_database.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/app_card.dart';
import '../../../core/ui/bottom_action_bar.dart';
import '../../../core/ui/buttons.dart';
import '../../../core/ui/confirm_dialog.dart';
import '../../../core/ui/empty_state.dart';
import '../../../core/ui/responsive.dart';
import '../../../core/ui/section_header.dart';
import '../../../core/ui/summary_header.dart';
import '../../clients/ui/client_view.dart';
import '../data/order_repository.dart';
import '../domain/order_draft.dart';
import '../domain/order_summary.dart';
import 'share_pdf_button.dart';
import 'sync_status.dart';

class OrderDetailScreen extends ConsumerWidget {
  const OrderDetailScreen({super.key, required this.orderId});

  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref
        .watch(ordersProvider)
        .value
        ?.where((s) => s.order.id == orderId)
        .firstOrNull;
    final items = ref.watch(orderItemsProvider(orderId)).value;
    if (summary == null || items == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Pedido')),
        body: const LoadingView(),
      );
    }
    final order = summary.order;
    final payment = order.paymentMethod;
    final notes = order.notes;

    return Scaffold(
      appBar: AppBar(title: Text('Pedido ${formatOrderNumber(order.number)}')),
      body: ContentWidth(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            SummaryHeader(
              title: 'Total do pedido',
              value: formatCents(order.totalCents),
              caption: formatDateTime(order.orderedAt),
              trailing: Wrap(
                spacing: AppSpacing.xxs,
                runSpacing: AppSpacing.xxs,
                children: orderStatusChips(summary),
              ),
            ),
            if (_notice(
                  summary,
                  ref.watch(orderSendErrorProvider(orderId)).value,
                )
                case final notice?) ...[
              const SizedBox(height: AppSpacing.sm),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpacing.sm,
                  children: [
                    Text(notice),
                    if (summary.syncState == SyncState.conflict)
                      SecondaryButton(
                        label: 'Entendi',
                        icon: Icons.check,
                        onPressed: () => ref
                            .read(orderRepositoryProvider)
                            .acknowledgeAdminEdit(order.id),
                      ),
                  ],
                ),
              ),
            ],
            const SectionHeader('Cliente'),
            ClientView(summary.client),
            SectionHeader('Itens (${items.length})'),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final (index, item) in items.indexed) ...[
                    if (index > 0) const Divider(),
                    _ItemRow(item),
                  ],
                ],
              ),
            ),
            if (payment != null || notes != null) ...[
              const SectionHeader('Pagamento e observação'),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpacing.sm,
                  children: [
                    if (payment != null)
                      _InfoRow(label: 'Forma de pagamento', value: payment),
                    if (notes != null)
                      _InfoRow(label: 'Observação', value: notes),
                  ],
                ),
              ),
            ],
            if (summary.canChange) ...[
              const SizedBox(height: AppSpacing.lg),
              SecondaryButton(
                label: 'Editar pedido',
                icon: Icons.edit_outlined,
                onPressed: () => context.push(Routes.editOrder(order.id)),
              ),
              const SizedBox(height: AppSpacing.xs),
              SecondaryButton(
                label: 'Cancelar pedido',
                icon: Icons.cancel_outlined,
                destructive: true,
                onPressed: () => _cancel(context, ref, summary),
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: BottomActionBar(
        action: SharePdfButton(
          order: order,
          client: summary.client,
          items: items,
        ),
      ),
    );
  }

  /// Aviso sobre o envio, quando há o que o vendedor precisa saber.
  String? _notice(OrderSummary summary, String? error) {
    return switch (summary.syncState) {
      SyncState.conflict =>
        'A administradora alterou este pedido. Vale a versão dela, que é a '
            'que aparece aqui; nenhuma alteração sua foi aceita depois disso.',
      SyncState.sending => 'Enviando o pedido...',
      SyncState.error || SyncState.pending => error,
      _ => null,
    };
  }

  Future<void> _cancel(
    BuildContext context,
    WidgetRef ref,
    OrderSummary summary,
  ) async {
    final number = formatOrderNumber(summary.order.number);
    final confirmed = await confirm(
      context,
      title: 'Cancelar o pedido $number?',
      message: 'Não dá para desfazer.',
      action: 'Sim, cancelar',
    );
    if (!confirmed || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(orderRepositoryProvider).cancel(summary.order.id);
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text('Não foi possível cancelar: $error')),
      );
    }
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow(this.item);

  final OrderItem item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final muted = theme.colorScheme.onSurfaceVariant;

    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.sm,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.productName, style: text.titleMedium),
                  Text(
                    '${item.productCode} · '
                    '${formatQuantity(item.quantity, item.saleUnit)} × '
                    '${formatCents(item.priceCents)}',
                    style: text.bodyMedium?.copyWith(color: muted),
                  ),
                  if (item.priceCents != item.listPriceCents)
                    Text(
                      'Tabela: ${formatCents(item.listPriceCents)}',
                      style: text.bodySmall?.copyWith(color: muted),
                    ),
                ],
              ),
            ),
            Text(
              formatCents(item.priceCents * item.quantity),
              style: text.titleMedium?.copyWith(
                color: AppPalette.of(context).price,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          Text(value, style: theme.textTheme.bodyLarge),
        ],
      ),
    );
  }
}
