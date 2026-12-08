import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Aparência e textos fixos do PDF do pedido. Para trocar o visual (cores,
/// fontes, tamanhos, nome da empresa), mexa só aqui.
abstract final class OrderPdfStyle {
  static const regularFont = 'assets/fonts/roboto-regular.ttf';
  static const boldFont = 'assets/fonts/roboto-bold.ttf';

  static const pageFormat = PdfPageFormat.a4;
  static const margin = pw.EdgeInsets.all(36);

  static const accent = PdfColors.blueGrey800;
  static const muted = PdfColors.grey700;
  static const line = PdfColors.grey400;
  static const headerFill = PdfColors.grey200;
  static const alert = PdfColors.red800;

  static const title = pw.TextStyle(fontSize: 22, color: accent);
  static const heading = pw.TextStyle(fontSize: 14);
  static const body = pw.TextStyle(fontSize: 11);
  static const small = pw.TextStyle(fontSize: 9, color: muted);
  static const total = pw.TextStyle(fontSize: 18, color: accent);
  static const cancelled = pw.TextStyle(fontSize: 16, color: alert);

  static const gap = 14.0;
  static const smallGap = 3.0;
  static const cellPadding = pw.EdgeInsets.symmetric(
    horizontal: 5,
    vertical: 4,
  );

  /// Largura das colunas: produto, quantidade, preço e subtotal.
  static const columnWidths = <int, pw.TableColumnWidth>{
    0: pw.FlexColumnWidth(),
    1: pw.FixedColumnWidth(80),
    2: pw.FixedColumnWidth(80),
    3: pw.FixedColumnWidth(85),
  };

  static const titleText = 'Pedido';
  static const columnTitles = ['Produto', 'Quantidade', 'Preço', 'Subtotal'];
  static const totalText = 'Total';
  static const paymentText = 'Forma de pagamento';
  static const notesText = 'Observação';
  static const cancelledText = 'PEDIDO CANCELADO';
  static const footerText = 'Este documento não é nota fiscal.';
}
