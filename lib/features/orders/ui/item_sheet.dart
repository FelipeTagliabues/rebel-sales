import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/format.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/buttons.dart';
import '../../../core/ui/responsive.dart';
import '../domain/order_draft.dart';

/// Quantidade, fardo ou unidade e preço de um item.
/// Devolve o item ajustado, ou `null` se a pessoa fechar.
Future<OrderLine?> showItemSheet(
  BuildContext context,
  OrderLine line, {
  required bool isNew,
}) {
  return showModalBottomSheet<OrderLine>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => _ItemSheet(line, isNew),
  );
}

class _ItemSheet extends StatefulWidget {
  const _ItemSheet(this.line, this.isNew);

  final OrderLine line;
  final bool isNew;

  @override
  State<_ItemSheet> createState() => _ItemSheetState();
}

class _ItemSheetState extends State<_ItemSheet> {
  late var _unit = widget.line.saleUnit;
  late final _quantity = TextEditingController(text: '${widget.line.quantity}');
  late final _price = TextEditingController(
    text: centsToText(widget.line.priceCents),
  );

  @override
  void initState() {
    super.initState();
    // Selecionado, para digitar por cima.
    _quantity.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _quantity.text.length,
    );
  }

  @override
  void dispose() {
    _quantity.dispose();
    _price.dispose();
    super.dispose();
  }

  /// O item como está nos campos; `null` se algum for inválido.
  OrderLine? get _result {
    final quantity = int.tryParse(_quantity.text);
    final price = parseCents(_price.text);
    if (quantity == null || quantity <= 0 || price == null) return null;
    return widget.line.copyWith(
      saleUnit: _unit,
      quantity: quantity,
      priceCents: price,
    );
  }

  void _step(int delta) {
    final next = (int.tryParse(_quantity.text) ?? 0) + delta;
    if (next < 1) return;
    setState(() => _quantity.text = '$next');
  }

  void _submit() {
    final result = _result;
    if (result != null) Navigator.pop(context, result);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final line = widget.line;
    final listPrice = line.listPriceFor(_unit);
    final result = _result;
    final difference = result == null ? 0 : result.priceCents - listPrice;

    return SingleChildScrollView(
      padding: EdgeInsets.only(
        left: AppSpacing.md,
        right: AppSpacing.md,
        bottom: AppSpacing.md + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: ContentWidth(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.sm,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(line.productName, style: theme.textTheme.titleLarge),
                Text(
                  line.productCode,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            SegmentedButton<SaleUnit>(
              segments: [
                ButtonSegment(
                  value: SaleUnit.pack,
                  label: Text('Fardo com ${line.unitsPerPack}'),
                ),
                const ButtonSegment(
                  value: SaleUnit.unit,
                  label: Text('Unidade'),
                ),
              ],
              selected: {_unit},
              onSelectionChanged: (selection) => setState(() {
                _unit = selection.single;
                _price.text = centsToText(line.listPriceFor(_unit));
              }),
            ),
            Row(
              spacing: AppSpacing.xs,
              children: [
                IconButton.outlined(
                  tooltip: 'Diminuir',
                  onPressed: () => _step(-1),
                  icon: const Icon(Icons.remove),
                ),
                Expanded(
                  child: TextField(
                    key: const Key('quantity'),
                    controller: _quantity,
                    autofocus: true,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleLarge,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(5),
                    ],
                    decoration: const InputDecoration(labelText: 'Quantidade'),
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => _submit(),
                  ),
                ),
                IconButton.outlined(
                  tooltip: 'Aumentar',
                  onPressed: () => _step(1),
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
            TextField(
              key: const Key('price'),
              controller: _price,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: _unit == SaleUnit.pack
                    ? 'Preço do fardo'
                    : 'Preço da unidade',
                prefixText: 'R\$ ',
                helperText: [
                  'Tabela: ${formatCents(listPrice)}',
                  if (difference < 0) 'desconto de ${formatCents(-difference)}',
                  if (difference > 0) 'acréscimo de ${formatCents(difference)}',
                ].join(' · '),
                errorText: parseCents(_price.text) == null
                    ? 'Preço inválido'
                    : null,
              ),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: AppSpacing.xxs),
            PrimaryButton(
              label: result == null
                  ? 'Confira os valores'
                  : '${widget.isNew ? 'Incluir' : 'Atualizar'} · '
                        '${formatCents(result.totalCents)}',
              onPressed: result == null ? null : _submit,
            ),
          ],
        ),
      ),
    );
  }
}
