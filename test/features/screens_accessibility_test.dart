import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rebel_sales/core/theme/theme_mode.dart';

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
  final db = await pumpApp(
    tester,
    overrides: [themeModeStoreProvider.overrideWithValue(_FixedStore(mode))],
  );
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

  await tapAndSettle(tester, find.text('Catálogo'));
  await check('Catálogo');
  await systemBack(tester);

  await tapAndSettle(tester, find.text('Clientes'));
  await check('Clientes');
  await tapAndSettle(tester, find.text('Novo cliente'));
  await check('Formulário de cliente');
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
