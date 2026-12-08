import '../../../core/database/app_database.dart';
import '../../../core/format.dart';
import 'order_draft.dart';

class ReceiptItem {
  const ReceiptItem({
    required this.name,
    required this.detail,
    required this.quantity,
    required this.price,
    required this.total,
  });

  final String name;

  /// Código e, na venda em fardo, quantas unidades ele tem.
  final String detail;
  final String quantity;
  final String price;
  final String total;
}

/// O que o PDF do pedido mostra, já em texto. A aparência fica em
/// `data/order_pdf_style.dart`.
///
/// O cliente vê só o preço praticado, não o de tabela.
class OrderReceipt {
  OrderReceipt(Order order, Client client, List<OrderItem> orderItems)
    : number = formatOrderNumber(order.number),
      date = formatDateTime(order.orderedAt),
      isCancelled = order.status == OrderStatus.cancelled,
      businessName = client.businessName,
      clientLines = [
        'Responsável: ${client.ownerName}',
        [
          '${client.street}, ${client.number}',
          ?client.neighborhood,
          [client.city, ?client.state].join(' - '),
        ].join(', '),
        'Telefone: ${client.phone}',
        'Cliente ${client.protocol}',
      ],
      items = [
        for (final item in orderItems)
          ReceiptItem(
            name: item.productName,
            detail: [
              'Cód. ${item.productCode}',
              if (item.saleUnit == SaleUnit.pack)
                'fardo com ${item.unitsPerPack}',
            ].join(' · '),
            quantity: formatQuantity(item.quantity, item.saleUnit),
            price: formatCents(item.priceCents),
            total: formatCents(item.priceCents * item.quantity),
          ),
      ],
      total = formatCents(order.totalCents),
      paymentMethod = order.paymentMethod,
      notes = order.notes,
      fileName = _fileName(order.number, client.businessName);

  final String number;
  final String date;
  final bool isCancelled;
  final String businessName;
  final List<String> clientLines;
  final List<ReceiptItem> items;
  final String total;
  final String? paymentMethod;
  final String? notes;

  /// `pedido-0001-mercado-central.pdf`, o nome que aparece no WhatsApp.
  final String fileName;

  static String _fileName(int number, String businessName) {
    final slug = normalizeForSearch(businessName)
        .replaceAll(RegExp('[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    final digits = formatOrderNumber(number).substring(1);
    return '${['pedido', digits, if (slug.isNotEmpty) slug].join('-')}.pdf';
  }
}
