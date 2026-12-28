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

  Future<void> openCatalog(WidgetTester tester) async {
    await pumpApp(
      tester,
      signedInAs: admin,
      overrides: [adminGatewayProvider.overrideWithValue(server)],
    );
    await tapAndSettle(tester, find.text('Mais'));
    await tapAndSettle(tester, find.text('Catálogo'));
  }

  Finder field(String label) => find.widgetWithText(TextField, label);

  testWidgets('cadastra produto com o fardo calculado e desativa outro', (
    tester,
  ) async {
    await openCatalog(tester);
    expect(find.text('Bebidas (2)'), findsOneWidget);
    expect(find.text('R\$ 18,00 fardo'), findsOneWidget);

    await tapAndSettle(tester, find.text('Novo produto'));
    await tester.enterText(field('Código'), '0p1');
    await tester.enterText(field('Nome'), 'Chá gelado');
    await tester.enterText(field('Unidades por fardo'), '6');
    await tester.enterText(field('Preço da unidade'), '3,50');
    await tester.pumpAndSettle();
    expect(find.text('Fardo: R\$ 21,00'), findsOneWidget);
    await tapAndSettle(tester, find.text('Salvar'));
    // Código repetido não passa.
    expect(find.text('Já existe um produto com esse código'), findsOneWidget);
    await tester.enterText(field('Código'), '0p3');
    await tapAndSettle(tester, find.text('Salvar'));

    final tea = server.productRows.last;
    expect(tea.name, 'Chá gelado');
    expect(tea.unitsPerPack, 6);
    expect(tea.unitPriceCents, 350);
    expect(tea.categoryId, 'cat-1');
    expect(find.text('Chá gelado'), findsOneWidget);

    await dismissSnackBars(tester);
    await tapAndSettle(tester, find.text('Suco 1 L'));
    await tester.ensureVisible(find.text('Ativo'));
    await tapAndSettle(tester, find.text('Ativo'));
    await tapAndSettle(tester, find.text('Salvar'));
    expect(server.productRows.firstWhere((p) => p.id == 'p2').active, isFalse);
    expect(find.text('Suco 1 L'), findsNothing);
    await tapAndSettle(tester, find.text('Mostrar produtos inativos'));
    expect(find.text('Suco 1 L'), findsOneWidget);
    expect(find.text('Inativo'), findsOneWidget);
  });

  testWidgets('categoria com produtos não sai; vazia sai sem apagar', (
    tester,
  ) async {
    server.categoryRows.add(
      const AdminCategory(id: 'cat-2', name: 'Limpeza', sortOrder: 20),
    );
    await openCatalog(tester);

    await tapAndSettle(tester, find.byTooltip('Opções da categoria Bebidas'));
    await tapAndSettle(tester, find.text('Excluir categoria'));
    expect(find.textContaining('Mude-os de categoria'), findsOneWidget);
    expect(server.calls, isEmpty);
    await dismissSnackBars(tester);

    // O botão "Novo produto" flutua sobre o fim da tela: rola antes.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
    await tester.pumpAndSettle();
    await tapAndSettle(tester, find.byTooltip('Opções da categoria Limpeza'));
    await tapAndSettle(tester, find.text('Excluir categoria'));
    await tapAndSettle(tester, find.text('Excluir'));
    final removed = server.categoryRows.firstWhere((c) => c.id == 'cat-2');
    expect(removed.deletedAt, isNotNull);
    expect(find.text('Limpeza (0)'), findsNothing);
  });

  testWidgets('cria categoria nova no fim', (tester) async {
    await openCatalog(tester);
    await tapAndSettle(tester, find.byTooltip('Nova categoria'));
    await tester.enterText(find.byType(TextField).last, 'Mercearia');
    await tapAndSettle(tester, find.text('Criar'));
    final created = server.categoryRows.last;
    expect(created.name, 'Mercearia');
    expect(created.sortOrder, 10);
    expect(find.text('Mercearia (0)'), findsOneWidget);
  });
}
