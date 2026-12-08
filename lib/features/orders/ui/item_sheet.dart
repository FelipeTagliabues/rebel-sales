import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/format.dart';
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
    final line = widget.line;
    final listPrice = line.listPriceFor(_unit);
    final result = _result;
    final difference = result == null ? 0 : result.priceCents - listPrice;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(line.productName, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          SegmentedButton<SaleUnit>(
            segments: [
              ButtonSegment(
                value: SaleUnit.pack,
                label: Text('Fardo com ${line.unitsPerPack}'),
              ),
              const ButtonSegment(value: SaleUnit.unit, label: Text('Unidade')),
            ],
            selected: {_unit},
            onSelectionChanged: (selection) => setState(() {
              _unit = selection.single;
              _price.text = centsToText(line.listPriceFor(_unit));
            }),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              IconButton.outlined(
                tooltip: 'Diminuir',
                onPressed: () => _step(-1),
                icon: const Icon(Icons.remove),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: TextField(
                    key: const Key('quantity'),
                    controller: _quantity,
                    autofocus: true,
                    textAlign: TextAlign.center,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(5),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'Quantidade',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => _submit(),
                  ),
                ),
              ),
              IconButton.outlined(
                tooltip: 'Aumentar',
                onPressed: () => _step(1),
                icon: const Icon(Icons.add),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('price'),
            controller: _price,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: _unit == SaleUnit.pack
                  ? 'Preço do fardo'
                  : 'Preço da unidade',
              prefixText: 'R\$ ',
              border: const OutlineInputBorder(),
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
          const SizedBox(height: 16),
          FilledButton(
            onPressed: result == null ? null : _submit,
            child: Text(
              result == null
                  ? 'Confira os valores'
                  : '${widget.isNew ? 'Incluir' : 'Atualizar'} · '
                        '${formatCents(result.totalCents)}',
            ),
          ),
        ],
      ),
    );
  }
}
