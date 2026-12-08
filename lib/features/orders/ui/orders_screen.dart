import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/format.dart';
import '../../../core/router.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/app_navigation_bar.dart';
import '../../../core/ui/bottom_action_bar.dart';
import '../../../core/ui/empty_state.dart';
import '../../../core/ui/responsive.dart';
import '../../../core/ui/search_field.dart';
import '../data/order_repository.dart';
import '../domain/order_draft.dart';
import '../domain/order_summary.dart';
import 'order_card.dart';
import 'sync_status.dart';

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
      body: ContentWidth(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SearchField(
              hint: 'Buscar por cliente',
              onChanged: (value) => setState(() => _client = value),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: InputChip(
                  avatar: const Icon(Icons.date_range),
                  label: Text(
                    period == null
                        ? 'Qualquer data'
                        : '${formatDate(period.start)} a '
                              '${formatDate(period.end)}',
                  ),
                  selected: period != null,
                  showCheckmark: false,
                  onPressed: _pickPeriod,
                  deleteButtonTooltipMessage: 'Limpar data',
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
                    loading: () => const LoadingView(),
                    error: (error, stack) => EmptyState.error(
                      title: 'Não foi possível abrir os pedidos',
                      message: '$error',
                    ),
                    data: _buildList,
                  ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: const BottomActionBar(
        navigation: AppNavigationBar(current: AppDestination.orders),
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
      return all.isEmpty
          ? const EmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'Nenhum pedido ainda.',
              message: 'Os pedidos confirmados aparecem aqui.',
            )
          : const EmptyState(
              icon: Icons.search_off,
              title: 'Nenhum pedido encontrado.',
              message: 'Confira o nome do cliente ou o período.',
            );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.md),
      itemCount: orders.length,
      separatorBuilder: (context, index) =>
          const SizedBox(height: AppSpacing.xs),
      itemBuilder: (context, index) {
        final summary = orders[index];
        final order = summary.order;
        return OrderCard(
          clientName: summary.client.businessName,
          number: formatOrderNumber(order.number),
          orderedAt: order.orderedAt,
          totalCents: order.totalCents,
          cancelled: summary.isCancelled,
          statuses: orderStatusChips(summary),
          onTap: () => context.push(Routes.order(order.id)),
        );
      },
    );
  }
}
