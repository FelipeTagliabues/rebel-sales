import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rebel_sales/features/admin/data/admin_gateway.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FunctionException;

import '../../support/admin_fixtures.dart';
import '../../support/fake_admin_gateway.dart';
import '../../support/fake_auth.dart';
import '../../support/test_app.dart';

void main() {
  late FakeAdminGateway server;

  setUp(() => server = FakeAdminGateway()..seedSample());

  Future<void> openTeam(WidgetTester tester) async {
    await pumpApp(
      tester,
      signedInAs: admin,
      overrides: [adminGatewayProvider.overrideWithValue(server)],
    );
    await tapAndSettle(tester, find.text('Mais'));
    await tapAndSettle(tester, find.text('Equipe'));
  }

  Finder field(String label) => find.widgetWithText(TextField, label);

  Future<void> fillNewSeller(WidgetTester tester) async {
    await tapAndSettle(tester, find.text('Novo vendedor'));
    await tester.enterText(field('Nome'), 'Carla Nunes');
    await tester.enterText(
      field('E-mail (para entrar no app)'),
      'Carla@Ex.com ',
    );
    await tester.enterText(field('Senha inicial'), 'senha-forte-1');
    await tapAndSettle(tester, find.text('Criar vendedor'));
  }

  testWidgets('lista a equipe e cria vendedor pela função do servidor', (
    tester,
  ) async {
    await openTeam(tester);
    expect(find.text('Vendedor Um'), findsOneWidget);
    expect(find.text('Administradora'), findsWidgets);

    await tapAndSettle(tester, find.text('Novo vendedor'));
    await tapAndSettle(tester, find.text('Criar vendedor'));
    expect(find.text('De 8 a 72 caracteres'), findsOneWidget);
    await tapAndSettle(tester, find.text('Voltar'));

    await fillNewSeller(tester);
    expect(server.calls, contains('createSeller:carla@ex.com'));
    expect(find.text('Carla Nunes'), findsOneWidget);
  });

  testWidgets('função não publicada: explica o plano B', (tester) async {
    server.failNext = const FunctionException(status: 404);
    await openTeam(tester);
    // failNext foi consumido pela leitura; arma de novo para a criação.
    server.failNext = const FunctionException(status: 404);
    await fillNewSeller(tester);
    expect(find.textContaining('plano B'), findsOneWidget);
  });

  testWidgets('desativa com confirmação e salva metas', (tester) async {
    await openTeam(tester);
    await tapAndSettle(tester, find.text('Vendedor Um'));
    expect(find.widgetWithText(AppBar, 'Vendedor'), findsOneWidget);

    await tapAndSettle(tester, find.byType(Switch));
    expect(find.textContaining('Nada é apagado'), findsOneWidget);
    await tapAndSettle(tester, find.text('Desativar'));
    expect(
      server.members.firstWhere((m) => m.id == 'seller-1').active,
      isFalse,
    );

    await dismissSnackBars(tester);
    await tester.enterText(field('Clientes atendidos por dia'), '8');
    await tester.enterText(field('Vendas por semana'), '5.000,00');
    await tester.ensureVisible(find.text('Salvar metas'));
    await tester.pumpAndSettle();
    await tapAndSettle(tester, find.text('Salvar metas'));
    final goal = server.goalRows.single;
    expect(goal.sellerId, 'seller-1');
    expect(goal.dailyClients, 8);
    expect(goal.weeklySalesCents, 500000);
    expect(goal.weeklyClients, isNull);
  });
}
