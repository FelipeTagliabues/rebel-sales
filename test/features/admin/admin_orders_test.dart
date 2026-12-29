import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rebel_sales/features/admin/data/admin_gateway.dart';
import 'package:rebel_sales/features/admin/domain/admin_models.dart';

import '../../support/admin_fixtures.dart';
import '../../support/fake_admin_gateway.dart';
import '../../support/fake_auth.dart';
import '../../support/test_app.dart';

void main() {
  late FakeAdminGateway server;

  setUp(() => server = FakeAdminGateway()..seedSample());

  Future<void> openOrders(WidgetTester tester) async {
    await pumpApp(
      tester,
      signedInAs: admin,
      overrides: [adminGatewayProvider.overrideWithValue(server)],
    );
    await tapAndSettle(tester, find.text('Pedidos').last);
  }

  testWidgets('lista com resumo, marca cliente recusado e filtra por '
      'vendedor', (tester) async {
    await openOrders(tester);

    expect(find.text('2 pedidos · R\$ 42,00'), findsOneWidget);
    expect(find.text('#0001 · Padaria Sol'), findsOneWidget);
    expect(find.text('#0001 · Bar do Zé'), findsOneWidget);
    expect(find.text('Cliente recusado'), findsOneWidget);

    await tapAndSettle(tester, find.text('Todos os vendedores'));
    await tapAndSettle(tester, find.text('Vendedora Dois'));
    expect(find.text('#0001 · Padaria Sol'), findsNothing);
    expect(find.text('#0001 · Bar do Zé'), findsOneWidget);
    expect(find.text('1 pedido · R\$ 6,00'), findsOneWidget);
  });

  testWidgets('sem internet mostra o erro com "Tentar de novo"', (
    tester,
  ) async {
    server.offline = true;
    await openOrders(tester);
    expect(find.text('Não foi possível falar com o servidor'), findsOneWidget);

    server.offline = false;
    await tapAndSettle(tester, find.text('Tentar de novo'));
    expect(find.text('#0001 · Padaria Sol'), findsOneWidget);
  });

  testWidgets('troca o cliente recusado, edita itens e cancela', (
    tester,
  ) async {
    await openOrders(tester);
    await tapAndSettle(tester, find.text('#0001 · Padaria Sol'));
    expect(find.widgetWithText(AppBar, 'Pedido #0001'), findsOneWidget);
    expect(find.textContaining('foi recusado'), findsOneWidget);

    // Só clientes do mesmo vendedor, não recusados.
    await tapAndSettle(tester, find.text('Trocar cliente'));
    expect(find.text('Bar do Zé'), findsNothing);
    await tapAndSettle(tester, find.text('Mercado Azul'));
    AdminOrder order() => server.orderRows.firstWhere((o) => o.id == 'o1');
    expect(order().clientId, 'c1');
    expect(order().revision, 1);
    expect(find.textContaining('foi recusado'), findsNothing);
    await dismissSnackBars(tester);

    await tapAndSettle(tester, find.text('Editar itens'));
    await tapAndSettle(tester, find.byTooltip('Aumentar'));
    expect(find.text('Total R\$ 54,00'), findsOneWidget);
    await tapAndSettle(tester, find.text('Incluir produto'));
    await tapAndSettle(tester, find.text('Unidade R\$ 6,00'));
    expect(find.text('Total R\$ 60,00'), findsOneWidget);
    await tapAndSettle(tester, find.text('Salvar pedido'));

    expect(order().totalCents, 6000);
    expect(order().revision, 2);
    expect(
      server.itemRows.where((i) => i.orderId == 'o1' && i.deletedAt == null),
      hasLength(2),
    );
    expect(find.widgetWithText(AppBar, 'Pedido #0001'), findsOneWidget);
    expect(find.text('R\$ 60,00'), findsWidgets);

    await tester.ensureVisible(find.text('Cancelar pedido'));
    await tapAndSettle(tester, find.text('Cancelar pedido'));
    await tapAndSettle(tester, find.text('Cancelar pedido').last);
    expect(order().status, 'cancelled');
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 2000));
    await tester.pumpAndSettle();
    expect(find.text('Cancelado'), findsOneWidget);
    expect(find.text('Editar itens'), findsNothing);
    // Nada foi apagado.
    expect(server.orderRows, hasLength(2));
  });

  testWidgets('edição sem item ativo não salva', (tester) async {
    await openOrders(tester);
    await tapAndSettle(tester, find.text('#0001 · Bar do Zé'));
    await tapAndSettle(tester, find.text('Editar itens'));
    await tapAndSettle(tester, find.byTooltip('Tirar Suco 1 L'));

    expect(find.textContaining('pelo menos um item'), findsOneWidget);
    final save = tester.widget<FilledButton>(
      find.ancestor(
        of: find.text('Salvar pedido'),
        matching: find.byWidgetPredicate((w) => w is FilledButton),
      ),
    );
    expect(save.onPressed, isNull);
  });
}
