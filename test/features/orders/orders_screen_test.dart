import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rebel_sales/core/database/app_database.dart';

import '../../support/order_flow.dart';
import '../../support/test_app.dart';

/// Cria um pedido pela tela e termina no detalhe dele.
Future<AppDatabase> createOrder(WidgetTester tester) async {
  final db = await pumpApp(tester);
  await addClient(db);
  await tapAndSettle(tester, find.text('Novo pedido'));
  await tapAndSettle(tester, find.text('Mercado Central'));
  await addItem(tester, 'Amaciante 2 L'); // R$ 71,40 o fardo
  await tapAndSettle(tester, find.text('Revisar'));
  await tapAndSettle(tester, find.text('Confirmar pedido'));
  // Espera o aviso "gravado" sumir: ele flutua sobre o fim da tela.
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
  return db;
}

Future<void> scrollTo(WidgetTester tester, String text) async {
  await tester.scrollUntilVisible(
    find.text(text),
    200,
    scrollable: find.byType(Scrollable).last,
  );
  // Já construído, mas pode estar abaixo da área visível.
  await tester.ensureVisible(find.text(text));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('confirmar abre o detalhe; voltar leva à lista', (tester) async {
    await createOrder(tester);

    expect(find.widgetWithText(AppBar, 'Pedido #0001'), findsOneWidget);
    expect(find.text('Pendente de envio'), findsOneWidget);

    await systemBack(tester);
    expect(find.widgetWithText(AppBar, 'Pedidos'), findsOneWidget);
    expect(find.text('Mercado Central'), findsOneWidget);
    expect(find.text('R\$ 71,40'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'padaria');
    await tester.pumpAndSettle();
    expect(find.text('Nenhum pedido encontrado.'), findsOneWidget);

    await systemBack(tester);
    expect(find.widgetWithText(AppBar, 'Rebel Sales'), findsOneWidget);
  });

  testWidgets('edita quantidade e preço antes do envio', (tester) async {
    final db = await createOrder(tester);

    await scrollTo(tester, 'Editar pedido');
    await tapAndSettle(tester, find.text('Editar pedido'));
    await tapAndSettle(tester, find.text('Amaciante 2 L'));
    await tester.enterText(find.byKey(const Key('quantity')), '3');
    await tester.enterText(find.byKey(const Key('price')), '70');
    await tester.pumpAndSettle();
    await tapAndSettle(tester, find.text('Atualizar · R\$ 210,00'));
    await tapAndSettle(tester, find.text('Salvar alterações'));

    expect(find.widgetWithText(AppBar, 'Pedido #0001'), findsOneWidget);
    final order = await db.select(db.orders).getSingle();
    expect(order.totalCents, 21000);
    final item = await db.select(db.orderItems).getSingle();
    expect(item.quantity, 3);
    expect(item.listPriceCents, 7140);
  });

  testWidgets('voltar sem mudar nada sai da edição sem perguntar', (
    tester,
  ) async {
    await createOrder(tester);
    await scrollTo(tester, 'Editar pedido');
    await tapAndSettle(tester, find.text('Editar pedido'));

    await systemBack(tester);

    expect(find.widgetWithText(AppBar, 'Pedido #0001'), findsOneWidget);
  });

  testWidgets('cancelar pede confirmação e tira as ações', (tester) async {
    final db = await createOrder(tester);

    await scrollTo(tester, 'Cancelar pedido');
    await tapAndSettle(tester, find.text('Cancelar pedido'));
    await tapAndSettle(tester, find.text('Sim, cancelar'));

    expect(find.text('Editar pedido'), findsNothing);
    expect(find.text('Cancelar pedido'), findsNothing);
    final order = await db.select(db.orders).getSingle();
    expect(order.status, OrderStatus.cancelled);
    await tester.drag(find.byType(ListView).last, const Offset(0, 800));
    await tester.pumpAndSettle();
    expect(find.text('Cancelado'), findsOneWidget);
    expect(find.text('Pendente de envio'), findsOneWidget);
  });

  testWidgets('pedido enviado não mostra editar nem cancelar', (tester) async {
    final db = await createOrder(tester);

    // O envio, no M3, remove as linhas da fila.
    await db.delete(db.outbox).go();
    await tester.pumpAndSettle();

    expect(find.text('Enviado'), findsOneWidget);
    expect(find.text('Editar pedido'), findsNothing);
  });
}
