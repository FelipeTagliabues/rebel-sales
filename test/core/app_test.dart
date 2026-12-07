import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rebel_sales/core/app.dart';

void main() {
  for (final screen in ['Catálogo', 'Clientes']) {
    testWidgets('Início abre $screen e volta', (tester) async {
      await tester.pumpWidget(const ProviderScope(child: RebelSalesApp()));
      await tester.pumpAndSettle();

      await tester.tap(find.text(screen));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, screen), findsOneWidget);

      // Mesmo caminho do botão "voltar" do Android.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Rebel Sales'), findsOneWidget);
    });
  }
}
