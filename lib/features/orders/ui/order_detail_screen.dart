import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/format.dart';
import '../../../core/router.dart';
import '../../../core/ui/confirm_dialog.dart';
import '../../clients/ui/client_view.dart';
import '../data/order_repository.dart';
import '../domain/order_draft.dart';
import '../domain/order_summary.dart';
import 'share_pdf_button.dart';
import 'sync_icon.dart';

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
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final order = summary.order;
    final payment = order.paymentMethod;
    final notes = order.notes;

    return Scaffold(
      appBar: AppBar(title: Text('Pedido ${formatOrderNumber(order.number)}')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          ListTile(
            leading: SyncIcon(summary.syncState),
            title: Text(
              summary.isCancelled
                  ? 'Cancelado · ${syncLabel(summary.syncState)}'
                  : syncLabel(summary.syncState),
            ),
            subtitle: Text(formatDateTime(order.orderedAt)),
          ),
          ClientView(summary.client),
          const Divider(),
          for (final item in items)
            ListTile(
              title: Text(item.productName),
              subtitle: Text(
                [
                  '${item.productCode} · '
                      '${formatQuantity(item.quantity, item.saleUnit)} × '
                      '${formatCents(item.priceCents)}',
                  if (item.priceCents != item.listPriceCents)
                    'Tabela: ${formatCents(item.listPriceCents)}',
                ].join('\n'),
              ),
              trailing: Text(formatCents(item.priceCents * item.quantity)),
            ),
          const Divider(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 12,
              children: [
                Text('Total', style: Theme.of(context).textTheme.titleLarge),
                Text(
                  formatCents(order.totalCents),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ],
            ),
          ),
          if (payment != null)
            ListTile(
              title: const Text('Forma de pagamento'),
              subtitle: Text(payment),
            ),
          if (notes != null)
            ListTile(title: const Text('Observação'), subtitle: Text(notes)),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SharePdfButton(
                  order: order,
                  client: summary.client,
                  items: items,
                ),
                if (summary.canChange) ...[
                  const SizedBox(height: 8),
                  FilledButton.tonalIcon(
                    onPressed: () => context.push(Routes.editOrder(order.id)),
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Editar pedido'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () => _cancel(context, ref, summary),
                    icon: const Icon(Icons.cancel_outlined),
                    label: const Text('Cancelar pedido'),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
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
