import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rebel_sales/core/database/device_state.dart';
import 'package:rebel_sales/core/router.dart';
import 'package:rebel_sales/features/auth/data/session_controller.dart';
import 'package:rebel_sales/features/clients/data/client_repository.dart';
import 'package:rebel_sales/features/clients/domain/client_input.dart';

import '../../support/fake_auth.dart';
import '../../support/test_app.dart';

const clientInput = ClientInput(
  ownerName: 'Maria da Silva',
  businessName: 'Mercado Central',
  street: 'Rua A',
  number: '10',
  city: 'Campinas',
  phone: '19999990000',
);

Future<void> logIn(
  WidgetTester tester,
  FakeAccount account, {
  String? pass,
}) async {
  await tester.enterText(
    find.widgetWithText(TextFormField, 'E-mail'),
    account.email,
  );
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Senha'),
    pass ?? account.password,
  );
  await tapAndSettle(tester, find.text('Entrar'));
}

Future<void> openAccountMenu(WidgetTester tester) =>
    tapAndSettle(tester, find.byTooltip('Conta'));

void main() {
  group('portão da sessão', () {
    const signedIn = SignedIn(userId: 'u', name: 'V', email: 'v@x');
    const reauth = SignedIn(
      userId: 'u',
      name: 'V',
      email: 'v@x',
      needsReauth: true,
    );

    test('fora da sessão, tudo leva ao login', () {
      const out = AsyncData<SessionState>(SignedOut());
      expect(sessionRedirect(out, Routes.home), Routes.login);
      expect(sessionRedirect(out, Routes.newOrder), Routes.login);
      expect(sessionRedirect(out, Routes.reauth), Routes.login);
      expect(sessionRedirect(out, Routes.login), isNull);
    });

    test('dentro, nada de telas de fora; "entrar de novo" só se precisar', () {
      String? go(SignedIn s, String to) => sessionRedirect(AsyncData(s), to);

      expect(go(signedIn, Routes.login), Routes.home);
      expect(go(signedIn, Routes.starting), Routes.home);
      expect(go(signedIn, Routes.ownerMismatch), Routes.home);
      expect(go(signedIn, Routes.clients), isNull);
      expect(go(signedIn, Routes.reauth), Routes.home);
      expect(go(reauth, Routes.reauth), isNull);
      expect(go(reauth, Routes.login), Routes.home);
    });

    test('cada papel fica na sua área', () {
      const adminIn = SignedIn(
        userId: 'a',
        name: 'A',
        email: 'a@x',
        role: UserRole.admin,
      );
      String? go(SignedIn s, String to) => sessionRedirect(AsyncData(s), to);

      expect(go(adminIn, Routes.home), Routes.admin);
      expect(go(adminIn, Routes.newOrder), Routes.admin);
      expect(go(adminIn, Routes.login), Routes.admin);
      expect(go(adminIn, Routes.adminOrders), isNull);
      expect(go(adminIn, Routes.adminReauth), Routes.admin);
      expect(go(signedIn, Routes.admin), Routes.home);
      expect(go(signedIn, Routes.adminClients), Routes.home);
    });

    test('lendo o banco, mostra a abertura', () {
      expect(
        sessionRedirect(const AsyncLoading<SessionState>(), Routes.home),
        Routes.starting,
      );
    });
  });

  testWidgets('aparelho novo abre no login e entra na Início', (tester) async {
    await pumpApp(tester, signedInAs: null);

    expect(find.text('Rebel Sales'), findsOneWidget);
    expect(find.text('Entrar'), findsOneWidget);

    await logIn(tester, seller, pass: 'errada');
    expect(find.text('E-mail ou senha incorretos.'), findsOneWidget);

    await logIn(tester, seller);
    expect(find.text('Hoje'), findsOneWidget);

    await openAccountMenu(tester);
    expect(find.text(seller.name), findsOneWidget);
    expect(find.text(seller.email), findsOneWidget);
  });

  testWidgets('sem internet, o login avisa', (tester) async {
    final auth = FakeAuthGateway()..offline = true;
    await pumpApp(tester, signedInAs: null, auth: auth);

    await logIn(tester, seller);
    expect(find.textContaining('Sem conexão'), findsOneWidget);
  });

  testWidgets('continua dentro ao reabrir sem internet', (tester) async {
    final db = await pumpApp(tester);
    await restartApp(tester, db, auth: FakeAuthGateway()..offline = true);

    expect(find.text('Hoje'), findsOneWidget);
  });

  testWidgets('sair é bloqueado com dados não enviados', (tester) async {
    final db = await pumpApp(tester);
    await tester.runAsync(() => ClientRepository(db).create(clientInput));
    await tester.pumpAndSettle();

    await openAccountMenu(tester);
    await tapAndSettle(tester, find.text('Sair'));

    expect(find.text('Ainda há dados não enviados'), findsOneWidget);
    await tapAndSettle(tester, find.text('Entendi'));
    expect(find.text('Hoje'), findsOneWidget);
  });

  testWidgets('sair com tudo enviado volta ao login com o e-mail', (
    tester,
  ) async {
    await pumpApp(tester);

    await openAccountMenu(tester);
    await tapAndSettle(tester, find.text('Sair'));

    expect(find.text('Entrar'), findsOneWidget);
    expect(find.text(seller.email), findsOneWidget);
  });

  testWidgets('outro vendedor: bloqueia e só entra apagando os dados', (
    tester,
  ) async {
    final db = await pumpApp(tester, signedInAs: null);
    await tester.runAsync(() async {
      await signInLocally(db, seller);
      await ClientRepository(db).create(clientInput);
      await db.deleteState(StateKeys.sessionUserId);
    });

    await logIn(tester, otherSeller);
    expect(find.text('Aparelho em uso'), findsOneWidget);
    expect(
      find.text('Este aparelho tem dados de ${seller.name}.'),
      findsOneWidget,
    );
    expect(
      find.textContaining('1 registro ainda não foi enviado'),
      findsOneWidget,
    );

    await tapAndSettle(tester, find.text('Apagar os dados deste aparelho'));
    expect(find.textContaining('1 registro não enviado'), findsOneWidget);
    await tapAndSettle(tester, find.text('Apagar e continuar'));

    expect(find.text('Hoje'), findsOneWidget);
    final clients = await tester.runAsync(() => db.select(db.clients).get());
    expect(clients, isEmpty);
    expect(await tester.runAsync(db.dataOwnerId), otherSeller.id);
  });

  testWidgets('outro vendedor pode desistir e sair', (tester) async {
    final db = await pumpApp(tester, signedInAs: null);
    await tester.runAsync(() async {
      await signInLocally(db, seller);
      await db.deleteState(StateKeys.sessionUserId);
    });

    await logIn(tester, otherSeller);
    await tapAndSettle(tester, find.text('Sair'));

    expect(find.text('Entrar'), findsOneWidget);
    expect(await tester.runAsync(db.dataOwnerId), seller.id);
  });

  testWidgets('sessão invalidada: aviso na Início e entrar de novo', (
    tester,
  ) async {
    final auth = FakeAuthGateway();
    await pumpApp(tester, auth: auth);

    auth.revokeSession();
    await tester.pumpAndSettle();
    expect(find.text('Entre de novo'), findsOneWidget);

    await tapAndSettle(tester, find.text('Entrar de novo'));
    expect(find.text(seller.email), findsOneWidget); // e-mail já preenchido
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Senha'),
      seller.password,
    );
    await tapAndSettle(tester, find.text('Entrar'));

    expect(find.text('Hoje'), findsOneWidget);
    expect(find.text('Entre de novo'), findsNothing);
  });

  reauthWithOtherAccount();
}

/// Entrar de novo com outra conta não troca o dono em silêncio.
void reauthWithOtherAccount() {
  testWidgets('entrar de novo com outra conta cai no aparelho em uso', (
    tester,
  ) async {
    final auth = FakeAuthGateway();
    await pumpApp(tester, auth: auth);

    auth.revokeSession();
    await tester.pumpAndSettle();
    await tapAndSettle(tester, find.text('Entrar de novo'));
    await logIn(tester, otherSeller);

    expect(find.text('Aparelho em uso'), findsOneWidget);
    await tapAndSettle(tester, find.text('Sair'));
    expect(find.text('Entre de novo'), findsOneWidget); // de volta à Início
  });
}
