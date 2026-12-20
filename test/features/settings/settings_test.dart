import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rebel_sales/core/database/device_state.dart';
import 'package:rebel_sales/features/clients/data/client_repository.dart';

import '../../support/test_app.dart';
import '../auth/login_flow_test.dart' show clientInput;

void main() {
  testWidgets('Início mostra "Enviar pendentes" com a contagem', (
    tester,
  ) async {
    final db = await pumpApp(tester);
    expect(find.textContaining('Enviar pe'), findsNothing);

    await ClientRepository(db).create(clientInput);
    await tester.pumpAndSettle();

    expect(find.text('Enviar pendentes (1)'), findsOneWidget);
  });

  testWidgets('Configurações desliga o envio automático e a Início avisa', (
    tester,
  ) async {
    final db = await pumpApp(tester);
    await ClientRepository(db).create(clientInput);
    await tester.pumpAndSettle();

    await tapAndSettle(tester, find.byTooltip('Conta'));
    await tapAndSettle(tester, find.text('Configurações'));
    expect(find.text('Envio automático'), findsOneWidget);

    await tapAndSettle(tester, find.byType(Switch).first);
    expect(await db.readState(StateKeys.autoSendOff), '0');
    expect(find.textContaining('Atenção'), findsOneWidget);

    await systemBack(tester);
    expect(find.textContaining('Envio automático desligado'), findsOneWidget);
  });
}
