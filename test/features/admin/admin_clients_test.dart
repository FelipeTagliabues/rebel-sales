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

  setUp(() {
    server = FakeAdminGateway()..seedSample();
    server.clientRows.add(
      adminClient('c4', 'Mercado Azul Filial', status: ClientStatus.pending),
    );
  });

  AdminClient client(String id) =>
      server.clientRows.firstWhere((c) => c.id == id);

  Future<void> openClients(WidgetTester tester) async {
    await pumpApp(
      tester,
      signedInAs: admin,
      overrides: [adminGatewayProvider.overrideWithValue(server)],
    );
    await tapAndSettle(tester, find.text('Clientes').last);
  }

  testWidgets('abre nos pendentes e aprova', (tester) async {
    await openClients(tester);
    expect(find.text('Aguardando (1)'), findsOneWidget);
    expect(find.text('Mercado Azul Filial'), findsOneWidget);
    expect(find.text('Padaria Sol'), findsNothing);

    await tapAndSettle(tester, find.text('Mercado Azul Filial'));
    // Sugere o possível duplicado do mesmo vendedor.
    expect(find.text('Pode ser o mesmo cliente'), findsOneWidget);
    await tapAndSettle(tester, find.text('Aprovar'));
    expect(client('c4').status, ClientStatus.approved);
    expect(find.text('Aprovar'), findsNothing);
  });

  testWidgets('recusa sem apagar pedidos', (tester) async {
    await openClients(tester);
    await tester.ensureVisible(find.text('Todos'));
    await tester.pumpAndSettle();
    await tapAndSettle(tester, find.text('Todos'));
    await tapAndSettle(tester, find.text('Mercado Azul'));
    await tapAndSettle(tester, find.text('Recusar'));
    expect(find.textContaining('não são apagados'), findsOneWidget);
    await tapAndSettle(tester, find.text('Recusar').last);

    expect(client('c1').status, ClientStatus.rejected);
    expect(server.clientRows, hasLength(4));
  });

  testWidgets('mescla o pendente no cliente certo: pedidos vão junto', (
    tester,
  ) async {
    server.orderRows.add(
      AdminOrder(
        id: 'o9',
        sellerId: 'seller-1',
        clientId: 'c4',
        number: 9,
        status: 'confirmed',
        totalCents: 100,
        orderedAt: DateTime.now().toUtc(),
      ),
    );
    await openClients(tester);
    await tapAndSettle(tester, find.text('Mercado Azul Filial'));
    await tapAndSettle(tester, find.text('Mesclar com outro'));
    // Só clientes do mesmo vendedor que podem receber.
    expect(find.text('Bar do Zé'), findsNothing);
    expect(find.text('Padaria Sol'), findsNothing); // recusado
    await tapAndSettle(tester, find.text('Mercado Azul').last);
    await tapAndSettle(tester, find.text('Mesclar'));

    expect(client('c4').status, ClientStatus.merged);
    expect(client('c4').mergedInto, 'c1');
    expect(server.orderRows.firstWhere((o) => o.id == 'o9').clientId, 'c1');
    // Abre o cliente que ficou.
    expect(find.text('Mercado Azul'), findsWidgets);
    expect(find.text('Mesclar com outro'), findsOneWidget);
  });

  testWidgets('cadastra cliente aprovado com protocolo do servidor', (
    tester,
  ) async {
    await openClients(tester);
    await tapAndSettle(tester, find.text('Novo cliente'));
    await tester.ensureVisible(find.text('Salvar cliente'));
    await tester.pumpAndSettle();
    await tapAndSettle(tester, find.text('Salvar cliente'));
    expect(find.text('Escolha o vendedor'), findsOneWidget);
    expect(server.calls.where((c) => c.startsWith('createClient')), isEmpty);

    // Depois de salvar, a tela rolou até o fim: volta ao vendedor.
    await tester.ensureVisible(find.byKey(const ValueKey('seller')));
    await tester.pumpAndSettle();
    await tapAndSettle(tester, find.byKey(const ValueKey('seller')));
    await tapAndSettle(tester, find.text('Vendedora Dois').last);
    final values = {
      'Nome do estabelecimento': 'Empório Novo',
      'Nome completo do titular': 'Ana Lima',
      'Telefone': '14988887777',
      'Rua': 'Rua B',
      'Número': '20',
      'Cidade': 'Agudos',
    };
    for (final MapEntry(:key, :value) in values.entries) {
      await tester.enterText(find.widgetWithText(TextFormField, key), value);
    }
    await tester.ensureVisible(find.text('Salvar cliente'));
    await tester.pumpAndSettle();
    await tapAndSettle(tester, find.text('Salvar cliente'));

    final created = server.clientRows.last;
    expect(created.businessName, 'Empório Novo');
    expect(created.sellerId, 'seller-2');
    expect(created.protocol, 'A-0001');
    expect(created.status, ClientStatus.approved);
    expect(find.textContaining('A-0001'), findsOneWidget);
  });
}
