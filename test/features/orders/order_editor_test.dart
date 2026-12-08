import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rebel_sales/core/database/app_database.dart';
import 'package:rebel_sales/features/catalog/ui/product_card.dart';

import '../../support/order_flow.dart';
import '../../support/test_app.dart';
import '../clients/clients_screen_test.dart' show fillClient, tapSave;

void main() {
  testWidgets('pedido de 5 itens com cliente novo', (tester) async {
    final db = await pumpApp(tester);
    await tapAndSettle(tester, find.text('Novo pedido'));
    await tapAndSettle(tester, find.text('Novo cliente'));
    await fillClient(tester);
    await tapSave(tester);

    await addItem(tester, 'Água mineral 500 ml', quantity: '2');
    await addItem(tester, 'Arroz branco 5 kg', price: '160');
    await addItem(tester, 'Feijão carioca 1 kg');
    await addItem(tester, 'Detergente líquido 500 ml');
    await addItem(tester, 'Amaciante 2 L');
    expect(find.text('5 itens'), findsOneWidget);

    await tapAndSettle(tester, find.text('Revisar'));
    await tester.scrollUntilVisible(
      find.text('Forma de pagamento (opcional)'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Forma de pagamento (opcional)'),
      'Pix',
    );
    await tapAndSettle(tester, find.text('Confirmar pedido'));

    final order = await db.select(db.orders).getSingle();
    expect(order.paymentMethod, 'Pix');
    expect(
      order.totalCents,
      149 * 12 * 2 + 16000 + 829 * 12 + 259 * 24 + 1190 * 6,
    );
    expect(await db.select(db.orderItems).get(), hasLength(5));
  });

  testWidgets('venda por unidade usa o preço unitário', (tester) async {
    final db = await pumpApp(tester);
    await addClient(db);
    await tapAndSettle(tester, find.text('Novo pedido'));
    await tapAndSettle(tester, find.text('Mercado Central'));

    await tapAndSettle(
      tester,
      find.widgetWithText(ProductCard, 'Água mineral 500 ml'),
    );
    await tapAndSettle(tester, find.text('Unidade'));
    await tapAndSettle(tester, find.byTooltip('Aumentar'));
    await tapAndSettle(tester, find.text('Incluir · R\$ 2,98'));
    await tapAndSettle(tester, find.text('Revisar'));
    await tapAndSettle(tester, find.text('Confirmar pedido'));

    final item = await db.select(db.orderItems).getSingle();
    expect(item.saleUnit, SaleUnit.unit);
    expect(item.quantity, 2);
    expect(item.priceCents, 149);
  });

  testWidgets('voltar percorre os passos e sai guardando o rascunho', (
    tester,
  ) async {
    final db = await pumpApp(tester);
    await addClient(db);
    await tapAndSettle(tester, find.text('Novo pedido'));
    await tapAndSettle(tester, find.text('Mercado Central'));
    await addItem(tester, 'Amaciante 2 L');
    await tapAndSettle(tester, find.text('Revisar'));

    await systemBack(tester); // revisão → itens
    expect(find.text('Revisar'), findsOneWidget);
    await systemBack(tester); // itens → cliente
    expect(find.text('Escolha o cliente'), findsOneWidget);
    await systemBack(tester); // sair

    expect(find.widgetWithText(AppBar, 'Rebel Sales'), findsOneWidget);
    expect(find.text('Continuar rascunho: Mercado Central'), findsOneWidget);
    expect(await db.select(db.orders).get(), isEmpty);
    expect(await db.select(db.outbox).get(), hasLength(1)); // só o cliente
  });

  testWidgets('o rascunho é retomado e some ao confirmar', (tester) async {
    final db = await pumpApp(tester);
    await addClient(db);
    await tapAndSettle(tester, find.text('Novo pedido'));
    await tapAndSettle(tester, find.text('Mercado Central'));
    await addItem(tester, 'Amaciante 2 L', quantity: '3', price: '70');
    await tapAndSettle(tester, find.text('Revisar'));
    await tester.scrollUntilVisible(
      find.text('Observação (opcional)'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Observação (opcional)'),
      'Entregar cedo',
    );
    await tester.pumpAndSettle();

    // Como se o app tivesse sido fechado no meio.
    await restartApp(tester, db);
    await tapAndSettle(tester, find.text('Novo pedido'));

    expect(find.textContaining('3 fardos × R\$ 70,00'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Entregar cedo'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Entregar cedo'), findsOneWidget);
    await tapAndSettle(tester, find.text('Confirmar pedido'));

    final order = await db.select(db.orders).getSingle();
    expect(order.number, 1);
    expect(order.notes, 'Entregar cedo');
    expect(await db.select(db.orderDrafts).get(), isEmpty);
  });

  testWidgets('descartar de propósito apaga o rascunho', (tester) async {
    final db = await pumpApp(tester);
    await addClient(db);
    await tapAndSettle(tester, find.text('Novo pedido'));
    await tapAndSettle(tester, find.text('Mercado Central'));
    expect(find.byTooltip('Descartar pedido'), findsNothing);
    await addItem(tester, 'Amaciante 2 L');

    await tapAndSettle(tester, find.byTooltip('Descartar pedido'));
    await tapAndSettle(tester, find.text('Voltar'));
    expect(await db.select(db.orderDrafts).get(), hasLength(1));

    await tapAndSettle(tester, find.byTooltip('Descartar pedido'));
    await tapAndSettle(tester, find.text('Descartar'));

    expect(find.widgetWithText(AppBar, 'Rebel Sales'), findsOneWidget);
    expect(find.textContaining('Continuar rascunho'), findsNothing);
    expect(await db.select(db.orderDrafts).get(), isEmpty);
  });
}
