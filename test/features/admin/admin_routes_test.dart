import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rebel_sales/features/admin/data/admin_gateway.dart';
import 'package:rebel_sales/features/routes/domain/route_models.dart';

import '../../support/admin_fixtures.dart';
import '../../support/fake_admin_gateway.dart';
import '../../support/fake_auth.dart';
import '../../support/test_app.dart';

void main() {
  late FakeAdminGateway server;

  setUp(() => server = FakeAdminGateway()..seedSample());

  Future<void> openRoutes(WidgetTester tester) async {
    await pumpApp(
      tester,
      signedInAs: admin,
      overrides: [adminGatewayProvider.overrideWithValue(server)],
    );
    await tapAndSettle(tester, find.text('Rotas').last);
  }

  List<RouteStop> activeStops() => orderedStops(server.stopRows);

  testWidgets('monta a rota do dia do vendedor, reordena e tira', (
    tester,
  ) async {
    server.clientRows.add(adminClient('c5', 'Empório Leste'));
    await openRoutes(tester);
    expect(find.text('Vendedor Um'), findsOneWidget);
    expect(find.textContaining('Sem rota na'), findsOneWidget);

    await tapAndSettle(tester, find.text('Criar rota'));
    await tester.enterText(find.byType(TextField), 'Pederneiras');
    await tapAndSettle(tester, find.text('Criar'));
    final route = server.routeRows.single;
    expect(route.sellerId, 'seller-1');
    expect(route.weekday, DateTime.now().weekday);
    expect(find.text('Pederneiras'), findsOneWidget);

    for (final name in ['Mercado Azul', 'Empório Leste']) {
      await dismissSnackBars(tester);
      await tapAndSettle(tester, find.text('Incluir cliente'));
      // Recusado (Padaria Sol) e cliente de outro vendedor não aparecem.
      expect(find.text('Padaria Sol'), findsNothing);
      expect(find.text('Bar do Zé'), findsNothing);
      await tapAndSettle(tester, find.text(name).last);
    }
    expect(activeStops().map((s) => s.clientId), ['c1', 'c5']);

    await dismissSnackBars(tester);
    await tapAndSettle(tester, find.byTooltip('Opções da parada 2'));
    await tapAndSettle(tester, find.text('Subir'));
    expect(activeStops().map((s) => s.clientId), ['c5', 'c1']);

    await tapAndSettle(tester, find.byTooltip('Opções da parada 1'));
    await tapAndSettle(tester, find.text('Tirar da rota'));
    expect(activeStops().map((s) => s.clientId), ['c1']);
    // Exclusão lógica: a parada continua no servidor.
    expect(server.stopRows, hasLength(2));
  });

  testWidgets('histórico mostra quem mudou e o quê', (tester) async {
    server.routeRows.add(
      const SalesRoute(
        id: 'r1',
        sellerId: 'seller-1',
        weekday: 1,
        name: 'Bauru',
      ),
    );
    server.changeRows.add(
      RouteChange(
        id: 'h1',
        routeId: 'r1',
        action: 'client_moved',
        changedAt: DateTime.utc(2026, 12, 20, 13),
        actorId: 'seller-1',
        clientId: 'c1',
        fromPosition: 3,
        toPosition: 1,
      ),
    );
    await openRoutes(tester);
    await tapAndSettle(tester, find.text('Histórico'));

    expect(
      find.text('Moveu Mercado Azul da posição 3 para a 1'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Segunda · Bauru · por Vendedor Um'),
      findsOneWidget,
    );
  });
}
