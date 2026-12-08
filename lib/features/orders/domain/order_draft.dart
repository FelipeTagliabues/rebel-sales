import '../../../core/database/app_database.dart';

/// Item enquanto o pedido está sendo montado ou editado.
class OrderLine {
  const OrderLine({
    required this.productId,
    required this.productCode,
    required this.productName,
    required this.saleUnit,
    required this.quantity,
    required this.unitsPerPack,
    required this.unitListPriceCents,
    required this.priceCents,
    this.id,
  });

  /// Item novo de um produto do catálogo, pelo preço de tabela.
  factory OrderLine.fromProduct(
    Product product, {
    SaleUnit saleUnit = SaleUnit.pack,
    int quantity = 1,
  }) {
    final line = OrderLine(
      productId: product.id,
      productCode: product.code,
      productName: product.name,
      saleUnit: saleUnit,
      quantity: quantity,
      unitsPerPack: product.unitsPerPack,
      unitListPriceCents: product.unitPriceCents,
      priceCents: 0,
    );
    return line.copyWith(priceCents: line.listPriceCents);
  }

  /// Item já gravado: mantém os preços copiados na venda.
  factory OrderLine.fromItem(OrderItem item) => OrderLine(
    id: item.id,
    productId: item.productId,
    productCode: item.productCode,
    productName: item.productName,
    saleUnit: item.saleUnit,
    quantity: item.quantity,
    unitsPerPack: item.unitsPerPack,
    unitListPriceCents: item.saleUnit == SaleUnit.pack
        ? item.listPriceCents ~/ item.unitsPerPack
        : item.listPriceCents,
    priceCents: item.priceCents,
  );

  factory OrderLine.fromJson(Map<String, Object?> json) => OrderLine(
    productId: json['product_id']! as String,
    productCode: json['product_code']! as String,
    productName: json['product_name']! as String,
    saleUnit: SaleUnit.values.byName(json['sale_unit']! as String),
    quantity: json['quantity']! as int,
    unitsPerPack: json['units_per_pack']! as int,
    unitListPriceCents: json['unit_list_price_cents']! as int,
    priceCents: json['price_cents']! as int,
  );

  /// Para o rascunho, que só guarda itens ainda sem [id].
  Map<String, Object?> toJson() => {
    'product_id': productId,
    'product_code': productCode,
    'product_name': productName,
    'sale_unit': saleUnit.name,
    'quantity': quantity,
    'units_per_pack': unitsPerPack,
    'unit_list_price_cents': unitListPriceCents,
    'price_cents': priceCents,
  };

  /// `null` enquanto o item não foi gravado.
  final String? id;
  final String productId;
  final String productCode;
  final String productName;
  final SaleUnit saleUnit;
  final int quantity;
  final int unitsPerPack;

  /// Preço de tabela de uma unidade.
  final int unitListPriceCents;

  /// Preço praticado por fardo ou por unidade, conforme [saleUnit].
  final int priceCents;

  /// Preço de tabela por fardo ou por unidade, conforme [saleUnit].
  int get listPriceCents => listPriceFor(saleUnit);

  /// O fardo vale as unidades que contém vezes o preço unitário.
  int listPriceFor(SaleUnit unit) => unit == SaleUnit.pack
      ? unitListPriceCents * unitsPerPack
      : unitListPriceCents;

  int get totalCents => priceCents * quantity;

  OrderLine copyWith({SaleUnit? saleUnit, int? quantity, int? priceCents}) {
    return OrderLine(
      id: id,
      productId: productId,
      productCode: productCode,
      productName: productName,
      saleUnit: saleUnit ?? this.saleUnit,
      quantity: quantity ?? this.quantity,
      unitsPerPack: unitsPerPack,
      unitListPriceCents: unitListPriceCents,
      priceCents: priceCents ?? this.priceCents,
    );
  }
}

class OrderDraft {
  const OrderDraft({
    required this.clientId,
    required this.lines,
    this.paymentMethod = '',
    this.notes = '',
  });

  factory OrderDraft.fromJson(Map<String, Object?> json) => OrderDraft(
    clientId: json['client_id']! as String,
    lines: [
      for (final line in json['lines']! as List)
        OrderLine.fromJson(line as Map<String, Object?>),
    ],
    paymentMethod: json['payment_method']! as String,
    notes: json['notes']! as String,
  );

  Map<String, Object?> toJson() => {
    'client_id': clientId,
    'lines': [for (final line in lines) line.toJson()],
    'payment_method': paymentMethod,
    'notes': notes,
  };

  final String clientId;
  final List<OrderLine> lines;
  final String paymentMethod;
  final String notes;
}

int orderTotalCents(Iterable<OrderLine> lines) =>
    lines.fold(0, (total, line) => total + line.totalCents);

String formatOrderNumber(int number) => '#${'$number'.padLeft(4, '0')}';

/// "2 fardos", "1 unidade".
String formatQuantity(int quantity, SaleUnit unit) {
  final name = unit == SaleUnit.pack ? 'fardo' : 'unidade';
  return '$quantity $name${quantity == 1 ? '' : 's'}';
}
