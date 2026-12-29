import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rebel_sales/features/clients/data/client_repository.dart';
import 'package:rebel_sales/features/clients/domain/client_input.dart';

import '../../support/test_app.dart';

ClientInput clientInput(String business) => ClientInput(
  ownerName: 'Maria',
  businessName: business,
  street: 'Rua A',
  number: '10',
  city: 'Bauru',
  phone: '14999990000',
);

void main() {
  testWidgets('cria a rota de hoje, inclui clientes e reordena; '
      'a Início mostra a rota de hoje', (tester) async {
    final db = await pumpApp(tester);
    final clients = ClientRepository(db);
    await clients.create(clientInput('Mercado Azul'));
    await clients.create(clientInput('Padaria Sol'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Rota de hoje'), findsNothing);
    await tapAndSettle(tester, find.byTooltip('Minha rota'));
    expect(find.textContaining('Sem rota na'), findsOneWidget);

    await tapAndSettle(tester, find.text('Criar rota'));
    await tester.enterText(find.byType(TextField), 'Bauru');
    await tapAndSettle(tester, find.text('Criar'));
    expect(find.text('Bauru'), findsOneWidget);
    expect(find.text('Nenhum cliente nesta rota ainda.'), findsOneWidget);

    for (final name in ['Mercado Azul', 'Padaria Sol']) {
      await tapAndSettle(tester, find.text('Incluir cliente'));
      await tapAndSettle(tester, find.text(name));
    }
    expect(find.text('0 de 2 clientes atendidos hoje'), findsOneWidget);
    // Cliente cadastrado pelo vendedor aguarda aprovação, sem bloquear.
    expect(find.text('Aguardando aprovação'), findsNWidgets(2));

    double top(String name) => tester.getTopLeft(find.text(name)).dy;
    expect(top('Mercado Azul'), lessThan(top('Padaria Sol')));
    await tapAndSettle(tester, find.byTooltip('Opções da parada').last);
    await tapAndSettle(tester, find.text('Subir'));
    expect(top('Padaria Sol'), lessThan(top('Mercado Azul')));

    expect(await db.select(db.routeStops).get(), hasLength(2));
    final entities = (await db.select(db.outbox).get()).map((o) => o.entity);
    expect(entities.where((e) => e == 'routes'), hasLength(1));
    expect(entities.where((e) => e == 'route_stops'), hasLength(2));

    await systemBack(tester);
    expect(find.text('Rota de hoje: Bauru'), findsOneWidget);
    expect(find.text('Próximo: Padaria Sol'), findsOneWidget);
  });
}
