import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fonts.dart';
import '../../support/order_flow.dart';
import '../../support/test_app.dart';

void main() {
  setUpAll(loadAndroidFonts);

  testWidgets('fluxo do pedido cabe na tela com fonte grande', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    // Qualquer estouro de layout faz o teste falhar.
    final db = await pumpApp(tester);
    await addClient(db);
    await tapAndSettle(tester, find.text('Novo pedido'));
    await tapAndSettle(tester, find.text('Mercado Central'));
    await addItem(tester, 'Arroz branco 5 kg', quantity: '999');
    await tapAndSettle(tester, find.text('Revisar'));
    await tapAndSettle(tester, find.text('Confirmar pedido'));
    await systemBack(tester);

    expect(find.widgetWithText(AppBar, 'Pedidos'), findsOneWidget);
  });

  testWidgets('filtro por data abre o calendário em português', (tester) async {
    await pumpApp(tester);
    await tapAndSettle(tester, find.text('Pedidos'));

    await tapAndSettle(tester, find.text('Qualquer data'));

    expect(find.byType(DateRangePickerDialog), findsOneWidget);
    expect(find.text('Salvar'), findsOneWidget);
  });
}
