import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:rebel_sales/core/database/app_database.dart';
import 'package:rebel_sales/core/database/device_state.dart';
import 'package:rebel_sales/features/clients/data/client_repository.dart';
import 'package:rebel_sales/features/clients/domain/client_input.dart';
import 'package:rebel_sales/features/orders/data/order_repository.dart';
import 'package:rebel_sales/features/orders/domain/order_draft.dart';

import '../../support/test_app.dart';

const _input = ClientInput(
  ownerName: 'Maria',
  businessName: 'Mercado Central',
  street: 'Rua A',
  number: '10',
  city: 'Campinas',
  phone: '19999990000',
);

void main() {
  late AppDatabase db;

  Future<void> permanentError(String entity, String id, String message) =>
      (db.update(
        db.outbox,
      )..where((o) => o.entity.equals(entity) & o.recordId.equals(id))).write(
        OutboxCompanion(
          permanent: const Value(true),
          lastError: Value(message),
          attempts: const Value(1),
        ),
      );

  testWidgets('Início: tudo enviado, pendente e com erro', (tester) async {
    db = await pumpApp(tester);
    expect(find.text('Tudo enviado'), findsOneWidget);
    expect(find.text('Ainda não sincronizou neste aparelho'), findsOneWidget);

    late Client client;
    {
      client = await ClientRepository(db).create(_input);
    }
    await tester.pumpAndSettle();
    expect(find.text('1 pendente'), findsOneWidget);
    expect(find.text('Tudo enviado'), findsNothing);

    {
      await permanentError('clients', client.id, '22001: texto longo demais');
      await db.writeState(
        StateKeys.lastSyncAt,
        DateTime.utc(2026, 12, 19, 17, 32).toIso8601String(),
      );
    }
    await tester.pumpAndSettle();
    expect(find.text('1 com erro'), findsOneWidget);
    expect(
      find.textContaining('Última sincronização: 19/12/2026'),
      findsOneWidget,
    );
  });

  testWidgets('detalhes: erro do cliente e pedidos que esperam por ele', (
    tester,
  ) async {
    db = await pumpApp(tester);
    late Client client;
    {
      client = await ClientRepository(db).create(_input);
      final product = (await db.select(db.products).get()).first;
      await OrderRepository(db).create(
        OrderDraft(
          clientId: client.id,
          lines: [OrderLine.fromProduct(product)],
        ),
      );
      await permanentError('clients', client.id, '22001: texto longo demais');
    }
    await tester.pumpAndSettle();

    await tapAndSettle(tester, find.text('Ver detalhes'));

    expect(find.text('Cliente Mercado Central'), findsOneWidget);
    expect(find.text('22001: texto longo demais'), findsOneWidget);
    expect(find.textContaining('Erro permanente'), findsOneWidget);
    expect(
      find.textContaining('Pedido #0001 · Mercado Central'),
      findsOneWidget,
    );
    expect(
      find.text(
        'Aguardando o cliente Mercado Central, que teve erro: '
        '22001: texto longo demais',
      ),
      findsOneWidget,
    );
    // Tocar no cliente leva ao formulário para corrigir.
    await tapAndSettle(tester, find.text('Cliente Mercado Central'));
    expect(find.text('Mercado Central'), findsWidgets);
  });

  testWidgets('detalhes sem problema', (tester) async {
    await pumpApp(tester);
    await tapAndSettle(tester, find.text('Ver detalhes'));
    expect(find.text('Nenhum problema.'), findsOneWidget);
  });
}
