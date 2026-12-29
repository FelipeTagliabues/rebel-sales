import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rebel_sales/features/admin/data/admin_gateway.dart';
import 'package:rebel_sales/features/admin/domain/admin_models.dart';

import '../../support/admin_fixtures.dart';
import '../../support/fake_admin_gateway.dart';
import '../../support/fake_auth.dart';
import '../../support/test_app.dart';

void main() {
  Future<void> openDashboard(
    WidgetTester tester,
    FakeAdminGateway server, {
    bool wide = false,
  }) async {
    await pumpApp(
      tester,
      signedInAs: admin,
      overrides: [adminGatewayProvider.overrideWithValue(server)],
    );
    if (wide) {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      await tester.pumpAndSettle();
    }
  }

  testWidgets('sem vendedor: aponta para Equipe', (tester) async {
    final server = FakeAdminGateway()
      ..members.add(
        const TeamMember(id: 'admin-1', name: 'Administradora', role: 'admin'),
      );
    await openDashboard(tester, server);
    expect(find.text('Nenhum vendedor ainda'), findsOneWidget);
  });

  testWidgets('sem pedidos: zeros reais e aviso nos gráficos', (tester) async {
    final server = FakeAdminGateway()..seedSample();
    server.orderRows.clear();
    await openDashboard(tester, server);
    expect(find.text('Clientes atendidos hoje'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Ainda não há pedidos'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Ainda não há pedidos'), findsOneWidget);
  });

  for (final wide in [false, true]) {
    testWidgets('com pedidos e meta (${wide ? 'computador' : 'celular'})', (
      tester,
    ) async {
      final server = FakeAdminGateway()..seedSample();
      server.goalRows.add(
        const SellerGoal(id: 'g', sellerId: 'seller-1', dailyClients: 2),
      );
      await openDashboard(tester, server, wide: wide);

      // Equipe: 2 clientes atendidos hoje (um de cada vendedor), meta 2.
      expect(find.text('Meta batida'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.textContaining('Hoje: 1 de 2 clientes (50%)'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.textContaining('Hoje: 1 de 2 clientes (50%)'),
        findsOneWidget,
      );

      await tapAndSettle(tester, find.text('Vendedor Um').first);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 3000));
      await tester.pumpAndSettle();
      expect(find.text('Hoje, Vendedor Um', findRichText: false), findsNothing);
      expect(find.textContaining('Hoje, Vendedor Um'), findsOneWidget);
      expect(find.text('50% · meta 2'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Vendas'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      // Tira o botão de baixo da barra de navegação.
      await Scrollable.ensureVisible(
        tester.element(find.text('Vendas')),
        alignment: 0.3,
      );
      await tester.pumpAndSettle();
      await tapAndSettle(tester, find.text('Vendas'));
      expect(find.text('Vendas por dia (30 dias)'), findsOneWidget);
    });
  }
}
