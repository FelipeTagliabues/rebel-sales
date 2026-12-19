import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:rebel_sales/core/database/app_database.dart';
import 'package:rebel_sales/core/database/device_state.dart';
import 'package:rebel_sales/features/clients/data/client_repository.dart';
import 'package:rebel_sales/features/clients/domain/client_input.dart';

import '../../support/fake_auth.dart';
import '../../support/test_app.dart';

const _input = ClientInput(
  ownerName: 'Maria',
  businessName: 'Mercado Central',
  street: 'Rua A',
  number: '10',
  city: 'Campinas',
  phone: '19999990000',
);

Future<void> _markPermanent(AppDatabase db, String id) =>
    (db.update(db.outbox)..where((o) => o.recordId.equals(id))).write(
      const OutboxCompanion(
        permanent: Value(true),
        lastError: Value('22001: texto longo demais'),
      ),
    );

void main() {
  late AppDatabase db;
  late FakeAuthGateway auth;

  Future<Client> start(WidgetTester tester) async {
    auth = FakeAuthGateway();
    db = await pumpApp(tester, auth: auth);
    final client = await ClientRepository(db).create(_input);
    await tester.pumpAndSettle();
    return client;
  }

  Future<void> tapSair(WidgetTester tester) async {
    await tapAndSettle(tester, find.byTooltip('Conta'));
    await tapAndSettle(tester, find.text('Sair'));
  }

  testWidgets('com envio pendente: bloqueia e oferece ver detalhes', (
    tester,
  ) async {
    await start(tester);

    await tapSair(tester);

    expect(find.text('Ainda há dados não enviados'), findsOneWidget);
    expect(find.text('Apagar e sair'), findsNothing);
    expect(find.text('Ver detalhes'), findsWidgets);
    await tapAndSettle(tester, find.text('Entendi'));
    expect(find.text('Hoje'), findsOneWidget);
    expect(auth.signOutCalls, 0);
  });

  testWidgets('erro permanente misturado com pendente: ainda bloqueia', (
    tester,
  ) async {
    final client = await start(tester);
    await _markPermanent(db, client.id);
    await ClientRepository(db).create(
      const ClientInput(
        ownerName: 'João',
        businessName: 'Padaria',
        street: 'Rua B',
        number: '2',
        city: 'Campinas',
        phone: '1999',
      ),
    );
    await tester.pumpAndSettle();

    await tapSair(tester);

    expect(find.text('Ainda há dados não enviados'), findsOneWidget);
    expect(find.textContaining('1 com erro permanente'), findsOneWidget);
    expect(find.text('Apagar e sair'), findsNothing);
  });

  testWidgets('só erro permanente: avisa e deixa apagar tudo e sair', (
    tester,
  ) async {
    final client = await start(tester);
    await _markPermanent(db, client.id);

    await tapSair(tester);

    expect(
      find.text('O servidor recusou dados deste aparelho'),
      findsOneWidget,
    );
    await tapAndSettle(tester, find.text('Apagar e sair'));
    expect(find.text('Apagar e perder 1 registro?'), findsOneWidget);
    await tapAndSettle(tester, find.text('Sim, apagar e sair'));

    expect(find.text('Entrar'), findsOneWidget);
    expect(auth.signOutCalls, 1);
    expect(await db.select(db.clients).get(), isEmpty);
    expect(await db.pendingCount(), 0);
  });

  testWidgets('só erro permanente: voltar não apaga nada', (tester) async {
    final client = await start(tester);
    await _markPermanent(db, client.id);

    await tapSair(tester);
    await tapAndSettle(tester, find.text('Voltar'));

    expect(find.text('Hoje'), findsOneWidget);
    expect(await db.select(db.clients).get(), hasLength(1));
    expect(auth.signOutCalls, 0);
  });
}
