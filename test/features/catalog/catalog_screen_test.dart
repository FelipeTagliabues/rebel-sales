import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_app.dart';

void main() {
  testWidgets('mostra categorias, preços e filtra por nome ou código', (
    tester,
  ) async {
    await pumpApp(tester);
    await tapAndSettle(tester, find.text('Catálogo'));

    expect(find.text('Bebidas'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Água mineral 500 ml')).dy,
      lessThan(tester.getTopLeft(find.text('Néctar de laranja 200 ml')).dy),
    );
    expect(find.text('Água mineral 500 ml'), findsOneWidget);
    expect(
      find.textContaining('R\$ 1,49 un. · R\$ 17,88 fardo com 12'),
      findsOneWidget,
    );

    await tester.enterText(find.byType(TextField), 'feijao');
    await tester.pumpAndSettle();
    expect(find.text('Feijão carioca 1 kg'), findsOneWidget);
    expect(find.text('Mercearia'), findsOneWidget);
    expect(find.text('Bebidas'), findsNothing);

    await tester.enterText(find.byType(TextField), '030018');
    await tester.pumpAndSettle();
    expect(find.text('Amaciante 2 L'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'xyz');
    await tester.pumpAndSettle();
    expect(find.text('Nenhum produto encontrado.'), findsOneWidget);
  });
}
