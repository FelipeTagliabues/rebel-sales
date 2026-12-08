import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rebel_sales/core/theme/app_theme.dart';
import 'package:rebel_sales/core/ui/previews.dart';

import '../../support/fonts.dart';

/// Cada prévia do Widget Preview monta sem estouro, nos dois temas,
/// em tela de 360 dp e com fonte normal e ampliada.
void main() {
  setUpAll(loadAndroidFonts);

  final previews = <String, Widget Function()>{
    'botões': buttonsPreview,
    'chips': statusChipsPreview,
    'cartão base': appCardPreview,
    'produto': productCardPreview,
    'cliente': clientCardPreview,
    'pedido': orderCardPreview,
    'campos': formFieldsPreview,
    'resumo': summaryHeaderPreview,
    'vazio': emptyStatesPreview,
    'seção e passos': sectionAndStepsPreview,
    'rodapé': bottomBarPreview,
  };

  for (final (themeName, theme) in [
    ('escuro', AppTheme.dark),
    ('claro', AppTheme.light),
  ]) {
    for (final scale in [1.0, 2.0]) {
      for (final MapEntry(key: name, value: build) in previews.entries) {
        testWidgets('$name, tema $themeName, fonte $scale×', (tester) async {
          tester.view.physicalSize = const Size(1080, 4000);
          tester.view.devicePixelRatio = 3;
          addTearDown(tester.view.reset);
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              home: Scaffold(body: SingleChildScrollView(child: build())),
            ),
          );
          await tester.pump();

          expect(tester.takeException(), isNull);
        });
      }
    }
  }
}
