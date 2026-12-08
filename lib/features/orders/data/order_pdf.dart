import 'package:flutter/services.dart';
import 'package:pdf/widgets.dart' as pw;

import '../domain/order_receipt.dart';
import 'order_pdf_style.dart';

typedef _Style = OrderPdfStyle;

/// Monta o PDF no aparelho, sem internet.
Future<Uint8List> buildOrderPdf(OrderReceipt receipt) async {
  final theme = pw.ThemeData.withFont(
    base: pw.Font.ttf(await rootBundle.load(_Style.regularFont)),
    bold: pw.Font.ttf(await rootBundle.load(_Style.boldFont)),
  );
  final document = pw.Document(
    theme: theme,
    title: '${_Style.titleText} ${receipt.number}',
  );
  document.addPage(
    pw.MultiPage(
      pageFormat: _Style.pageFormat,
      margin: _Style.margin,
      footer: _footer,
      build: (context) => [
        _header(receipt),
        pw.SizedBox(height: _Style.gap),
        _client(receipt),
        pw.SizedBox(height: _Style.gap),
        _items(receipt),
        pw.SizedBox(height: _Style.gap),
        _total(receipt),
        ..._optional(_Style.paymentText, receipt.paymentMethod),
        ..._optional(_Style.notesText, receipt.notes),
      ],
    ),
  );
  return document.save();
}

pw.Widget _header(OrderReceipt receipt) => pw.Column(
  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
  children: [
    pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      crossAxisAlignment: pw.CrossAxisAlignment.end,
      children: [
        pw.Text(
          '${_Style.titleText} ${receipt.number}',
          style: _bold(_Style.title),
        ),
        pw.Text(receipt.date, style: _Style.body),
      ],
    ),
    if (receipt.isCancelled)
      pw.Text(_Style.cancelledText, style: _bold(_Style.cancelled)),
    pw.Divider(color: _Style.line),
  ],
);

pw.Widget _client(OrderReceipt receipt) => pw.Column(
  crossAxisAlignment: pw.CrossAxisAlignment.start,
  children: [
    pw.Text(receipt.businessName, style: _bold(_Style.heading)),
    for (final line in receipt.clientLines) ...[
      pw.SizedBox(height: _Style.smallGap),
      pw.Text(line, style: _Style.body),
    ],
  ],
);

pw.Widget _items(OrderReceipt receipt) {
  pw.Widget cell(String text, {int column = 0, pw.TextStyle? style}) {
    return pw.Padding(
      padding: _Style.cellPadding,
      child: pw.Text(
        text,
        style: style ?? _Style.body,
        textAlign: column == 0 ? pw.TextAlign.left : pw.TextAlign.right,
      ),
    );
  }

  return pw.Table(
    columnWidths: _Style.columnWidths,
    border: const pw.TableBorder(
      horizontalInside: pw.BorderSide(color: _Style.line, width: 0.5),
      bottom: pw.BorderSide(color: _Style.line, width: 0.5),
    ),
    children: [
      pw.TableRow(
        // Repete o cabeçalho quando a lista passa de uma página.
        repeat: true,
        decoration: const pw.BoxDecoration(color: _Style.headerFill),
        children: [
          for (final (column, text) in _Style.columnTitles.indexed)
            cell(text, column: column, style: _bold(_Style.body)),
        ],
      ),
      for (final item in receipt.items)
        pw.TableRow(
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                cell(item.name),
                pw.Padding(
                  padding: _Style.cellPadding.copyWith(top: 0),
                  child: pw.Text(item.detail, style: _Style.small),
                ),
              ],
            ),
            cell(item.quantity, column: 1),
            cell(item.price, column: 2),
            cell(item.total, column: 3),
          ],
        ),
    ],
  );
}

pw.Widget _total(OrderReceipt receipt) => pw.Row(
  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
  children: [
    pw.Text(_Style.totalText, style: _bold(_Style.total)),
    pw.Text(receipt.total, style: _bold(_Style.total)),
  ],
);

List<pw.Widget> _optional(String label, String? value) => [
  if (value != null) ...[
    pw.SizedBox(height: _Style.gap),
    pw.Text(label, style: _bold(_Style.body)),
    pw.SizedBox(height: _Style.smallGap),
    pw.Paragraph(text: value, style: _Style.body, margin: pw.EdgeInsets.zero),
  ],
];

pw.Widget _footer(pw.Context context) => pw.Padding(
  padding: const pw.EdgeInsets.only(top: _Style.gap),
  child: pw.Row(
    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
    children: [
      pw.Text(_Style.footerText, style: _Style.small),
      if (context.pagesCount > 1)
        pw.Text(
          'Página ${context.pageNumber} de ${context.pagesCount}',
          style: _Style.small,
        ),
    ],
  ),
);

pw.TextStyle _bold(pw.TextStyle style) =>
    style.copyWith(fontWeight: pw.FontWeight.bold);
