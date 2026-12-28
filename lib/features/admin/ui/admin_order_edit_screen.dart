import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/format.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/app_card.dart';
import '../../../core/ui/buttons.dart';
import '../../../core/ui/section_header.dart';
import '../../orders/domain/order_draft.dart' show formatOrderNumber;
import '../data/admin_gateway.dart';
import '../data/admin_providers.dart';
import '../domain/admin_models.dart';
import '../domain/order_edit.dart';
import 'admin_page.dart';
import 'admin_pickers.dart';

/// Edição do pedido pela administradora: quantidades, preços, itens,
/// pagamento e observações. Salva tudo numa transação no servidor
/// (`admin_save_order`), que sobe a revisão.
class AdminOrderEditScreen extends ConsumerWidget {
  const AdminOrderEditScreen({super.key, required this.orderId});

  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final order = ref.watch(adminOrderProvider(orderId));
    final items = ref.watch(adminOrderItemsProvider(orderId));
    void retry() {
      ref
        ..invalidate(adminOrderProvider(orderId))
        ..invalidate(adminOrderItemsProvider(orderId));
    }

    return AdminAsync(
      value: order,
      onRetry: retry,
      data: (order) => AdminAsync(
        value: items,
        onRetry: retry,
        data: (items) => _Editor(order: order, items: items),
      ),
    );
  }
}

class _Editor extends ConsumerStatefulWidget {
  const _Editor({required this.order, required this.items});

  final AdminOrder order;
  final List<AdminOrderItem> items;

  @override
  ConsumerState<_Editor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<_Editor> {
  late final List<AdminOrderItem> _items = [...widget.items];
  late final _payment = TextEditingController(
    text: widget.order.paymentMethod ?? '',
  );
  late final _notes = TextEditingController(text: widget.order.notes ?? '');
  bool _saving = false;

  /// Itens com o preço digitado inválido.
  final _badPrices = <String>{};

  @override
  void dispose() {
    _payment.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _update(int index, AdminOrderItem item) =>
      setState(() => _items[index] = item);

  Future<void> _save() async {
    setState(() => _saving = true);
    final order = widget.order.copyWith(
      totalCents: activeTotal(_items),
      paymentMethod: _payment.text,
      notes: _notes.text,
    );
    final ok = await runAdminAction(
      context,
      () => ref.read(adminGatewayProvider).saveOrder(order, _items),
      success: 'Pedido salvo.',
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) {
      ref
        ..invalidate(adminOrderProvider(order.id))
        ..invalidate(adminOrderItemsProvider(order.id))
        ..invalidate(adminOrdersProvider);
      context.pop();
    }
  }

  Future<void> _addItem() async {
    final products = await ref.read(adminProductsProvider.future);
    if (!mounted) return;
    final picked = await pickAdminProduct(context, products);
    if (picked == null) return;
    setState(
      () => _items.add(
        itemFromProduct(
          picked.product,
          orderId: widget.order.id,
          pack: picked.pack,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final problem =
        editProblem(_items) ??
        (_badPrices.isEmpty ? null : 'Corrija os preços em vermelho.');
    final total = activeTotal(_items);

    return AdminPage(
      title: 'Editar ${formatOrderNumber(widget.order.number)}',
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                const SectionHeader('Itens', padding: EdgeInsets.zero),
                const SizedBox(height: AppSpacing.xs),
                for (final (index, item) in _items.indexed)
                  if (item.deletedAt == null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                      child: _ItemEditor(
                        key: ValueKey(item.id),
                        item: item,
                        onChanged: (changed) => _update(index, changed),
                        onPriceValid: (valid) => setState(
                          () => valid
                              ? _badPrices.remove(item.id)
                              : _badPrices.add(item.id),
                        ),
                        onRemove: () {
                          _badPrices.remove(item.id);
                          _update(
                            index,
                            item.copyWith(deletedAt: DateTime.now().toUtc()),
                          );
                        },
                      ),
                    ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: _addItem,
                    icon: const Icon(Icons.add),
                    label: const Text('Incluir produto'),
                  ),
                ),
                const SectionHeader('Pagamento e observações'),
                TextField(
                  controller: _payment,
                  decoration: const InputDecoration(
                    labelText: 'Forma de pagamento',
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  controller: _notes,
                  minLines: 2,
                  maxLines: 5,
                  decoration: const InputDecoration(labelText: 'Observações'),
                ),
              ],
            ),
          ),
          Material(
            color: theme.colorScheme.surfaceContainer,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  spacing: AppSpacing.xs,
                  children: [
                    Text(
                      'Total ${formatCents(total)}',
                      style: theme.textTheme.titleLarge,
                    ),
                    if (problem != null)
                      Text(
                        problem,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.error,
                        ),
                      ),
                    PrimaryButton(
                      label: 'Salvar pedido',
                      icon: Icons.save_outlined,
                      busy: _saving,
                      onPressed: problem != null ? null : _save,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ItemEditor extends StatefulWidget {
  const _ItemEditor({
    super.key,
    required this.item,
    required this.onChanged,
    required this.onRemove,
    required this.onPriceValid,
  });

  final AdminOrderItem item;
  final ValueChanged<AdminOrderItem> onChanged;
  final VoidCallback onRemove;
  final ValueChanged<bool> onPriceValid;

  @override
  State<_ItemEditor> createState() => _ItemEditorState();
}

class _ItemEditorState extends State<_ItemEditor> {
  late final _price = TextEditingController(
    text: centsToText(widget.item.priceCents),
  );

  @override
  void dispose() {
    _price.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final item = widget.item;
    final priceValid = parseCents(_price.text) != null;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.xs,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.productName, style: theme.textTheme.titleSmall),
                    Text(
                      '${item.productCode} · '
                      '${item.isPack ? 'fardo com ${item.unitsPerPack} un.' : 'unidade'}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Tirar ${item.productName}',
                icon: const Icon(Icons.delete_outline),
                onPressed: widget.onRemove,
              ),
            ],
          ),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton.outlined(
                    tooltip: 'Diminuir',
                    icon: const Icon(Icons.remove),
                    onPressed: item.quantity <= 1
                        ? null
                        : () => widget.onChanged(
                            item.copyWith(quantity: item.quantity - 1),
                          ),
                  ),
                  SizedBox(
                    width: AppSizes.minTouch,
                    child: Text(
                      '${item.quantity}',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium,
                      semanticsLabel: 'Quantidade ${item.quantity}',
                    ),
                  ),
                  IconButton.outlined(
                    tooltip: 'Aumentar',
                    icon: const Icon(Icons.add),
                    onPressed: () => widget.onChanged(
                      item.copyWith(quantity: item.quantity + 1),
                    ),
                  ),
                ],
              ),
              SizedBox(
                width: 160,
                child: TextField(
                  controller: _price,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                  ],
                  decoration: InputDecoration(
                    labelText: item.isPack ? 'Preço do fardo' : 'Preço un.',
                    prefixText: 'R\$ ',
                    errorText: priceValid ? null : 'Preço inválido',
                  ),
                  onChanged: (text) {
                    final cents = parseCents(text);
                    setState(() {});
                    widget.onPriceValid(cents != null);
                    if (cents != null) {
                      widget.onChanged(item.copyWith(priceCents: cents));
                    }
                  },
                ),
              ),
              Text(
                formatCents(item.totalCents),
                style: theme.textTheme.titleMedium,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
