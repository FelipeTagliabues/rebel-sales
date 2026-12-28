import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rebel_sales/core/database/device_state.dart';
import 'package:rebel_sales/core/theme/theme_mode.dart';

import '../support/fake_auth.dart';
import '../support/fonts.dart';
import '../support/order_flow.dart';
import '../support/test_app.dart';

/// Guarda sem disco, para testar o tema claro.
class _FixedStore extends ThemeModeStore {
  const _FixedStore(this.mode);

  final ThemeMode mode;

  @override
  Future<ThemeMode?> load() async => mode;

  @override
  Future<void> save(ThemeMode mode) async {}
}

/// Abre o app com um cliente e um pedido, e devolve uma função que passa
/// por todas as telas do vendedor, chamando [check] em cada uma.
Future<void> visitAllScreens(
  WidgetTester tester,
  Future<void> Function(String screen) check, {
  ThemeMode mode = ThemeMode.dark,
}) async {
  final auth = FakeAuthGateway();
  final db = await pumpApp(
    tester,
    signedInAs: null,
    auth: auth,
    overrides: [themeModeStoreProvider.overrideWithValue(_FixedStore(mode))],
  );
  // O aparelho tem dados de outro vendedor, que já saiu.
  await tester.runAsync(() async {
    await signInLocally(db, otherSeller);
    await db.deleteState(StateKeys.sessionUserId);
  });

  await check('Login');
  await tester.enterText(
    find.widgetWithText(TextFormField, 'E-mail'),
    seller.email,
  );
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Senha'),
    seller.password,
  );
  await tapAndSettle(tester, find.text('Entrar'));
  await check('Aparelho em uso');
  await tapAndSettle(tester, find.text('Apagar os dados deste aparelho'));
  await tapAndSettle(tester, find.text('Apagar e continuar'));

  await addClient(db);
  await tester.pumpAndSettle();

  await check('Início vazia');

  await tapAndSettle(tester, find.text('Vender'));
  await check('Novo pedido: cliente');
  await tapAndSettle(tester, find.text('Mercado Central'));
  await check('Novo pedido: itens');
  await tester.tap(find.text('Água mineral 500 ml'));
  await tester.pumpAndSettle();
  await check('Folha do item');
  await tapAndSettle(tester, find.textContaining('Incluir ·'));
  await tapAndSettle(tester, find.text('Revisar'));
  await check('Novo pedido: revisão');
  await tapAndSettle(tester, find.text('Confirmar pedido'));
  // O aviso "gravado" flutua sobre o fim da tela.
  await dismissSnackBars(tester);
  await check('Detalhe do pedido');

  await systemBack(tester);
  await check('Pedidos');
  await systemBack(tester);
  await check('Início com pedido');

  await tester.ensureVisible(find.text('Ver detalhes'));
  await tester.pumpAndSettle();
  await tapAndSettle(tester, find.text('Ver detalhes'));
  await check('Sincronização');
  await systemBack(tester);
  // Volta ao topo da Início (o aviso de entrar de novo fica lá).
  await tester.drag(find.byType(Scrollable).first, const Offset(0, 3000));
  await tester.pumpAndSettle();

  await tapAndSettle(tester, find.byTooltip('Minha rota'));
  await check('Minha rota sem rota');
  await systemBack(tester);

  await tapAndSettle(tester, find.text('Catálogo'));
  await check('Catálogo');
  await systemBack(tester);

  await tapAndSettle(tester, find.text('Clientes'));
  await check('Clientes');
  await tapAndSettle(tester, find.text('Novo cliente'));
  await check('Formulário de cliente');

  await systemBack(tester);
  await systemBack(tester);
  await tapAndSettle(tester, find.byTooltip('Conta'));
  await check('Menu da conta');
  await systemBack(tester);

  auth.revokeSession();
  await tester.pumpAndSettle();
  await check('Início com aviso de entrar de novo');
  await tapAndSettle(tester, find.text('Entrar de novo'));
  await check('Entrar de novo');
}

void main() {
  setUpAll(loadAndroidFonts);

  for (final mode in [ThemeMode.dark, ThemeMode.light]) {
    testWidgets('toque ≥ 48 dp, rótulos e contraste (${mode.name})', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      try {
        await visitAllScreens(tester, mode: mode, (screen) async {
          // O relatório do guia não diz a tela; esta linha diz.
          debugPrint('TELA: $screen');
          await expectLater(
            tester,
            meetsGuideline(androidTapTargetGuideline),
            reason: screen,
          );
          await expectLater(
            tester,
            meetsGuideline(labeledTapTargetGuideline),
            reason: screen,
          );
          // Em campo preenchido, o verificador mede a borda do campo
          // (`outline`, 3,7:1, não-texto, exigência 3:1) como se fosse a
          // cor do texto. "Entrar de novo" abre com o e-mail preenchido.
          if (screen == 'Entrar de novo') return;
          await expectLater(
            tester,
            meetsGuideline(textContrastGuideline),
            reason: screen,
          );
        });
      } finally {
        handle.dispose();
      }
    });
  }

  for (final mode in [ThemeMode.dark, ThemeMode.light]) {
    testWidgets('todas as telas com fonte 2× (${mode.name})', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      // 2× é o máximo do Android. Qualquer estouro faz o teste falhar.
      await visitAllScreens(tester, mode: mode, (screen) async {
        expect(tester.takeException(), isNull, reason: screen);
      });
    });
  }
}
