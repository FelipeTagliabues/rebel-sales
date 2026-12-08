import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_app.dart';

Finder field(String label) => find.widgetWithText(TextFormField, label);

Future<void> tapSave(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Salvar cliente'));
  await tapAndSettle(tester, find.text('Salvar cliente'));
}

Future<void> fillClient(WidgetTester tester) async {
  final values = {
    'Nome do estabelecimento': 'Mercado Central',
    'Nome completo do titular': 'Maria da Silva',
    'Telefone': '19999990000',
    'Rua': 'Rua A',
    'Número': '10',
    'Cidade': 'Campinas',
  };
  for (final MapEntry(:key, :value) in values.entries) {
    await tester.enterText(field(key), value);
  }
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('cadastra, mostra na lista e edita', (tester) async {
    final db = await pumpApp(tester);
    await tapAndSettle(tester, find.text('Clientes'));
    expect(find.text('Nenhum cliente ainda.'), findsOneWidget);

    await tapAndSettle(tester, find.text('Novo cliente'));
    await fillClient(tester);
    await tapSave(tester);

    expect(find.text('Mercado Central'), findsOneWidget);
    expect(find.textContaining('Campinas · C-0001'), findsOneWidget);

    await tapAndSettle(tester, find.text('Mercado Central'));
    expect(find.widgetWithText(AppBar, 'C-0001'), findsOneWidget);
    await tester.enterText(field('Cidade'), 'Valinhos');
    await tapSave(tester);

    expect(find.textContaining('Valinhos · C-0001'), findsOneWidget);
    expect(await db.select(db.clients).get(), hasLength(1));
    expect(await db.select(db.outbox).get(), hasLength(1));
  });

  testWidgets('não salva sem os campos obrigatórios', (tester) async {
    final db = await pumpApp(tester);
    await tapAndSettle(tester, find.text('Clientes'));
    await tapAndSettle(tester, find.text('Novo cliente'));

    await tapSave(tester);

    expect(find.text('Preencha'), findsNWidgets(6));
    expect(await db.select(db.clients).get(), isEmpty);
  });

  testWidgets('voltar com dados digitados pede confirmação', (tester) async {
    await pumpApp(tester);
    await tapAndSettle(tester, find.text('Clientes'));
    await tapAndSettle(tester, find.text('Novo cliente'));
    await tester.enterText(field('Cidade'), 'Campinas');
    await tester.pumpAndSettle();

    await systemBack(tester);
    expect(find.text('Descartar o que foi digitado?'), findsOneWidget);
    await tapAndSettle(tester, find.text('Voltar'));
    expect(find.widgetWithText(AppBar, 'Novo cliente'), findsOneWidget);

    await systemBack(tester);
    await tapAndSettle(tester, find.text('Descartar'));
    expect(find.widgetWithText(AppBar, 'Clientes'), findsOneWidget);
  });
}
