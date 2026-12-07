import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/format.dart';
import '../../../core/router.dart';
import '../../../core/ui/search_field.dart';
import '../data/order_repository.dart';
import '../domain/order_draft.dart';
import '../domain/order_summary.dart';
import 'sync_icon.dart';

class OrdersScreen extends ConsumerStatefulWidget {
  const OrdersScreen({super.key});

  @override
  ConsumerState<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends ConsumerState<OrdersScreen> {
  var _client = '';
  DateTimeRange? _period;

  Future<void> _pickPeriod() async {
    final period = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2026),
      lastDate: DateTime.now(),
      initialDateRange: _period,
    );
    if (period != null && mounted) setState(() => _period = period);
  }

  @override
  Widget build(BuildContext context) {
    final period = _period;
    return Scaffold(
      appBar: AppBar(title: const Text('Pedidos')),
      body: Column(
        children: [
          SearchField(
            hint: 'Buscar por cliente',
            onChanged: (value) => setState(() => _client = value),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: Alignment.centerLeft,
              child: InputChip(
                avatar: const Icon(Icons.date_range, size: 18),
                label: Text(
                  period == null
                      ? 'Qualquer data'
                      : '${formatDate(period.start)} a '
                            '${formatDate(period.end)}',
                ),
                onPressed: _pickPeriod,
                onDeleted: period == null
                    ? null
                    : () => setState(() => _period = null),
              ),
            ),
          ),
          Expanded(
            child: ref
                .watch(ordersProvider)
                .when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (error, stack) =>
                      Center(child: Text('Erro ao abrir os pedidos: $error')),
                  data: _buildList,
                ),
          ),
        ],
      ),
    );
  }

  Widget _buildList(List<OrderSummary> all) {
    final orders = filterOrders(
      all,
      client: _client,
      from: _period?.start,
      to: _period?.end,
    );
    if (orders.isEmpty) {
      return Center(
        child: Text(
          all.isEmpty ? 'Nenhum pedido ainda.' : 'Nenhum pedido encontrado.',
        ),
      );
    }
    return ListView.builder(
      itemCount: orders.length,
      itemBuilder: (context, index) {
        final summary = orders[index];
        final order = summary.order;
        return ListTile(
          title: Text(summary.client.businessName),
          // O total vai embaixo: ao lado, não caberia com fonte grande.
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${formatOrderNumber(order.number)} · '
                '${formatDateTime(order.orderedAt)}',
              ),
              Text(
                formatCents(order.totalCents),
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  decoration: summary.isCancelled
                      ? TextDecoration.lineThrough
                      : null,
                ),
              ),
              if (summary.isCancelled) const Text('Cancelado'),
            ],
          ),
          trailing: SyncIcon(summary.syncState),
          onTap: () => context.push(Routes.order(order.id)),
        );
      },
    );
  }
}
