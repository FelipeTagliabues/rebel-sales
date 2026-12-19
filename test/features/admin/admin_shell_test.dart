import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rebel_sales/core/database/device_state.dart';

import '../../support/fake_auth.dart';
import '../../support/test_app.dart';
import '../auth/login_flow_test.dart' show logIn;

void main() {
  testWidgets('a administradora entra no Painel, sem tomar posse do aparelho', (
    tester,
  ) async {
    final db = await pumpApp(tester, signedInAs: null);
    await logIn(tester, admin);

    expect(find.text('Painel'), findsWidgets);
    expect(find.text('Novo pedido'), findsNothing);
    // Celular: barra inferior com "Mais".
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Mais'), findsOneWidget);
    expect(await db.dataOwnerId(), isNull);

    await tapAndSettle(tester, find.text('Mais'));
    expect(find.text('Equipe'), findsOneWidget);
    await tapAndSettle(tester, find.text('Equipe'));
    expect(find.widgetWithText(AppBar, 'Equipe'), findsOneWidget);
  });

  testWidgets('no computador a navegação vira coluna lateral', (tester) async {
    await pumpApp(tester, signedInAs: admin);
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    await tester.pumpAndSettle();

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.text('Catálogo'), findsOneWidget);
    expect(find.text('Equipe'), findsOneWidget);
    await tapAndSettle(tester, find.text('Pedidos'));
    expect(find.widgetWithText(AppBar, 'Pedidos'), findsOneWidget);
  });

  testWidgets('a administradora sai sem bloqueio', (tester) async {
    await pumpApp(tester, signedInAs: admin);
    await tapAndSettle(tester, find.byTooltip('Conta'));
    await tapAndSettle(tester, find.text('Sair'));
    expect(find.text('Entrar'), findsOneWidget);
  });
}
