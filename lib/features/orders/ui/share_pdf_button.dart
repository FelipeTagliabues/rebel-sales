import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../data/order_pdf.dart';
import '../data/share_file.dart';
import '../domain/order_receipt.dart';

/// Gera o PDF na hora, então ele sempre reflete a versão atual do pedido.
class SharePdfButton extends ConsumerStatefulWidget {
  const SharePdfButton({
    super.key,
    required this.order,
    required this.client,
    required this.items,
  });

  final Order order;
  final Client client;
  final List<OrderItem> items;

  @override
  ConsumerState<SharePdfButton> createState() => _SharePdfButtonState();
}

class _SharePdfButtonState extends ConsumerState<SharePdfButton> {
  var _busy = false;

  Future<void> _share() async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final share = ref.read(sharePdfProvider);
    try {
      final receipt = OrderReceipt(widget.order, widget.client, widget.items);
      await share(await buildOrderPdf(receipt), receipt.fileName);
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text('Não foi possível compartilhar: $error')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      onPressed: _busy ? null : _share,
      icon: const Icon(Icons.share_outlined),
      label: const Text('Enviar PDF por WhatsApp'),
    );
  }
}
