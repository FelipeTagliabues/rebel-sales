import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rebel_sales/core/database/app_database.dart';
import 'package:rebel_sales/features/catalog/ui/product_card.dart';
import 'package:rebel_sales/features/clients/data/client_repository.dart';
import 'package:rebel_sales/features/clients/domain/client_input.dart';

import 'test_app.dart';

Future<Client> addClient(AppDatabase db) => ClientRepository(db).create(
  const ClientInput(
    ownerName: 'Maria da Silva',
    businessName: 'Mercado Central',
    street: 'Rua A',
    number: '10',
    city: 'Campinas',
    phone: '19999990000',
  ),
);

/// Na escolha de itens, busca o produto e inclui no pedido.
Future<void> addItem(
  WidgetTester tester,
  String product, {
  String quantity = '1',
  String? price,
}) async {
  await tester.enterText(find.byType(TextField).first, product);
  await tester.pumpAndSettle();
  await tapAndSettle(tester, find.widgetWithText(ProductCard, product));
  await tester.enterText(find.byKey(const Key('quantity')), quantity);
  if (price != null) {
    await tester.enterText(find.byKey(const Key('price')), price);
  }
  await tester.pumpAndSettle();
  await tapAndSettle(tester, find.textContaining('Incluir ·'));
}
