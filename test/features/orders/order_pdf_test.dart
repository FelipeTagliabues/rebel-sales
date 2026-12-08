import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:rebel_sales/core/database/app_database.dart';
import 'package:rebel_sales/features/catalog/data/seed_catalog.dart';
import 'package:rebel_sales/features/clients/data/client_repository.dart';
import 'package:rebel_sales/features/orders/data/order_pdf.dart';
import 'package:rebel_sales/features/orders/data/order_repository.dart';
import 'package:rebel_sales/features/orders/data/share_file.dart';
import 'package:rebel_sales/features/orders/domain/order_draft.dart';
import 'package:rebel_sales/features/orders/domain/order_receipt.dart';

import '../../support/order_flow.dart';
import '../../support/test_app.dart';
import 'order_repository_test.dart' show clientInput;

int pageCount(Uint8List pdf) =>
    RegExp(r'/Type\s*/Page(?![s\w])').allMatches(latin1.decode(pdf)).length;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late OrderRepository repository;
  late Client client;
  late Product water; // 149 centavos, fardo com 12

  setUp(() async {
    db = memoryDatabase();
    repository = OrderRepository(db);
    await seedCatalog(db);
    client = await ClientRepository(db).create(clientInput);
    water = (await db.select(db.products).get()).firstWhere(
      (p) => p.code == '010001',
    );
  });
  tearDown(() => db.close());

  Future<OrderReceipt> receipt(
    List<OrderLine> lines, {
    String paymentMethod = '',
    String notes = '',
  }) async {
    final order = await repository.create(
      OrderDraft(
        clientId: client.id,
        lines: lines,
        paymentMethod: paymentMethod,
        notes: notes,
      ),
    );
    return OrderReceipt(order, client, await repository.items(order.id));
  }

  test('leva cliente, itens, preços, total, número e data', () async {
    final result = await receipt([
      OrderLine.fromProduct(water, quantity: 2),
      OrderLine.fromProduct(
        water,
        saleUnit: SaleUnit.unit,
        quantity: 3,
      ).copyWith(priceCents: 140),
    ], paymentMethod: 'Pix');

    expect(result.number, '#0001');
    expect(result.date, matches(r'^\d{2}/\d{2}/\d{4} \d{2}:\d{2}$'));
    expect(result.businessName, 'Mercado Central');
    expect(result.clientLines, [
      'Responsável: Maria da Silva',
      'Rua A, 10, Campinas',
      'Telefone: 19999990000',
      'Cliente C-0001',
    ]);
    final [pack, unit] = result.items;
    expect(pack.detail, 'Cód. 010001 · fardo com 12');
    expect(pack.quantity, '2 fardos');
    expect(pack.price, 'R\$ 17,88');
    expect(pack.total, 'R\$ 35,76');
    expect(unit.detail, 'Cód. 010001');
    expect(unit.quantity, '3 unidades');
    expect(unit.price, 'R\$ 1,40');
    expect(result.total, 'R\$ 39,96');
    expect(result.paymentMethod, 'Pix');
    expect(result.notes, isNull);
    expect(result.isCancelled, isFalse);
    expect(result.fileName, 'pedido-0001-mercado-central.pdf');
  });

  test('pedido cancelado é marcado no PDF', () async {
    final order = await repository.create(
      OrderDraft(clientId: client.id, lines: [OrderLine.fromProduct(water)]),
    );
    final cancelled = await repository.cancel(order.id);

    final result = OrderReceipt(
      cancelled,
      client,
      await repository.items(order.id),
    );

    expect(result.isCancelled, isTrue);
  });

  test('gera o PDF, mesmo com sinais que o teclado produz', () async {
    final pdf = await buildOrderPdf(
      await receipt([
        OrderLine.fromProduct(water),
      ], notes: 'Entregar “cedo” — nos fundos… 👍'),
    );

    expect(latin1.decode(pdf.sublist(0, 5)), '%PDF-');
    expect(pageCount(pdf), 1);
  });

  test('pedido grande passa para outras páginas', () async {
    final pdf = await buildOrderPdf(
      await receipt(
        List.generate(60, (_) => OrderLine.fromProduct(water)),
        notes: List.filled(300, 'observação longa').join(' '),
      ),
    );

    expect(pageCount(pdf), greaterThan(1));
  });

  testWidgets('o detalhe do pedido compartilha o PDF', (tester) async {
    final shared = <String, Uint8List>{};
    final app = await pumpApp(
      tester,
      overrides: [
        sharePdfProvider.overrideWithValue(
          (bytes, fileName) async => shared[fileName] = bytes,
        ),
      ],
    );
    await addClient(app);
    await tapAndSettle(tester, find.text('Novo pedido'));
    await tapAndSettle(tester, find.text('Mercado Central'));
    await addItem(tester, 'Amaciante 2 L');
    await tapAndSettle(tester, find.text('Revisar'));
    await tapAndSettle(tester, find.text('Confirmar pedido'));

    final button = find.text('Enviar PDF por WhatsApp');
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    // A geração do PDF precisa de tempo real, fora do relógio do teste.
    await tester.runAsync(() async {
      await tester.tap(button);
      for (var i = 0; i < 200 && shared.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 25));
        await tester.pump();
      }
    });
    await tester.pumpAndSettle();

    expect(shared.keys.single, 'pedido-0001-mercado-central.pdf');
    expect(latin1.decode(shared.values.single.sublist(0, 5)), '%PDF-');
  });
}
